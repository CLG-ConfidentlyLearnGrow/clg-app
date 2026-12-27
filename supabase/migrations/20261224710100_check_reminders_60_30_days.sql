-- Summary: check renewal reminders move to 60 days and 30 days before a
-- check expires, for every CLG staff member who has checks recorded
-- (Carla's notes, 21 Dec 2026). Before this, reminders came at 6 weeks and
-- 2 weeks.
--
-- What it covers: every check kind the app records (working with children
-- checks for each state, RRHAN-EC Fundamentals and Masterclass, first aid
-- and police checks). Carla asked for reminders before "child safe scheme"
-- expiry, which she meant as RRHAN-EC and each state's version of it; using
-- the same timing for every check keeps the rule simple and gives everyone
-- two months to renew a working with children check as well.
--
-- Who is reminded:
--   * the staff member themselves, at 60 days and again at 30 days, with an
--     app notice (it also reaches their phone if they turned on pop-up
--     notifications);
--   * CLG's admins, at 30 days, so someone can follow up in time.
-- Checks are kept on a staff member's tutor profile, so this covers everyone
-- with an active tutor profile, including admins who also tutor. Staff who
-- have no tutor profile (admin work only) have no checks in the app yet; if
-- CLG wants their checks tracked too, that is a separate change.
--
-- The reminder columns are renamed to match the new timing. A check already
-- reminded under the old timing keeps its marks, so nobody gets a repeat.
-- The daily job (9am Adelaide, set up in 20261103000600) keeps running this
-- function, so nothing else needs to change. Safe to run more than once.

-- ---------------------------------------------------------------------------
-- 1. Rename the reminder marks (only if the old names are still there)
-- ---------------------------------------------------------------------------
do $$ -- a block that can check before acting
begin -- start of the block
  if exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'tutor_checks' and column_name = 'reminded_6w_at') then -- the first mark still has its old name:
    alter table public.tutor_checks rename column reminded_6w_at to reminded_60d_at; -- it becomes the 60-day mark
  end if; -- end of the first rename
  if exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'tutor_checks' and column_name = 'reminded_2w_at') then -- the second mark still has its old name:
    alter table public.tutor_checks rename column reminded_2w_at to reminded_30d_at; -- it becomes the 30-day mark
  end if; -- end of the second rename
end; -- end of the block
$$; -- runs the block
comment on column public.tutor_checks.reminded_60d_at is 'When the first renewal reminder was sent (60 days before expiry).'; -- explains the column to anyone reading the database
comment on column public.tutor_checks.reminded_30d_at is 'When the second renewal reminder was sent (30 days before expiry); admins are told then too.'; -- explains the column to anyone reading the database

-- ---------------------------------------------------------------------------
-- 2. The daily reminder job, with the new timing and every staff member
-- ---------------------------------------------------------------------------
create or replace function private.queue_check_reminders() -- no inputs; gives back how many reminders it sent
returns integer -- the number of checks it reminded about
language plpgsql security definer -- runs with full access (it is called by the daily job only)
set search_path = '' -- only fully named tables, for safety
as $$ -- the job
declare -- its working values:
  r record; -- one check being looked at
  v_count integer := 0; -- how many reminders were sent
  v_name text; -- the check's name in words
begin -- start of the job
  for r in -- goes through each check that needs a reminder:
    select c.*, a.full_name as staff_name -- the check and the staff member's name
    from public.tutor_checks c -- from the checks
    join public.accounts a on a.id = c.tutor_id -- with the staff member's account
    join public.tutor_profiles tp on tp.account_id = c.tutor_id and tp.active -- only staff whose tutor profile is switched on (not someone who has left)
    where c.verified_at is not null -- only checks CLG has verified
      and c.expires_on >= current_date -- not already expired
      and c.expires_on <= current_date + 60 -- expiring within 60 days
      and not exists ( -- and there is no newer check of the same kind (a renewal stops reminders for the old one):
        select 1 from public.tutor_checks n -- another check
        where n.tutor_id = c.tutor_id and n.kind = c.kind and n.id <> c.id -- for the same person and kind
          and n.expires_on > c.expires_on and n.declined_at is null -- that lasts longer and was not declined
      ) -- end of the renewal check
      and ( -- and a reminder is due:
        c.reminded_60d_at is null -- the first one has not been sent,
        or (c.expires_on <= current_date + 30 and c.reminded_30d_at is null) -- or it is within 30 days and the second has not been sent
      ) -- end of the "due" check
    for update of c skip locked -- locks each check while it is handled (and skips any another run is handling)
  loop -- for each one:
    v_name := case r.kind::text -- the check's name in words (the same names the app shows):
      when 'wwcc_sa' then 'SA Working With Children Check' -- South Australia
      when 'wwcc_nsw' then 'NSW Working With Children Check' -- New South Wales
      when 'wwc_vic' then 'VIC Working with Children Check' -- Victoria
      when 'blue_card_qld' then 'QLD blue card' -- Queensland
      when 'wwc_wa' then 'WA Working with Children Check' -- Western Australia
      when 'rwvp_tas' then 'TAS Registration to Work with Vulnerable People' -- Tasmania
      when 'wwvp_act' then 'ACT Working with Vulnerable People registration' -- the ACT
      when 'ochre_card_nt' then 'NT Working with Children Clearance (Ochre Card)' -- the Northern Territory
      when 'rrhan_ec_fundamentals' then 'RRHAN-EC Fundamentals' -- RRHAN-EC Fundamentals
      when 'rrhan_ec_masterclass' then 'RRHAN-EC Masterclass' -- RRHAN-EC Masterclass
      when 'vic_wwc_training' then 'VIC mandatory child safety training' -- Victoria's training (added 27 Dec 2026)
      when 'police_check' then 'police check' -- police check
      when 'first_aid' then 'first aid certificate' -- first aid
      else replace(r.kind::text, '_', ' ') -- any newer kind: its code with spaces
    end; -- end of the names
    perform private.add_notice(r.tutor_id, null, null, 'check_renewal', 'Time to renew: ' || v_name, -- an app notice to the staff member:
      'Your ' || v_name || ' expires on ' || to_char(r.expires_on, 'FMDD FMMonth YYYY') -- when it expires,
      || ' (in ' || (r.expires_on - current_date) || ' days). Please renew it and add the new certificate under Dashboard > Checks, so your work with students can carry on.', -- how long is left and what to do
      now()); -- sent now (held until quiet hours end)
    if r.expires_on <= current_date + 30 then -- 30 days or less:
      perform private.notify_admins('Check expiring: ' || r.staff_name, -- an alert to CLG's admins:
        r.staff_name || '''s ' || v_name || ' expires on ' || to_char(r.expires_on, 'FMDD Mon') -- whose check and when,
        || '. They have been reminded. Without a renewed check they cannot see or be matched with students who need it.'); -- and what happens if it is not renewed
      update public.tutor_checks -- marks the check:
      set reminded_30d_at = now(), reminded_60d_at = coalesce(reminded_60d_at, now()) -- second reminder sent (and the first, if it was skipped)
      where id = r.id; -- for this check
    else -- more than 30 days:
      update public.tutor_checks set reminded_60d_at = now() where id = r.id; -- marks the first reminder sent
    end if; -- end of the timing choice
    v_count := v_count + 1; -- counts it
  end loop; -- end of the checks
  return v_count; -- gives back how many were sent
end; -- end of the job
$$; -- end of the function
revoke all on function private.queue_check_reminders() from public; -- only the database's own daily job runs it
