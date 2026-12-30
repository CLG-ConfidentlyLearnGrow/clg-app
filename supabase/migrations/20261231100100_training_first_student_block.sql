-- Summary: a 2-hour training block before a new casual tutor's first
-- student (Carla, 30 Dec 2026: "they can start their two hour block when
-- they can, but before starting, they are showed that they must be
-- available for 2 hours (this includes the 30 minutes of prep before their
-- first student). They are not required to do the training until they are
-- booked in with their first student. So the 2 hour block is booked into
-- their availability automatically once they have a first confirmed
-- student. So the casual staff doesn't do it whenever, but are rostered for
-- it.").
--
-- What changes (training module):
--   1. public.training_blocks holds each new casual tutor's block: the 2
--      hours ending when their first session starts, on the same day
--      (chosen 30 Dec 2026; Carla can change this). The block covers the
--      30 minutes of preparation for the first student (already paid as
--      "First-session preparation") and 1.5 hours of training, with the
--      session straight after, so the day is well over the 2-hour casual
--      minimum.
--   2. When a session is booked, moved, cancelled or given to another
--      tutor, the block follows the tutor's first upcoming session. It is
--      only made for casual tutors (not admins, part-time or full-time
--      staff, or the owner) who have never had a session. Once their first
--      session has happened, the block stays as a record. The tutor gets a
--      notice when the block is booked or moves.
--   3. A new casual tutor's compulsory modules are not due until their
--      block starts, so they are never held from matching before they have
--      a student. Before this, they became overdue 28 days after joining
--      even with no student, which would stop them ever being matched.
--   4. Until their first session has happened, a new casual tutor can only
--      do training from the start of their block (not before), on that day,
--      or on a day they have admin work logged.
--   5. Three notices still said modules are "paid for their set time"; they
--      now say paid for the time spent.
--
-- Reads sessions (scheduling) and staff pay details (billing); writes only
-- training's own tables and notices. Safe to run more than once. Run after
-- every earlier file.

-- ---------------------------------------------------------------------------
-- 1. The blocks.
-- ---------------------------------------------------------------------------
create table if not exists public.training_blocks ( -- each new casual tutor's training block
  account_id uuid primary key references public.accounts (id) on delete cascade, -- the tutor (one block each; removed with their account)
  session_id uuid references public.sessions (id) on delete set null, -- their first session, which the block comes before
  starts_at timestamptz not null, -- when the block starts (2 hours before the session)
  ends_at timestamptz not null, -- when it ends (when the session starts)
  updated_at timestamptz not null default now(), -- when it was booked or last moved
  check (ends_at > starts_at) -- it ends after it starts
); -- end of the table
alter table public.training_blocks enable row level security; -- turns on access rules
revoke all on public.training_blocks from anon; -- signed-out visitors get nothing
revoke insert, update, delete, truncate on public.training_blocks from authenticated; -- only the steps below write it
grant select on public.training_blocks to authenticated; -- signed-in people can read (the rule below decides which rows)
drop policy if exists "own training block, admins all" on public.training_blocks; -- removes the old rule (so this file can run twice)
create policy "own training block, admins all" on public.training_blocks -- who can see a block
  for select to authenticated -- for signed-in people
  using ((account_id = (select auth.uid()) and (select private.has_aal2())) or (select private.is_admin())); -- their own (two-step login), or a full admin

-- Whether someone is a new casual tutor: a tutor, not an admin or the
-- owner, casual (or with no pay details yet), who has never had a session.
create or replace function private.training_new_casual_tutor(p_account uuid) -- takes the person
returns boolean language sql stable security definer -- true or false; reads with the owner's rights
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the answer:
  select private.account_has_role(p_account, 'tutor') -- a tutor,
    and not private.account_has_role(p_account, 'admin') -- not admin staff (they have admin work days),
    and not coalesce((select p.employment in ('part_time', 'full_time') from public.billing_staff_pay p where p.account_id = p_account), false) -- casual (or no pay details yet),
    and not exists (select 1 from public.sessions se where se.tutor_id = p_account -- with no session
      and (se.status::text in ('completed', 'no_show') or (se.status::text = 'scheduled' and se.starts_at <= now()))) -- that has already happened
$$; -- end of the function
revoke all on function private.training_new_casual_tutor(uuid) from public, anon, authenticated; -- only used inside the database

-- ---------------------------------------------------------------------------
-- 2. Puts a new casual tutor's block before their first upcoming session.
-- ---------------------------------------------------------------------------
create or replace function private.training_place_block(p_account uuid) -- takes the tutor
returns void language plpgsql security definer -- gives back nothing; runs with the owner's rights
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the steps:
declare -- working values:
  se public.sessions; -- their first upcoming session
  b public.training_blocks; -- their block now (if any)
  v_start timestamptz; -- when the block should start
begin -- start of the steps
  if p_account is null or not private.training_new_casual_tutor(p_account) then -- not a new casual tutor (or their first session has happened):
    return; -- the block (if any) stays as a record
  end if; -- end of that check
  select * into b from public.training_blocks where account_id = p_account; -- reads their block
  select * into se from public.sessions s -- reads their first upcoming session:
  where s.tutor_id = p_account and s.status::text = 'scheduled' and s.starts_at > now() -- booked and still to come
  order by s.starts_at limit 1; -- the earliest
  if se.id is null then -- no session to come any more (for example it was cancelled):
    delete from public.training_blocks where account_id = p_account; -- removes the block
    if b.account_id is not null then -- there was one:
      perform private.add_notice(p_account, null, null, 'check_renewal', 'Training block removed', -- tells the tutor
        'Your first session is no longer booked, so your 2-hour training block is removed. CLG will book a new one when your first student is confirmed.', now()); -- why
    end if; -- end of that case
    return; -- finished
  end if; -- end of that case
  v_start := se.starts_at - interval '2 hours'; -- the 2 hours before the session
  if b.account_id is not null and b.starts_at = v_start and b.session_id is not distinct from se.id then -- already in the right place:
    return; -- nothing to change
  end if; -- end of that check
  insert into public.training_blocks (account_id, session_id, starts_at, ends_at, updated_at) -- books the block:
  values (p_account, se.id, v_start, se.starts_at, now()) -- 2 hours ending when the session starts
  on conflict (account_id) do update set session_id = excluded.session_id, starts_at = excluded.starts_at, ends_at = excluded.ends_at, updated_at = now(); -- or moves it
  perform private.add_notice(p_account, null, null, 'check_renewal', -- tells the tutor:
    case when b.account_id is null then 'Training block booked' else 'Training block moved' end, -- booked or moved,
    'Your 2-hour training block is ' || to_char(v_start at time zone 'Australia/Adelaide', 'FMDay FMDD FMMonth, FMHH12:MI am') -- when it starts,
      || ' to ' || to_char(se.starts_at at time zone 'Australia/Adelaide', 'FMHH12:MI am') || ' (Adelaide time), straight before your first session.' -- when it ends,
      || ' Please keep the whole 2 hours free: 30 minutes to prepare for your first student, and the rest for the compulsory training modules under Training. It is all paid.', now()); -- what it is for
end; -- end of the steps
$$; -- end of the function
revoke all on function private.training_place_block(uuid) from public, anon, authenticated; -- only used inside the database

-- Runs after a session is booked or changed (training only reads the session).
create or replace function private.training_session_block() -- runs after a session is added, changed or deleted
returns trigger language plpgsql security definer -- a trigger function; runs with the owner's rights
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the steps:
begin -- start of the steps
  if tg_op = 'DELETE' then -- the session was deleted:
    perform private.training_place_block(old.tutor_id); -- puts that tutor's block right (moves or removes it)
    return null; -- finished
  end if; -- end of the deleted case
  perform private.training_place_block(new.tutor_id); -- puts the tutor's block in the right place
  if tg_op = 'UPDATE' and old.tutor_id is distinct from new.tutor_id then -- the session moved to another tutor:
    perform private.training_place_block(old.tutor_id); -- puts the old tutor's block right too
  end if; -- end of that case
  return null; -- (an after trigger gives nothing back)
end; -- end of the steps
$$; -- end of the function
revoke all on function private.training_session_block() from public, anon, authenticated; -- only used by the trigger
drop trigger if exists training_session_block on public.sessions; -- removes the old trigger (so this file can run twice)
create trigger training_session_block after insert or delete or update of starts_at, status, tutor_id on public.sessions -- after a session is booked, moved, cancelled, deleted or given to another tutor
  for each row execute function private.training_session_block(); -- puts the block right

-- Books blocks for new casual tutors who already have a first session coming.
do $$ -- a one-off block
declare a record; -- one person at a time
begin -- start
  for a in select id from public.accounts loop -- each account
    perform private.training_place_block(a.id); -- books a block if they are a new casual tutor with a session coming
  end loop; -- end of the accounts
end; -- finish
$$; -- end of the block

-- ---------------------------------------------------------------------------
-- 3. A new casual tutor's compulsory modules are due when their block starts.
-- ---------------------------------------------------------------------------
-- Edits training_state in place, adding one case before the usual due date,
-- so every other rule in it stays as it is.
do $$ -- a one-off block
declare -- working values:
  v_def text; -- the function's current code
  v_old text := E'  return query select -- otherwise not done yet:\n'; -- the line the new case goes before
  v_new text := E'  if private.training_new_casual_tutor(p_account) then -- a new casual tutor with no session yet (Carla, 30 Dec 2026):\n'
    || E'    return query select case when exists (select 1 from public.training_blocks tb where tb.account_id = p_account and tb.starts_at <= now()) then ''overdue'' else ''to_do'' end, -- overdue only once their block has started\n'
    || E'      (select (tb.starts_at at time zone ''Australia/Adelaide'')::date from public.training_blocks tb where tb.account_id = p_account), -- due on the day of their block (none until a student is confirmed)\n'
    || E'      c.completed_on, c.expires_on, c.id; -- plus any older completion''s dates\n'
    || E'    return; -- finished\n'
    || E'  end if; -- end of the new tutor case\n'; -- the new case
begin -- start
  v_def := replace(pg_get_functiondef('private.training_state(uuid, uuid)'::regprocedure), chr(13), ''); -- reads its current code (without Windows line endings from pasting)
  if strpos(v_def, 'training_new_casual_tutor(p_account)') > 0 then return; end if; -- already changed: nothing to do
  if strpos(v_def, v_old) = 0 then -- the code has changed since this was written:
    raise exception 'private.training_state has changed since this update was written. Ask for an updated file.'; -- stops, so nothing half-changes
  end if; -- end of the check
  execute replace(v_def, v_old, v_new || v_old); -- saves the code with the new case
end; -- finish
$$; -- end of the block

-- ---------------------------------------------------------------------------
-- 4. A new casual tutor can only do training from the start of their block.
-- ---------------------------------------------------------------------------
create or replace function public.training_allowed_today() -- no inputs: the signed-in person, now
returns boolean language sql stable security definer -- true or false; reads with the owner's rights (only about the person asking)
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the answer:
  select case when private.training_new_casual_tutor((select auth.uid())) then -- a new casual tutor (no session has happened yet):
    exists (select 1 from public.training_blocks tb where tb.account_id = (select auth.uid()) -- only with a block
      and tb.starts_at <= now() and (tb.starts_at at time zone 'Australia/Adelaide')::date = private.training_today()) -- that has started, today,
    or exists (select 1 from public.billing_hour_logs h -- or with admin work logged for today (a working day)
      where h.account_id = (select auth.uid()) and h.work_date = private.training_today() -- theirs, for today,
        and h.source = 'staff' and h.work_type = 'admin' and h.status in ('submitted', 'approved', 'returned')) -- admin work they logged
  else -- everyone else (30 Dec 2026 rule):
    private.is_owner() -- the owner (not an employee): always,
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
  end -- end of the choice
$$; -- end of the function
revoke all on function public.training_allowed_today() from public, anon; -- not for signed-out visitors
grant execute on function public.training_allowed_today() to authenticated; -- signed-in staff (it only answers about themselves)

-- ---------------------------------------------------------------------------
-- 5. Notices say training is paid for the time spent.
-- ---------------------------------------------------------------------------
do $$ -- a one-off block
declare -- working values:
  f text; -- one function at a time
  v_def text; -- its current code
begin -- start
  foreach f in array array['public.training_assign(uuid, uuid, date, text)', 'private.training_study_plan_check(uuid)', 'private.training_term_review_ready()'] loop -- each function with the old wording
    if to_regprocedure(f) is null then continue; end if; -- not there (a different copy): skips it
    v_def := replace(pg_get_functiondef(f::regprocedure), chr(13), ''); -- reads its code
    if strpos(v_def, 'set time') = 0 then continue; end if; -- already changed: skips it
    v_def := replace(v_def, 'It is paid for its set time', 'It is paid for the time you spend on it'); -- one module
    v_def := replace(v_def, 'They are paid for their set time', 'They are paid for the time you spend on them'); -- several modules
    execute v_def; -- saves the new wording
  end loop; -- end of the functions
end; -- finish
$$; -- end of the block

-- ---------------------------------------------------------------------------
-- 6. The handbook says how new tutors do training (added once).
-- ---------------------------------------------------------------------------
update public.handbook_pages -- changes handbook pages:
set body = replace(body, -- adds a line after the casual work-day rule:
  'so CLG does not ask for training on days with no other work.', -- the end of that rule
  'so CLG does not ask for training on days with no other work.' || chr(10) || '- New casual tutors: your compulsory training is not due until your first student is confirmed. CLG then books a 2-hour training block straight before your first session: 30 minutes to prepare for your student, and the rest for the compulsory modules. Keep the whole 2 hours free. You can start the training when your block starts.') -- the new line
where body like '%so CLG does not ask for training on days with no other work.%' -- pages with the work-day rule
  and body not like '%New casual tutors: your compulsory training is not due%'; -- that do not have the new line yet
