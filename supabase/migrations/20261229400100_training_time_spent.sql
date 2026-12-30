-- Summary: training records the time each person really spends on a
-- module (Carla, 29 Dec 2026: "the app just records how much time was
-- spent doing each module, because people who are paid at higher rates
-- will be getting through them quicker").
--
-- What changes (training module, its own tables only):
--   1. public.training_time keeps one running total per person per module
--      they have not finished yet: the seconds they have spent on it.
--   2. public.training_tick adds time while the person has a paid module
--      (compulsory, or assigned to them) open and is active. The page asks it once a minute, and stops asking when
--      the page is hidden or the person has done nothing for 5 minutes, so
--      the time pauses when they are away. It can never add more time than
--      has really passed, and the time adds up over several visits.
--   3. When a module is finished, its completion keeps the recorded time
--      (in whole minutes, rounded up) and the running total is deleted, so
--      only what pay needs is kept.
--   4. public.training_confirm_time lets the person check the recorded time
--      until the end of the day they finish (Adelaide time), and change it
--      with a reason (for example reading offline, or a connection fault).
--      Pay waits for this, or for that day to end. Carla (30 Dec 2026)
--      chose the end of the day. Admins can give more days in Training
--      setup ("Days to check the time"), so it is easy to change.
--   5. The set time on a module is now a guide only ("about 10 min"). It
--      still counts towards the 3 hours each quarter for CLG certified, so
--      certification is the same for everyone however fast they read.
--
-- What is recorded: only the seconds spent on each module. Nothing about
-- what the person clicks, types or looks at, and nothing outside the
-- training pages. The person and full admins can see it.
--
-- Safe to run more than once. Run before 20261229400200.

-- ---------------------------------------------------------------------------
-- 1. Running totals of time on modules not finished yet.
-- ---------------------------------------------------------------------------
create table if not exists public.training_time ( -- time spent on a module so far, per person
  account_id uuid not null references public.accounts (id) on delete cascade, -- whose time it is (removed with their account)
  module_id uuid not null references public.training_modules (id) on delete cascade, -- which module (removed with a deleted draft)
  seconds int not null default 0 check (seconds between 0 and 28800), -- the seconds spent so far (at most 8 hours)
  last_tick_at timestamptz not null default now(), -- when time was last added
  primary key (account_id, module_id) -- one running total per person per module
); -- end of the table

-- Access rules: the person (with two-step login) and full admins can read it.
alter table public.training_time enable row level security; -- turns on access rules
revoke all on public.training_time from anon; -- signed-out visitors get nothing
revoke insert, update, delete, truncate on public.training_time from authenticated; -- only the steps below write it
grant select on public.training_time to authenticated; -- signed-in people can read (the rule below decides which rows)
drop policy if exists "own training time, admins all" on public.training_time; -- removes the old rule (so this file can run twice)
create policy "own training time, admins all" on public.training_time -- who can see time spent
  for select to authenticated -- for signed-in people
  using ((account_id = (select auth.uid()) and (select private.has_aal2())) or (select private.is_admin())); -- their own (two-step login), or a full admin

-- ---------------------------------------------------------------------------
-- 2. The recorded time on each completion.
-- ---------------------------------------------------------------------------
alter table public.training_completions add column if not exists recorded_minutes int check (recorded_minutes is null or recorded_minutes between 0 and 480); -- the time the app recorded (blank for modules finished before 29 Dec 2026)
alter table public.training_completions add column if not exists claimed_minutes int check (claimed_minutes is null or claimed_minutes between 1 and 480); -- the time the person changed it to (blank when they kept the recorded time)
alter table public.training_completions add column if not exists claim_reason text check (claim_reason is null or char_length(claim_reason) between 5 and 300); -- why they changed it
alter table public.training_completions add column if not exists time_confirmed_at timestamptz; -- when they checked the time (blank if they have not)
grant select (recorded_minutes, claimed_minutes, claim_reason, time_confirmed_at) on public.training_completions to authenticated; -- people who can see the completion can see its time (the access rules still apply)

-- How long after finishing the person can check the time: 0 means until the
-- end of the day they finish; 1 means until the end of the next day, and so on.
alter table public.training_settings add column if not exists time_check_days int not null default 0 check (time_check_days between 0 and 7); -- days after the finishing day (0: the same day only)
grant select (time_check_days) on public.training_settings to authenticated; -- staff can read it (the access rules still apply)
grant update (time_check_days) on public.training_settings to authenticated; -- full admins can change it (the access rules still apply)

-- Whether the time of a module finished on a day can still be checked.
create or replace function private.training_time_check_open(p_completed_on date) -- takes the day it was finished (Adelaide)
returns boolean language sql stable security definer -- true or false; reads the settings with the owner's rights
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the answer:
  select private.training_today() <= p_completed_on + coalesce((select s.time_check_days from public.training_settings s where s.id), 0) -- today is still within the days allowed
$$; -- end of the function
revoke all on function private.training_time_check_open(date) from public, anon, authenticated; -- only used inside the database

-- The time a completion is paid for: the changed time, else the recorded
-- time, else (nothing recorded) the module's guide time.
create or replace function private.training_pay_minutes(p_claimed int, p_recorded int, p_guide int) -- takes the changed, recorded and guide times
returns int language sql immutable -- the same answer for the same times
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the choice:
  select coalesce(p_claimed, nullif(p_recorded, 0), p_guide) -- changed time first, then recorded time, then the guide time
$$; -- end of the function
revoke all on function private.training_pay_minutes(int, int, int) from public, anon, authenticated; -- only used inside the database

-- ---------------------------------------------------------------------------
-- 3. Adds time while the person is on a module.
-- ---------------------------------------------------------------------------
create or replace function public.training_tick(p_module uuid) -- takes the module they are on
returns int language plpgsql security definer -- gives back the minutes so far; runs with the owner's rights (checks below)
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the steps:
declare -- working values:
  m public.training_modules; -- the module
  v_state text; -- where they are up to with it
  v_seconds int; -- the seconds so far
begin -- start of the steps
  if not private.training_staff() then -- not a tutor or admin with two-step login:
    return null; -- nothing to record
  end if; -- end of that check
  select * into m from public.training_modules where id = p_module; -- reads the module
  if not found or m.status <> 'published' or not private.training_fits((select auth.uid()), m.audience) then -- missing, not published, or not for them:
    return null; -- nothing to record
  end if; -- end of that check
  if not (m.required or exists (select 1 from public.training_assignments a where a.account_id = (select auth.uid()) and a.module_id = p_module)) then -- not compulsory and not assigned to them:
    return null; -- not paid automatically, so no time is recorded
  end if; -- end of that check
  select s.state into v_state from private.training_state((select auth.uid()), p_module) s; -- where they are up to
  if v_state = 'done' then -- already finished and nothing due:
    return null; -- going back over it is not recorded (it is not paid again)
  end if; -- end of that check
  insert into public.training_time as t (account_id, module_id, seconds, last_tick_at) -- adds the time:
  values ((select auth.uid()), p_module, 60, now()) -- a first minute for a new module
  on conflict (account_id, module_id) do update -- a module already started:
    set seconds = least(28800, t.seconds + least(60, greatest(0, extract(epoch from now() - t.last_tick_at)::int))), -- adds the time since the last minute (at most a minute, so it never adds more than has passed)
        last_tick_at = now() -- and notes when
  returning seconds into v_seconds; -- keeps the total
  return ceil(v_seconds / 60.0)::int; -- gives back the whole minutes so far
end; -- end of the steps
$$; -- end of the function
revoke all on function public.training_tick(uuid) from public, anon; -- not for signed-out visitors
grant execute on function public.training_tick(uuid) to authenticated; -- signed-in staff (checked inside)

-- ---------------------------------------------------------------------------
-- 4. A finished module keeps its recorded time; the running total goes.
-- ---------------------------------------------------------------------------
create or replace function private.training_completion_time() -- runs before a completion is added
returns trigger language plpgsql security definer -- a trigger function; runs with the owner's rights
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the steps:
declare -- working values:
  v_seconds int; -- the seconds recorded
begin -- start of the steps
  delete from public.training_time t -- removes the running total (it is no longer needed)
  where t.account_id = new.account_id and t.module_id = new.module_id -- for this person and module
  returning t.seconds into v_seconds; -- keeping its seconds
  new.recorded_minutes := ceil(coalesce(v_seconds, 0) / 60.0)::int; -- the recorded time in whole minutes, rounded up (0 when none was recorded)
  return new; -- the completion goes ahead
end; -- end of the steps
$$; -- end of the function
revoke all on function private.training_completion_time() from public, anon, authenticated; -- only used by the trigger
drop trigger if exists training_completion_time on public.training_completions; -- removes the old trigger (so this file can run twice)
create trigger training_completion_time before insert on public.training_completions -- before each new completion
  for each row execute function private.training_completion_time(); -- records its time

-- ---------------------------------------------------------------------------
-- 5. The person checks the recorded time, and can change it with a reason.
-- ---------------------------------------------------------------------------
create or replace function public.training_confirm_time(p_completion uuid, p_minutes int, p_reason text default null) -- takes the completion, the minutes and any reason
returns void language plpgsql security definer -- gives back nothing; runs with the owner's rights (checks below)
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the steps:
declare -- working values:
  c public.training_completions; -- the completion
  v_offered int; -- the time the app offered
  v_reason text := nullif(trim(coalesce(p_reason, '')), ''); -- the reason, tidied (blank if none)
begin -- start of the steps
  if not private.training_staff() then -- not a tutor or admin with two-step login:
    raise exception 'Please sign in with two-step login to do training' using errcode = '42501'; -- refuses, in plain words
  end if; -- end of that check
  select * into c from public.training_completions where id = p_completion and account_id = (select auth.uid()); -- reads their own completion
  if not found or not c.paid or c.recorded_minutes is null then -- not theirs, not paid, or from before times were recorded:
    raise exception 'There is no time to check for this module' using errcode = '22023'; -- refuses, in plain words
  end if; -- end of that check
  if c.time_confirmed_at is not null or not private.training_time_check_open(c.completed_on) then -- already checked, or the day to check it has ended:
    raise exception 'The time for this module can no longer be changed. Please ask CLG if it is wrong' using errcode = '22023'; -- refuses, in plain words
  end if; -- end of that check
  if p_minutes is null or p_minutes < 1 or p_minutes > 480 then -- no time, or an odd one:
    raise exception 'Please enter the minutes you spent, from 1 to 480' using errcode = '22023'; -- asks again, in plain words
  end if; -- end of that check
  v_offered := private.training_pay_minutes(null, c.recorded_minutes, c.minutes); -- the time the app offered (recorded, or the guide time if none)
  if p_minutes <> v_offered and (v_reason is null or char_length(v_reason) < 5) then -- changed without a reason:
    raise exception 'Please say why the time is different, for example "I read the lessons offline"' using errcode = '22023'; -- asks for one, in plain words
  end if; -- end of that check
  update public.training_completions -- saves the check:
  set claimed_minutes = case when p_minutes <> v_offered then p_minutes end, -- the new time, only if it changed
      claim_reason = case when p_minutes <> v_offered then left(v_reason, 300) end, -- and why
      time_confirmed_at = now() -- and when they checked it
  where id = c.id; -- this completion only
end; -- end of the steps
$$; -- end of the function
revoke all on function public.training_confirm_time(uuid, int, text) from public, anon; -- not for signed-out visitors
grant execute on function public.training_confirm_time(uuid, int, text) to authenticated; -- signed-in staff (checked inside)

-- ---------------------------------------------------------------------------
-- 6. The handbook says how training is paid now (only swaps the exact old
--    sentence, so anything Carla changed by hand is kept).
-- ---------------------------------------------------------------------------
update public.handbook_pages -- changes handbook pages:
set body = replace(body, -- swaps one exact sentence:
  '- Compulsory training is paid for its set time once you finish it (for example 15 minutes), however long you take. It also counts towards your agreed weekly hours.', -- the old rule
  '- Compulsory training, and training CLG assigns to you, is paid for the time you really spend on it. The app records this while you have a module open, and pauses when you leave the page or do nothing for 5 minutes. Each module shows a guide time (for example "About 10 min"). When you finish, check the recorded time, and change it with a reason if it is wrong (for example if you read part of it offline). It also counts towards your agreed weekly hours.') -- the new rule
where body like '%Compulsory training is paid for its set time once you finish it (for example 15 minutes)%'; -- only pages with the old sentence
