-- Summary: casual staff can only do training on a day they are already
-- booked to work (Carla, 30 Dec 2026: "they can't do the training unless
-- they are already booked in for work that day (because can't have staff do
-- 15 minutes of training then being legally required to top up their pay
-- for the day to 2 hours").
--
-- Under the awards, a casual must be paid at least 2 hours each day they
-- work (see 20261229800100_casual_daily_minimum_warnings.sql). A short
-- module done on a day with no other work would make a whole 2-hour day.
-- So, for casual staff, training (reading a module while time is recorded,
-- doing a quiz, finishing a module, sending a practice task) only works on
-- an Adelaide day when they have:
--   * a lesson booked (scheduled, done, a no-show, or cancelled with under
--     2 hours' notice by the family or CLG, which is still paid), or
--   * admin work logged for that day.
-- This matches the "working day" in the 2-hour minimum: a day with a paid
-- lesson or admin work.
--
-- Who it applies to: casual staff only (and staff with no pay details yet,
-- who are treated as casual, the safer choice). Part-time and full-time
-- staff have agreed weekly hours, so training any day is fine. The owner is
-- not an employee, so is never stopped.
--
-- Training module: only reads sessions (scheduling), staff pay details and
-- hours entries (billing); writes nothing outside training.
-- Safe to run more than once. Run after 20261229400200.

-- ---------------------------------------------------------------------------
-- 1. Whether the signed-in person can do training today.
-- ---------------------------------------------------------------------------
create or replace function public.training_allowed_today() -- no inputs: the signed-in person, today
returns boolean language sql stable security definer -- true or false; reads with the owner's rights (only about the person asking)
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the answer:
  select private.is_owner() -- the owner (not an employee): always,
    or coalesce((select p.employment in ('part_time', 'full_time') from public.billing_staff_pay p where p.account_id = (select auth.uid())), false) -- part-time or full-time staff: always,
    or exists ( -- casual staff: only with a lesson booked today,
      select 1 from public.sessions se -- from the sessions
      cross join (select coalesce((select half_credit_hours from public.billing_settings limit 1), 2) as hrs) b -- with the "late notice" hours (2 unless set)
      where se.tutor_id = (select auth.uid()) -- their own sessions,
        and (se.starts_at at time zone 'Australia/Adelaide')::date = private.training_today() -- starting today (Adelaide),
        and (se.status::text in ('scheduled', 'completed', 'no_show') -- booked, done, or the student did not come,
             or (se.status::text = 'cancelled' and se.cancelled_by_role in ('family', 'admin') -- or cancelled by the family or CLG
                 and se.starts_at - private.counts_from(se.cancelled_at) < make_interval(hours => b.hrs)))) -- with under 2 hours' notice (still paid)
    or exists ( -- or admin work logged for today
      select 1 from public.billing_hour_logs h -- from the hours entries
      where h.account_id = (select auth.uid()) and h.work_date = private.training_today() -- theirs, for today,
        and h.source = 'staff' and h.work_type = 'admin' and h.status in ('submitted', 'approved', 'returned')) -- admin work they logged (waiting, approved, or sent back to fix)
$$; -- end of the function
revoke all on function public.training_allowed_today() from public, anon; -- not for signed-out visitors
grant execute on function public.training_allowed_today() to authenticated; -- signed-in staff (it only answers about themselves)

-- The plain message when training is not allowed today.
create or replace function private.training_work_day_check() -- runs before a quiz try, a completion or a practice task is saved
returns trigger language plpgsql security definer -- a trigger function; runs with the owner's rights
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the steps:
begin -- start of the steps
  if new.account_id = (select auth.uid()) and not public.training_allowed_today() then -- the person themselves, on a day they are not booked to work:
    raise exception 'Training can only be done on a day you are booked to work (a lesson or admin work), so it is part of your paid hours that day. Please come back on your next working day' using errcode = '42501'; -- refuses, in plain words
  end if; -- end of that check
  return new; -- otherwise it goes ahead (an admin approving a task is not stopped)
end; -- end of the steps
$$; -- end of the function
revoke all on function private.training_work_day_check() from public, anon, authenticated; -- only used by the triggers

-- ---------------------------------------------------------------------------
-- 2. Quiz tries, finishing a module and practice tasks need a work day.
-- ---------------------------------------------------------------------------
drop trigger if exists training_attempts_work_day on public.training_attempts; -- removes the old trigger (so this file can run twice)
create trigger training_attempts_work_day before insert on public.training_attempts -- before each quiz try
  for each row execute function private.training_work_day_check(); -- checks it is a work day
drop trigger if exists training_completions_work_day on public.training_completions; -- removes the old trigger (so this file can run twice)
create trigger training_completions_work_day before insert on public.training_completions -- before each module is finished (a module with no quiz)
  for each row execute function private.training_work_day_check(); -- checks it is a work day
drop trigger if exists training_tasks_work_day on public.training_task_submissions; -- removes the old trigger (so this file can run twice)
create trigger training_tasks_work_day before insert or update of answer on public.training_task_submissions -- before a practice task is sent or changed
  for each row execute function private.training_work_day_check(); -- checks it is a work day

-- ---------------------------------------------------------------------------
-- 3. No time is recorded on a day that is not a work day.
-- ---------------------------------------------------------------------------
-- Edits training_tick in place (from 20261229400100), adding one check
-- before any time is added, so every other rule in it stays as it is.
do $$ -- a one-off block
declare -- working values:
  v_def text; -- the function's current code
  v_old text := E'  select s.state into v_state from private.training_state((select auth.uid()), p_module) s; -- where they are up to\n'; -- the line the check goes before
  v_new text := E'  if not public.training_allowed_today() then -- casual staff on a day they are not booked to work (Carla, 30 Dec 2026):\n'
    || E'    return null; -- no time is recorded (training is not allowed today)\n'
    || E'  end if; -- end of that check\n'; -- the check
begin -- start
  v_def := replace(pg_get_functiondef('public.training_tick(uuid)'::regprocedure), chr(13), ''); -- reads its current code (without Windows line endings from pasting)
  if strpos(v_def, 'training_allowed_today()') > 0 then return; end if; -- already changed: nothing to do
  if strpos(v_def, v_old) = 0 then -- the code has changed since this was written:
    raise exception 'public.training_tick has changed since this update was written. Ask for an updated file.'; -- stops, so nothing half-changes
  end if; -- end of the check
  execute replace(v_def, v_old, v_new || v_old); -- saves the code with the check added
end; -- finish
$$; -- end of the block

-- ---------------------------------------------------------------------------
-- 4. The handbook says so (only adds the line once, after the pay rule).
-- ---------------------------------------------------------------------------
update public.handbook_pages -- changes handbook pages:
set body = replace(body, -- adds a line after the pay rule:
  'It also counts towards your agreed weekly hours.', -- the end of the pay rule
  'It also counts towards your agreed weekly hours.' || chr(10) || '- If you are a casual, you can only do training on a day you are booked to work (a lesson or admin work), so it is part of your paid hours that day. The awards say a casual is paid at least 2 hours each day they work, so CLG does not ask for training on days with no other work.') -- the new line
where body like '%It also counts towards your agreed weekly hours.%' -- pages with the pay rule
  and body not like '%you can only do training on a day you are booked to work%'; -- that do not have the new line yet
