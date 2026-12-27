-- Summary: a tutor must be signed on before recording a no-show, and the
-- app says how long they then work on set work (Carla, 27 Dec 2026).
--
-- Carla: "Require sign-on before a no-show can be recorded." A no-show is
-- paid in full (20261227300100_cancel_move_no_show_rules.sql), and the tutor
-- works on set work for that time. Signing on shows the tutor was there and
-- ready to teach. Owner and Operations admins can still record a no-show
-- (for example to correct a mistake).
--
-- When the casual 2-hour minimum is switched on, a casual tutor whose day
-- has less than 2 hours of sessions is paid up to 2 hours, so they are asked
-- to work that long. public.no_show_work_minutes gives the minutes to work.
--
-- Late cancels (part 3): Carla chose that a tutor can sign on to a session
-- the family or CLG cancelled with under 2 hours' notice and do set work for
-- full pay; without sign-on they get 50% (up to 1 hour).
--
-- Scheduling functions change scheduling; billing_build_pay (billing) only
-- changes billing's own pay lines. Safe to run more than once. Run after
-- every earlier file.

-- ===========================================================================
-- 1. No-show only once signed on (edits record_session_outcome in place)
-- ===========================================================================
do $$ -- the change:
declare -- working values:
  v_def text := pg_get_functiondef('public.record_session_outcome(uuid, public.session_status)'::regprocedure); -- the function's current code
  v_mark text := '  end if; -- (end of the 15-minute check)'; -- the line the new check goes after
begin -- start
  if strpos(v_def, 'Please sign on first') > 0 then return; end if; -- already changed: nothing to do
  if strpos(v_def, v_mark) = 0 then -- not found as expected:
    raise exception 'record_session_outcome has changed since this update was written. Please ask for this file to be updated.'; -- stops, in plain words
  end if; -- end of that check
  v_def := replace(v_def, v_mark, v_mark || E'\n'
    || E'  if p_status = ''no_show'' and not private.is_admin() and v_s.signed_on_at is null then -- a tutor who has not signed on (Carla, 27 Dec 2026):\n'
    || E'    raise exception ''Please sign on first. A no-show can only be recorded once you are signed on and ready to teach'' using errcode = ''22023''; -- plain refusal\n'
    || E'  end if; -- (end of the sign-on check)'); -- adds the check
  execute v_def; -- saves the changed function
end; -- finish
$$; -- end of the block

-- ===========================================================================
-- 2. How long to work on set work after a no-show
-- ===========================================================================
-- The booked minutes; or, when the casual 2-hour minimum is on and the
-- tutor is casual, enough to make 2 hours with their other sessions that
-- day (whichever is more).
create or replace function public.no_show_work_minutes(p_session uuid) -- takes the session
returns int language plpgsql stable security definer -- gives back minutes; reads with the owner's rights (checks below)
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the steps:
declare -- working values:
  v_s public.sessions; -- the session
  v_booked int; -- its booked minutes
  v_others int; -- the tutor's other session minutes that day
  v_min int; -- the casual minimum, when it applies
begin -- start
  select * into v_s from public.sessions where id = p_session; -- reads the session
  if v_s.id is null or not (private.is_admin() or v_s.tutor_id = auth.uid()) then -- not found, or not theirs:
    raise exception 'Session not found' using errcode = 'P0002'; -- plain refusal
  end if; -- end of that check
  v_booked := round(extract(epoch from v_s.ends_at - v_s.starts_at) / 60)::int; -- its booked minutes
  select case when b.casual_min_enabled and p.employment = 'casual' then b.casual_min_minutes end into v_min -- the minimum, if on and the tutor is casual
  from public.billing_settings b -- from the billing settings
  left join public.billing_staff_pay p on p.account_id = v_s.tutor_id; -- with the tutor's employment
  if v_min is null then return v_booked; end if; -- no minimum: the booked time
  select coalesce(sum(round(extract(epoch from o.ends_at - o.starts_at) / 60)), 0)::int into v_others -- the minutes of
  from public.sessions o -- the tutor's other sessions
  where o.tutor_id = v_s.tutor_id and o.id <> v_s.id -- (theirs, not this one)
    and (o.starts_at at time zone 'Australia/Adelaide')::date = (v_s.starts_at at time zone 'Australia/Adelaide')::date -- on the same day (Adelaide),
    and (o.status::text in ('scheduled', 'completed', 'no_show') -- that go ahead (or went ahead),
         or (o.status::text = 'cancelled' and o.signed_on_at is not null)); -- or late cancels they signed on to for set work
  return greatest(v_booked, v_min - v_others); -- the booked time, or up to the minimum
end; -- finish
$$; -- end of the function
revoke all on function public.no_show_work_minutes(uuid) from public, anon; -- not for visitors
grant execute on function public.no_show_work_minutes(uuid) to authenticated; -- signed-in people (checked inside)

-- ===========================================================================
-- 3. Late cancels: sign on and work for full pay, or 50% (Carla, 27 Dec 2026)
-- ===========================================================================
-- Carla chose: when a family (or CLG) cancels with under 2 hours' notice,
-- the tutor can sign on at the session time and do set work for full pay
-- (the 2-hour minimum applies). If they do not sign on, they get 50% of the
-- booked time, up to 1 hour. The family still pays in full either way.

-- Whether a cancelled session was cancelled late by a person at the family
-- or CLG, so the tutor may sign on to do set work.
create or replace function private.late_cancel_for_set_work(p_session uuid) -- takes the session
returns boolean language sql stable security definer -- gives back yes or no; reads with the owner's rights
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the answer:
  select coalesce(( -- yes when:
    select se.status::text = 'cancelled' -- it is cancelled,
       and se.cancelled_by_role in ('family', 'admin') and se.cancelled_by is not null -- by a person at the family or CLG,
       and se.starts_at - private.counts_from(se.cancelled_at) -- with less notice than
           < make_interval(hours => coalesce((select b.half_credit_hours from public.billing_settings b limit 1), 2)) -- the late-notice hours (2 unless set)
    from public.sessions se where se.id = p_session), false) -- (that session; no if not found)
$$; -- end of the function
revoke all on function private.late_cancel_for_set_work(uuid) from public; -- only used inside other functions

-- Sign on: also allowed for a late-cancelled session (edits sign_on in place).
do $$ -- the change:
declare -- working values:
  v_def text := pg_get_functiondef('public.sign_on(uuid, numeric, numeric)'::regprocedure); -- the function's current code
  v_old text := E'  if v_s.status <> ''scheduled'' then'; -- the status check
begin -- start
  if strpos(v_def, 'late_cancel_for_set_work') > 0 then return; end if; -- already changed: nothing to do
  if strpos(v_def, v_old) = 0 then -- not found as expected:
    raise exception 'sign_on has changed since this update was written. Please ask for this file to be updated.'; -- stops, in plain words
  end if; -- end of that check
  v_def := replace(v_def, v_old, E'  if v_s.status <> ''scheduled'' and not private.late_cancel_for_set_work(v_s.id) then -- (a late-cancelled session can be signed on to for set work, Carla 27 Dec 2026)'); -- allows it
  execute v_def; -- saves the changed function
end; -- finish
$$; -- end of the block

-- The signed-in tutor's late-cancelled sessions they can sign on to now
-- (from 30 minutes before the start until the booked finish).
create or replace function public.my_set_work_sign_ons() -- no inputs: the signed-in tutor
returns setof uuid language sql stable security definer -- gives back session ids; reads with the owner's rights
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the sessions:
  select se.id from public.sessions se -- the sessions
  where se.tutor_id = auth.uid() and private.has_aal2() -- of the signed-in tutor (with two-step sign-in),
    and se.signed_on_at is null -- not signed on yet,
    and now() >= se.starts_at - interval '30 minutes' and now() < se.ends_at -- in the sign-on window,
    and private.late_cancel_for_set_work(se.id) -- and cancelled late by the family or CLG
$$; -- end of the function
revoke all on function public.my_set_work_sign_ons() from public, anon; -- not for visitors
grant execute on function public.my_set_work_sign_ons() to authenticated; -- signed-in tutors

-- Pay: a late cancel is paid in full only when the tutor signed on (that is
-- paid by the "already at work" rule); otherwise it falls to the 50% rule
-- (edits billing_build_pay in place).
do $$ -- the change:
declare -- working values:
  v_def text := pg_get_functiondef('public.billing_build_pay(date, date)'::regprocedure); -- the function's current code
  v_old text := E'    elsif r.status::text = ''no_show'' -- the student did not come (Carla, 27 Dec 2026),\n'
             || E'          or (r.status::text = ''cancelled'' and r.cancelled_by_role in (''family'', ''admin'') and r.cancelled_by is not null -- or a person at the family or CLG cancelled\n'
             || E'              and r.starts_at - private.counts_from(r.cancelled_at) < make_interval(hours => s.half_credit_hours)) then -- with less than 2 hours notice:\n'; -- the old full-pay test
begin -- start
  if strpos(v_def, 'late cancels without sign-on get 50%') > 0 then return; end if; -- already changed: nothing to do
  if strpos(v_def, v_old) = 0 then -- not found as expected:
    raise exception 'billing_build_pay has changed since this update was written. Please ask for this file to be updated.'; -- stops, in plain words
  end if; -- end of that check
  v_def := replace(v_def, v_old,
       E'    elsif r.status::text = ''no_show'' then -- the student did not come (Carla, 27 Dec 2026; late cancels without sign-on get 50% below, Carla 27 Dec 2026):\n'); -- only no-shows here
  execute v_def; -- saves the changed function
end; -- finish
$$; -- end of the block
