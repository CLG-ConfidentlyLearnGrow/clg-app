-- Summary: the casual 2-hour minimum is a daily rule that the tutor helps
-- to meet (Carla, 29 Dec 2026). Module: billing, plus the tutor contract
-- drafts (employment contracts module).
--
-- Carla: "the tutor is required by contract to log their hours and do at
-- least 2 hours of work every day they are engaged with work ... the app
-- ... gives them and me a warning when they have not reached their 2 hour
-- min". She chose "Warn tutor, then top up": the award still makes CLG pay
-- at least 2 hours, so the top-up stays (when switched on), but the warning
-- puts the job of filling the 2 hours with real work on the tutor.
-- She also chose to keep the minimum per day, not per session.
--
-- What it changes:
--   1. The 2-hour top-up (in billing_build_pay) now counts every kind of
--      paid work on the day: lessons, admin, logged preparation and other
--      tutor work, session summary time, training, term reviews and
--      first-session preparation. Before, only lessons and admin counted,
--      so a day already filled with summary time or training was still
--      topped up. A day still only counts as a working day when it has a
--      lesson or admin work (as before).
--   2. A new daily check, run by the morning billing job, warns a casual
--      tutor and the owner and Finance admins when a working day has less
--      than 2 hours of paid work recorded. Work the tutor has logged but CLG
--      has not approved yet counts, so the tutor is not warned about work
--      already logged. Each day is warned about once.
--   3. The casual tutor contract draft says the minimum is 2 hours each day
--      worked, that the tutor must do and record at least 2 hours of work on
--      each day they work, and that CLG always pays at least what the
--      awards require.
--
-- Reads scheduling only through pay lines; writes only billing tables and
-- the contract templates (whose module this change also belongs to).
-- Safe to run more than once. Run after 20261229100100_no_home_state_check.sql
-- and after the other 29 Dec 2026 changes (it is numbered to run last).

-- ---------------------------------------------------------------------------
-- 1. The top-up counts every kind of paid work on the day
-- ---------------------------------------------------------------------------
-- Edits billing_build_pay in place, so every other rule in it stays as it
-- is. Only the list of line kinds in the casual minimum step changes.
do $$ -- a one-off block
declare -- working values:
  v_def text; -- the function's current code
  v_old text := E'      and l.kind in (''session'', ''admin'')\n'; -- the old list: lessons and admin only
  v_new text := E'      and l.kind in (''session'', ''admin'', ''tutoring_work'', ''summary'', ''training'', ''term_review'', ''first_prep'') -- every kind of paid work counts towards the 2 hours (Carla, 29 Dec 2026),\n'
    || E'      and exists (select 1 from public.billing_pay_lines d where d.account_id = l.account_id and d.work_date = l.work_date and d.kind in (''session'', ''admin'')) -- on a day with a lesson or admin work (a working day)\n'; -- the new list
begin -- start
  v_def := replace(pg_get_functiondef('public.billing_build_pay(date, date)'::regprocedure), chr(13), ''); -- reads its current code (without Windows line endings from pasting)
  if strpos(v_def, '''first_prep'') -- every kind of paid work') > 0 then return; end if; -- already changed: nothing to do
  if strpos(v_def, v_old) = 0 then -- the code has changed since this was written:
    raise exception 'public.billing_build_pay has changed since this update was written. Ask for an updated file.'; -- stops, so nothing half-changes
  end if; -- end of the check
  execute replace(v_def, v_old, v_new); -- saves the code with the new list
end; -- finish
$$; -- end of the block

-- ---------------------------------------------------------------------------
-- 2. Warnings for casual days under 2 hours
-- ---------------------------------------------------------------------------
-- One row for each casual working day already warned about, so nobody is
-- warned twice about the same day.
create table if not exists public.billing_short_day_warnings ( -- days warned about
  account_id uuid not null references public.accounts (id) on delete cascade, -- the tutor (removed with their account)
  work_date date not null, -- the day (Adelaide)
  worked_minutes int not null, -- the paid minutes recorded when the warning went out
  warned_at timestamptz not null default now(), -- when the warning went out
  primary key (account_id, work_date) -- one warning per person per day
); -- end of the table
alter table public.billing_short_day_warnings enable row level security; -- access rules on, with no rules: nobody signed in reads it directly
revoke all on public.billing_short_day_warnings from anon, authenticated; -- only the functions below use it

-- The paid minutes recorded for a person on a day: pay lines for any kind
-- of work (waiting or already sent to Xero), plus work they logged that CLG
-- has not approved yet (approved work is already a pay line), plus paid
-- training finished that day that is not an hours entry yet (training can
-- wait up to 3 days for the person to check its time), at its guide time.
-- Work during a no-show is left out, because that time is already paid as
-- the session. Used for the warnings only: the top-up counts only pay lines,
-- so nobody is underpaid if an entry is still waiting when pay is sent.
create or replace function private.billing_day_worked_minutes(p_account uuid, p_day date) -- the person and the day
returns int -- the minutes
language sql stable security definer -- reads pay tables
set search_path = '' -- only fully named tables, for safety
as $$ -- the answer:
  select ( -- adds together:
    select coalesce(sum(l.minutes), 0) from public.billing_pay_lines l -- the minutes of their pay lines
    where l.account_id = p_account and l.work_date = p_day -- for this person on this day
      and l.kind in ('session', 'admin', 'tutoring_work', 'summary', 'training', 'term_review', 'first_prep') -- for paid work (not late-cancel pay or top-ups)
  )::int + ( -- and
    select coalesce(sum(h.minutes), 0) from public.billing_hour_logs h -- the minutes they logged
    where h.account_id = p_account and h.work_date = p_day -- for this person on this day
      and h.status = 'submitted' -- still waiting for CLG to approve
      and coalesce(h.work_category, '') <> 'no_show_time' -- that are not work during a no-show (already paid)
  )::int + ( -- and
    select coalesce(sum(c.minutes), 0) from public.training_completions c -- the guide minutes of training
    where c.account_id = p_account and c.completed_on = p_day and c.paid -- this person finished that day, paid
      and not exists (select 1 from public.billing_hour_logs t where t.training_completion_id = c.id) -- that is not an hours entry yet
  )::int -- as a whole number
$$; -- end of the function
revoke all on function private.billing_day_worked_minutes(uuid, date) from public, anon, authenticated; -- only used inside the database

-- Warns about casual working days in the 7 days up to p_day that have less
-- than the minimum (2 hours) recorded and were not warned about before.
-- The tutor gets an app notice asking them to record the work they did;
-- the owner and every Finance admin get a staff alert. Run by the morning
-- billing job (after pay is worked out), or by the owner or Finance.
-- Returns how many days were warned about.
create or replace function public.billing_warn_short_casual_days(p_day date) -- the last day to check (usually yesterday)
returns int -- how many days were warned about
language plpgsql security definer -- writes notices after checking who is asking
set search_path = '' -- only fully named tables, for safety
as $$ -- the steps
declare -- working values:
  v_min int; -- the minimum, in minutes
  v_on boolean; -- whether the top-up is switched on
  r record; -- one short day at a time
  a record; -- one admin at a time
  v_day text; -- the day in words
  v_worked text; -- the minutes recorded, in words
  n int := 0; -- how many days were warned about
begin -- start
  if not (private.is_backend() or (select private.is_pay_admin())) then -- only the daily job, the owner or Finance
    raise exception 'Only the owner or a Finance admin can check casual hours' using errcode = '42501'; -- plain message for anyone else
  end if; -- end of the check
  select s.casual_min_minutes, s.casual_min_enabled into v_min, v_on from public.billing_settings s; -- reads the minimum and the switch
  v_min := coalesce(v_min, 120); -- 2 hours if not set
  for r in -- each casual working day under the minimum, not yet warned about:
    select d.account_id, d.work_date, private.billing_day_worked_minutes(d.account_id, d.work_date) as worked, -- the person, the day and the minutes recorded
           coalesce(nullif(trim(ac.full_name), ''), 'A casual tutor') as name -- and their name (for the admin alert)
    from ( -- the working days:
      select distinct l.account_id, l.work_date -- each person and day
      from public.billing_pay_lines l -- with a pay line
      join public.billing_staff_pay p on p.account_id = l.account_id and p.employment = 'casual' -- for a casual
      where l.work_date between p_day - 6 and p_day -- in the 7 days up to p_day
        and l.kind in ('session', 'admin') -- for a lesson or admin work (what makes it a working day)
    ) d -- (end of the working days)
    left join public.accounts ac on ac.id = d.account_id -- their account, for their name
    where not exists (select 1 from public.billing_short_day_warnings w where w.account_id = d.account_id and w.work_date = d.work_date) -- not warned about before
  loop -- for each one:
    continue when r.worked >= v_min; -- enough recorded: nothing to say
    insert into public.billing_short_day_warnings (account_id, work_date, worked_minutes) values (r.account_id, r.work_date, r.worked) -- notes the warning
      on conflict do nothing; -- (if two runs meet, only one warns)
    continue when not found; -- the other run warned: skip
    v_day := trim(to_char(r.work_date, 'FMDay FMDD FMMonth')); -- the day in words, for example Monday 4 January
    v_worked := case when r.worked >= 60 then (r.worked / 60) || ' hr ' else '' end || case when r.worked % 60 > 0 or r.worked = 0 then (r.worked % 60) || ' min' else '' end; -- the minutes in words, for example 1 hr 15 min
    perform private.add_notice( -- tells the tutor:
      r.account_id, null, null, 'staff_alert', -- them, about no session or booking, as a staff alert
      'Less than 2 hours recorded for ' || v_day, -- the title
      'On ' || v_day || ' you have ' || trim(v_worked) || ' of paid work recorded. Your contract (clause 2.3) asks you to do and record at least ' -- what is recorded
        || (v_min / 60) || ' hours of work on each day you work. Please record the training, preparation or other set work you did that day on My pay, under Log hours, ' -- what to do
        || 'by the day after the pay week ends. CLG always pays at least what the award requires.', -- by when, and that the award is always met
      now()); -- now (held until quiet hours end)
    for a in -- each owner and Finance admin:
      select ar.account_id -- the person
      from public.account_roles ar -- with the admin role
      left join public.admin_profiles ap on ap.account_id = ar.account_id -- and their admin level
      where ar.role = 'admin' and coalesce(ap.level::text, 'owner') in ('owner', 'finance') -- owner or Finance
    loop -- for each one:
      perform private.add_notice( -- sends a staff alert:
        a.account_id, null, null, 'staff_alert', -- to them, about no session or booking
        r.name || ': less than 2 hours recorded for ' || v_day, -- the title
        r.name || ' has ' || trim(v_worked) || ' of paid work recorded on ' || v_day || ', under the daily minimum of ' || (v_min / 60) || ' hours. ' -- what is recorded
          || 'They have been asked to record the other work they did that day. ' -- what the tutor was told
          || case when v_on then 'If the day is still short when pay is worked out, the app tops it up to the minimum.' -- with the top-up switched on
                  else 'The 2 hr top-up is switched off, so the app will not top it up. Check this with your employment adviser.' end, -- with it switched off
        now()); -- now (held until quiet hours end)
    end loop; -- next admin
    n := n + 1; -- counts the day
  end loop; -- next day
  return n; -- how many days were warned about
end; -- finish
$$; -- end of the function
revoke all on function public.billing_warn_short_casual_days(date) from public, anon; -- not for visitors
grant execute on function public.billing_warn_short_casual_days(date) to authenticated, service_role; -- the daily job, and the owner or Finance (checked inside)

-- ---------------------------------------------------------------------------
-- 3. The casual tutor contract: 2 hours each day worked
-- ---------------------------------------------------------------------------
-- Same approach as 20261227800200_contract_introductory_three_months.sql:
--   * A casual contract draft with the old wording is fixed in place.
--   * A published casual contract with the old wording (and no draft) gets
--     a new fixed draft, for the owner to check under Contracts > Templates
--     and publish. The published version itself is never edited.
--   * Contracts already sent or signed keep their own wording, word for
--     word, because they are what the tutor agreed to.
-- Only exact old sentences are replaced, so other edits (such as the quiet
-- hours change) stay, and the two can run in either order.
do $do$ -- a one-off block
declare -- working values
  v_pairs text[][] := array[ -- each old wording, then its new wording:
    array[ -- clause 2.3, its heading and first part:
      '**2.3 Minimum pay each time you attend.** The awards say a casual must be paid for at least 2 hours each time they attend work. Lessons back to back count as one attendance. CLG groups your lessons into blocks of 2 hours or more where it can, and may fill the rest of a block with paid training, preparation, tutor admin (such as session summaries) or non-tutoring admin work. Gaps between lessons are treated this way:', -- the old wording
      '**2.3 At least 2 hours each day you work.** On each day you do any lessons or admin work for CLG, you must do and record at least 2 hours of paid work. Lessons, the 15 minutes in 2.2, training, preparation, tutor admin (such as session summaries) and non-tutoring admin work all count. CLG groups your lessons into blocks of 2 hours or more where it can. If your lessons on a day add up to less than 2 hours, spend the rest of the 2 hours on the training, preparation or other work CLG has set for you in the CLG App, and record it (2.6). The CLG App warns you, and CLG, when a day you worked has less than 2 hours recorded. CLG always pays at least the minimum the awards require, and tops up your pay if a day is still short. Not doing or not recording this work is a performance matter (3.7). Gaps between lessons are treated this way:'], -- the new wording
    array[ -- clause 2.3, the meal break line:
      'can be your unpaid meal break, once in each attendance, if you are free to use the time as you wish.', -- the old wording
      'can be your unpaid meal break, once each day, if you are free to use the time as you wish.'], -- the new wording
    array[ -- clause 2.3, the long gap line:
      '- A gap of more than 60 minutes ends the attendance. Your next lesson starts a new attendance, which is paid for at least 2 hours.', -- the old wording
      '- A gap of more than 60 minutes is your own unpaid time, unless CLG has set you work for it.'], -- the new wording
    array[ -- clause 2.4, make-up lessons:
      'If a make-up lesson is booked, it is paid in full as its own attendance (see 2.3).', -- the old wording
      'If a make-up lesson is booked, it is paid in full (see 2.3).'], -- the new wording
    array[ -- clause 2.11, travel:
      'Because of this, each home session counts as its own attendance (2.3), so CLG books home sessions for at least 2 hours.', -- the old wording
      'Because of this, CLG books home sessions for at least 2 hours where it can.'], -- the new wording
    array[ -- clause 3.1, availability:
      'Give your availability in blocks of at least 2 hours, because each attendance is paid for at least 2 hours.', -- the old wording
      'Give your availability in blocks of at least 2 hours, because each day you work is at least 2 hours (2.3).'] -- the new wording
  ]; -- end of the list
  v_draft public.employment_contract_templates; -- the casual draft, if any
  v_live public.employment_contract_templates; -- the published casual contract, if any
  v_body text; -- the wording being fixed
  i int; -- which pair
begin -- start
  select * into v_draft from public.employment_contract_templates where contract_type = 'tutor_casual' and status = 'draft'; -- the casual draft, if any
  if v_draft.id is null then -- no draft:
    select * into v_live from public.employment_contract_templates where contract_type = 'tutor_casual' and status = 'published'; -- the published one, if any
  end if; -- end of that choice
  v_body := coalesce(v_draft.body, v_live.body); -- the wording to fix (draft first)
  if v_body is null then return; end if; -- no casual contract at all: nothing to do
  for i in 1 .. array_length(v_pairs, 1) loop -- each pair:
    v_body := replace(v_body, v_pairs[i][1], v_pairs[i][2]); -- swaps the old wording for the new (no change if it is not there)
  end loop; -- next pair
  if v_body = coalesce(v_draft.body, v_live.body) then return; end if; -- nothing changed (already done, or the wording was edited): nothing to do
  if v_draft.id is not null then -- there is a draft:
    update public.employment_contract_templates set body = v_body, updated_at = now() where id = v_draft.id; -- fixes it in place
  else -- only a published version:
    insert into public.employment_contract_templates (contract_type, version, title, body, status) -- adds a new draft for the owner to check:
    values ('tutor_casual', coalesce((select max(version) from public.employment_contract_templates where contract_type = 'tutor_casual'), 0) + 1, -- the next version number,
            v_live.title, v_body, 'draft'); -- the same title, the new wording, as a draft
    raise notice 'A new casual contract draft was made with the 2 hours each day wording. Check it under Contracts > Templates and publish it.'; -- says so
  end if; -- end of the choices
end; -- finish
$do$; -- end of the block
