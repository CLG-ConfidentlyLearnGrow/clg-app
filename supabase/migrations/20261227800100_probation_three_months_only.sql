-- Summary: staff probation is now always 3 months, however many sessions or
-- hours someone works in that time (Carla, 27 Dec 2026). Before this,
-- tutors finished early at 30 completed sessions and admin staff at 40
-- approved hours. Module: staff_probation.
--
-- What this file does:
--   1. Removes the early-finish rule: the 40-hour step for admin records and
--      the "target" number on each record are no longer needed, so both go
--      (the app keeps no unused parts).
--   2. Progress now only counts sessions (tutors) or approved hours (admin
--      staff) so far, as information for the review. It no longer decides
--      the due date.
--   3. The due date is the extended date if the owner extended it, otherwise
--      3 months after the start date. This is also quicker, because working
--      out a due date no longer has to count sessions or hours.
--   4. The Staff probation list and the daily reminder are rebuilt to match.
--      The reminder now always says "reached 3 months" (or the extended
--      date).
--   5. Any open probation whose due date moves later gets a fresh reminder
--      on its new date.
--
-- Changes only this module's own table. Safe to run more than once.
-- Run after 20261227600100_account_isolation_fixes.sql.

-- ---------------------------------------------------------------------------
-- 1. Remove the early-finish rule
-- ---------------------------------------------------------------------------
drop trigger if exists admin_target on public.staff_probations; -- removes the step that set 40 hours on new admin records
drop function if exists private.staff_probation_admin_target(); -- and the function behind it, now unused

-- Open probations that were due early (by sessions or hours) but not yet
-- reviewed are reminded again on their new 3-month date. This must run
-- before the column goes, while the old rule can still be checked.
do $do$ -- a one-off block
begin -- start
  if exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'staff_probations' and column_name = 'target') then -- only the first time this file runs (the column is still there)
    update public.staff_probations p -- probation records
    set reminded_on = null -- allows one fresh reminder on the new due date
    where p.status = 'on_probation' -- still on probation
      and p.extended_to is null -- not extended (an extended date does not change)
      and p.reminded_on is not null -- were already reminded
      and p.reminded_on < (p.started_on + make_interval(months => p.months))::date; -- and that reminder was for an early (sessions or hours) date
  end if; -- end of the check
end; -- finish
$do$; -- end of the block

alter table public.staff_probations drop column if exists target; -- removes the sessions or hours number, no longer used

-- ---------------------------------------------------------------------------
-- 2. Progress (information only)
-- ---------------------------------------------------------------------------
-- The old version also gave the day the target was reached, so it is
-- removed first (its result columns change).
drop function if exists private.staff_probation_progress(uuid); -- removes the old version
create function private.staff_probation_progress(p_id uuid) -- which probation
returns numeric -- completed sessions (tutors) or approved hours (admin staff) since the start date
language sql stable security definer -- reads sessions and hours
set search_path = '' -- only fully named tables, for safety
as $$ -- the answer:
  select case -- depends on the role:
    when p.kind = 'tutor' then ( -- a tutor:
      select count(*)::numeric -- counts
      from public.sessions x -- sessions
      where x.tutor_id = p.account_id -- taught by this tutor
        and x.status = 'completed' -- that were completed (not cancelled or missed)
        and x.starts_at >= (p.started_on::timestamp at time zone 'Australia/Adelaide')) -- from the start of the start date in Adelaide (lets the database use its index on start times)
    else ( -- admin staff:
      select round(coalesce(sum(l.minutes), 0) / 60.0, 2) -- adds up the hours, to two decimal places
      from public.billing_hour_logs l -- logged admin hours
      where l.account_id = p.account_id -- this person's
        and l.status = 'approved' -- approved entries only
        and l.work_date >= p.started_on) -- on or after the start date
  end -- end of the choice
  from public.staff_probations p -- the record
  where p.id = p_id -- the one asked for
$$; -- end of the function
revoke all on function private.staff_probation_progress(uuid) from public, anon, authenticated; -- only used inside the database

-- ---------------------------------------------------------------------------
-- 3. The due date: always 3 months (or the extended date)
-- ---------------------------------------------------------------------------
create or replace function private.staff_probation_due_on(p_id uuid) -- which probation
returns date -- the due date
language sql stable security definer -- reads the record
set search_path = '' -- only fully named tables, for safety
as $$ -- the answer:
  select coalesce(p.extended_to, (p.started_on + make_interval(months => p.months))::date) -- the extended date, or the end of the months
  from public.staff_probations p -- the record
  where p.id = p_id -- the one asked for
$$; -- end of the function
revoke all on function private.staff_probation_due_on(uuid) from public, anon, authenticated; -- only used inside the database

-- ---------------------------------------------------------------------------
-- 4. The list for the Staff probation page (owner only)
-- ---------------------------------------------------------------------------
-- Its columns change (no target, no "reached on" day), so the old version
-- is removed first.
drop function if exists public.staff_probation_list(); -- removes the old version
create function public.staff_probation_list() -- no inputs
returns table ( -- one row per probation record:
  id uuid, -- the record's id
  account_id uuid, -- the staff member
  full_name text, -- their name
  kind text, -- tutor or admin
  started_on date, -- the start date
  months smallint, -- how many months it lasts (3)
  done numeric, -- sessions or hours so far (information only)
  time_ends_on date, -- the day the months are up
  extended_to date, -- an extended review date (if any)
  due_on date, -- the day it is due for review
  state text, -- on_track, due_soon, due, passed or ended
  note text, -- the owner's private note
  decided_at timestamptz -- when it was marked passed or ended
) -- end of the columns
language sql stable security definer -- reads sessions and hours after checking who is asking
set search_path = '' -- only fully named tables, for safety
as $$ -- the answer:
  select p.id, p.account_id, a.full_name, p.kind, p.started_on, p.months, -- the record's details and the person's name
         private.staff_probation_progress(p.id), -- sessions or hours so far
         d.time_ends_on, -- when the months are up
         p.extended_to, -- the extended date
         coalesce(p.extended_to, d.time_ends_on), -- the due date: the extended date, or the end of the months
         case -- where it is up to:
           when p.status <> 'on_probation' then p.status -- passed or ended
           when coalesce(p.extended_to, d.time_ends_on) <= private.billing_today() then 'due' -- due now (or overdue)
           when coalesce(p.extended_to, d.time_ends_on) <= private.billing_today() + 14 then 'due_soon' -- due in the next 2 weeks
           else 'on_track' -- otherwise still on probation
         end, -- end of the choice
         p.note, p.decided_at -- the note and the decision time
  from public.staff_probations p -- every probation record
  join public.accounts a on a.id = p.account_id -- with the person's name
  cross join lateral (select (p.started_on + make_interval(months => p.months))::date as time_ends_on) d -- the end of the months, worked out once per record
  where (select private.is_owner()) -- only for the owner (checked once for the whole list, for speed)
  order by (p.status = 'on_probation') desc, coalesce(p.extended_to, d.time_ends_on), a.full_name -- open ones first, soonest due first
$$; -- end of the function
revoke all on function public.staff_probation_list() from public, anon; -- not for signed-out visitors
grant execute on function public.staff_probation_list() to authenticated; -- signed-in people (checked inside)

-- How many probations are due for review now (for the side menu number).
create or replace function public.staff_probation_due_count() -- no inputs
returns int -- the number due
language sql stable security definer -- reads records after checking who is asking
set search_path = '' -- only fully named tables, for safety
as $$ -- the answer:
  select count(*)::int -- counts
  from public.staff_probations p -- probation records
  where (select private.is_owner()) -- only for the owner (checked once, for speed)
    and p.status = 'on_probation' -- still on probation
    and coalesce(p.extended_to, (p.started_on + make_interval(months => p.months))::date) <= private.billing_today() -- and due now or overdue
$$; -- end of the function
revoke all on function public.staff_probation_due_count() from public, anon; -- not for signed-out visitors
grant execute on function public.staff_probation_due_count() to authenticated; -- signed-in people (checked inside)

-- ---------------------------------------------------------------------------
-- 5. The daily run: set up new records and remind the owner
-- ---------------------------------------------------------------------------
-- The same as before, except the reminder no longer mentions sessions or
-- hours, because only the 3 months (or an extended date) make it due.
create or replace function public.staff_probation_daily() -- no inputs: uses today's date
returns int -- how many reminders were sent
language plpgsql security definer -- writes records and notices; checks who is asking below
set search_path = '' -- only fully named tables, for safety
as $$ -- the steps
declare -- working values:
  v_today date := private.billing_today(); -- today in Adelaide
  r record; -- one probation at a time
  n int := 0; -- how many reminders were sent
begin -- start
  if not (private.is_backend() or private.is_owner()) then -- only the daily run or the owner
    raise exception 'Only the owner can run probation reminders' using errcode = '42501'; -- plain message
  end if; -- end of the check

  -- First, set up records for new staff (start date on their pay details in
  -- the last 3 months) who do not have one yet for their role.
  insert into public.staff_probations (account_id, kind, started_on) -- new records:
  select sp.account_id, r2.role::text, sp.started_on -- the person, their role and their start date
  from public.billing_staff_pay sp -- from pay details
  join public.account_roles r2 on r2.account_id = sp.account_id and r2.role::text in ('tutor', 'admin') -- each tutor or admin role they have
  left join public.admin_profiles ap on ap.account_id = sp.account_id -- their admin level, if any
  where sp.started_on is not null -- a start date is saved
    and sp.started_on > (v_today - interval '3 months')::date -- within the last 3 months
    and sp.started_on <= v_today + 180 -- and not silly far ahead
    and not (r2.role::text = 'admin' and coalesce(ap.level::text, 'owner') = 'owner') -- never the owner
  on conflict (account_id, kind) do nothing; -- already has one: leave it

  -- Then remind the owner about each probation that is due and has not been
  -- reminded about for this due date.
  for r in -- each probation due now and not yet reminded for that date:
    select p.id, p.kind, a.full_name, p.extended_to, p.months, x.due_on -- the record, the role, the name, the rules and the due date
    from public.staff_probations p -- probation records
    join public.accounts a on a.id = p.account_id -- with the name
    cross join lateral (select coalesce(p.extended_to, (p.started_on + make_interval(months => p.months))::date) as due_on) x -- the due date, worked out once
    where p.status = 'on_probation' -- still on probation
      and x.due_on <= v_today -- due now or overdue
      and p.reminded_on is distinct from x.due_on -- and not already reminded for this date
  loop -- for each one:
    update public.staff_probations set reminded_on = r.due_on where id = r.id; -- notes the reminder, so it is sent once
    perform private.add_notice(o.account_id, null, null, 'staff_alert', -- an app notice to each owner:
      'Probation review due: ' || r.full_name, -- the title
      r.full_name || ' (' || case when r.kind = 'tutor' then 'tutor' else 'admin' end || ') is due for their probation review. ' -- who
        || case -- why it is due:
             when r.extended_to is not null then 'Their extended probation ends on ' || to_char(r.extended_to, 'FMDD Month YYYY') || '.' -- an extension
             else 'They reached ' || r.months || ' months on ' || to_char(r.due_on, 'FMDD Month YYYY') || '.' -- the months are up
           end -- end of why
        || ' Open Staff probation to mark it passed, extended or ended.', -- what to do
      now()) -- now
    from ( -- the people to tell:
      select ar.account_id from public.account_roles ar -- admins
      join public.admin_profiles ap on ap.account_id = ar.account_id -- with their admin level
      where ar.role = 'admin' and ap.level = 'owner' -- the owner
    ) o; -- (end of the people)
    n := n + 1; -- counts it
  end loop; -- end of the probations
  return n; -- tells the caller how many reminders were sent
end; -- finish
$$; -- end of the function
revoke all on function public.staff_probation_daily() from public, anon; -- not for signed-out visitors
grant execute on function public.staff_probation_daily() to authenticated, service_role; -- the owner (checked inside) and the daily run
