-- Summary: the casual 2-hour minimum is worked out for each attendance,
-- not each day (proposed 27 Dec 2026, for Carla to decide).
--
-- The awards (Miscellaneous Award cl 11.2, Post-Secondary Award cl 11.4)
-- say a casual is paid at least 2 hours "for each engagement" or each time
-- they attend work. Before this file, the app added up a whole day: a tutor
-- with a 1-hour session at 9am and another at 6pm worked 2 hours that day,
-- so got no top-up, although they attended work twice with a long gap.
--
-- Now sessions on the same day belong to one attendance while the gap
-- between them is 60 minutes or less (the casual contract's longest break;
-- the owner can change it under Billing > Pay > Pay period and casual
-- minimum). A longer gap starts a new attendance, and each attendance under
-- 2 hours gets its own top-up. Lines with no clock time (admin hours, which
-- are logged as minutes for a day) count towards the day's first
-- attendance, or form an attendance on their own on a day with no sessions.
--
-- Still only when the owner has the casual minimum switched on, and still
-- only session and admin lines count (late-cancel pay alone is not
-- attending work). Lines already sent to Xero are never changed.
--
-- Billing module only. Safe to run more than once. Run after every earlier
-- file.

-- ===========================================================================
-- 1. The longest gap inside one attendance (an owner setting)
-- ===========================================================================
alter table public.billing_settings add column if not exists casual_min_gap_minutes int not null default 60; -- the longest gap between sessions that still counts as one attendance
do $$ -- adds its limits once:
begin -- start
  if not exists (select 1 from pg_constraint where conname = 'billing_settings_casual_min_gap_check') then -- not added yet:
    alter table public.billing_settings add constraint billing_settings_casual_min_gap_check check (casual_min_gap_minutes between 0 and 240); -- 0 to 4 hours
  end if; -- end of that check
end; -- finish
$$; -- end of the block

-- ===========================================================================
-- 2. More than one top-up a day
-- ===========================================================================
-- Before: one top-up line per person per day. Now one per attendance, told
-- apart by their notes (which give the attendance's times).
drop index if exists public.billing_pay_lines_topup_once; -- removes the "one a day" rule
create unique index if not exists billing_pay_lines_topup_per_attendance on public.billing_pay_lines (account_id, work_date, note) where kind = 'min_topup'; -- one top-up per attendance

-- ===========================================================================
-- 3. The top-ups for each attendance
-- ===========================================================================
create or replace function private.billing_casual_min_topups(p_from date, p_to date) -- takes the first and last day
returns void language plpgsql security definer -- adds pay lines with the owner's rights
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the steps:
declare -- working values:
  s public.billing_settings; -- the billing settings
  r record; -- one attendance
begin -- start
  select * into s from public.billing_settings; -- reads the settings
  if s.id is null or not s.casual_min_enabled then return; end if; -- switched off: nothing to add
  for r in -- for each attendance under the minimum:
    with lines as ( -- the casual's session and admin lines:
      select l.account_id, l.work_date, l.minutes, l.work_kind, -- who, which day, how long, what work
             se.starts_at, se.ends_at -- and the session's clock times (blank for admin hours)
      from public.billing_pay_lines l -- from the pay lines
      join public.billing_staff_pay p on p.account_id = l.account_id and p.employment = 'casual' -- of casual staff
      left join public.sessions se on se.id = l.session_id -- with their session, if any
      where l.work_date between p_from and p_to -- in these days
        and l.kind in ('session', 'admin') -- session and admin work only
        and not exists ( -- and not on a day that already has a top-up sent to Xero:
          select 1 from public.billing_pay_lines t -- (a top-up line
          where t.account_id = l.account_id and t.work_date = l.work_date and t.kind = 'min_topup') -- for that person and day)
    ), ordered as ( -- each timed line, with the latest finish before it:
      select *, max(ends_at) over (partition by account_id, work_date order by starts_at, ends_at -- the latest finish so far
                                   rows between unbounded preceding and 1 preceding) as prev_end -- (of the lines before this one)
      from lines where starts_at is not null -- only lines with clock times
    ), marked as ( -- each timed line, with its attendance number:
      select *, sum(case when prev_end is null or starts_at - prev_end > make_interval(mins => s.casual_min_gap_minutes) then 1 else 0 end) -- a new attendance after a long gap
                  over (partition by account_id, work_date order by starts_at, ends_at) as attendance -- counted through the day
      from ordered -- (from the timed lines)
    ), timed as ( -- each attendance with clock times:
      select account_id, work_date, attendance, sum(minutes)::int as worked, -- who, which day, which attendance, and the minutes
             min(starts_at) as starts_at, max(ends_at) as ends_at, -- its start and finish
             (array_agg(work_kind order by minutes desc))[1] as main_kind -- and its main kind of work
      from marked group by account_id, work_date, attendance -- (one row each)
    ), untimed as ( -- admin hours and other lines with no clock time, per day:
      select account_id, work_date, sum(minutes)::int as worked, -- who, which day and the minutes
             (array_agg(work_kind order by minutes desc))[1] as main_kind -- and the main kind of work
      from lines where starts_at is null group by account_id, work_date -- (one row per person per day)
    ), attendances as ( -- every attendance:
      select t.account_id, t.work_date, t.starts_at, t.ends_at, -- a timed attendance,
             t.worked + case when t.attendance = 1 then coalesce(u.worked, 0) else 0 end as worked, -- with the untimed minutes added to the first one
             t.main_kind -- and its main kind of work
      from timed t left join untimed u on u.account_id = t.account_id and u.work_date = t.work_date -- (matched by person and day)
      union all -- plus
      select u.account_id, u.work_date, null, null, u.worked, u.main_kind -- a day with only untimed lines, as one attendance
      from untimed u -- (from the untimed lines)
      where not exists (select 1 from timed t where t.account_id = u.account_id and t.work_date = u.work_date) -- when that day has no sessions
    ) -- end of the steps
    select * from attendances where worked < s.casual_min_minutes -- those under the minimum
  loop -- for each one:
    perform private.billing_add_pay_line(r.account_id, r.work_date, 'min_topup', r.main_kind, null, -- adds a top-up line
      s.casual_min_minutes - r.worked, -- for the minutes short
      case when r.starts_at is null then 'Top-up to the 2 hr minimum for a casual attendance' -- with a note: no times for admin-only days,
           else format('Top-up to the 2 hr minimum for a casual attendance (%s to %s)', -- otherwise with its times
                       to_char(r.starts_at at time zone 'Australia/Adelaide', 'FMHH12:MIam'), -- the start (Adelaide time)
                       to_char(r.ends_at at time zone 'Australia/Adelaide', 'FMHH12:MIam')) end); -- and the finish
  end loop; -- next attendance
end; -- finish
$$; -- end of the function
revoke all on function private.billing_casual_min_topups(date, date) from public; -- only used inside billing

-- ===========================================================================
-- 4. Working out pay uses the attendance top-ups (edits billing_build_pay in place)
-- ===========================================================================
do $$ -- the change:
declare -- working values:
  v_def text := pg_get_functiondef('public.billing_build_pay(date, date)'::regprocedure); -- the function's current code
  v_start int; -- where the old daily top-up starts
  v_end int; -- where it ends
begin -- start
  if strpos(v_def, 'billing_casual_min_topups') > 0 then return; end if; -- already changed: nothing to do
  v_start := strpos(v_def, '  -- Casual 2 hr minimum for each day worked'); -- finds the old daily top-up
  v_end := strpos(v_def, '  perform private.billing_build_penalty_pay'); -- and the step after it
  if v_start = 0 or v_end = 0 or v_end < v_start then -- not found as expected:
    raise exception 'billing_build_pay has changed since this update was written. Please ask for this file to be updated.'; -- stops, in plain words
  end if; -- end of that check
  v_def := left(v_def, v_start - 1) -- keeps everything before it,
    || E'  -- Casual 2 hr minimum for each attendance (sessions with gaps of 60 minutes\n'
    || E'  -- or less, by default), when switched on (27 Dec 2026). Late-cancel pay\n'
    || E'  -- alone is not attending work.\n'
    || E'  perform private.billing_casual_min_topups(p_from, p_to);\n\n'
    || substr(v_def, v_end); -- and everything from the next step on
  execute v_def; -- saves the changed function
end; -- finish
$$; -- end of the block
