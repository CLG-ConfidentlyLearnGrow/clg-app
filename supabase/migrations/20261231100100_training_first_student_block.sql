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
--   1. public.training_blocks holds each new casual tutor's block: 2 hours
--      on the day of their first session, inside their available times,
--      ending by the time the session starts (straight before it whenever
--      their times allow; chosen 30 Dec 2026, Carla can change this). If 2
--      hours do not fit their available times that day, the block is the 2
--      hours straight before the session, and the tutor and admins are told.
--      The block covers the 30 minutes of preparation for the first student
--      (already paid as "First-session preparation") and 1.5 hours of
--      training. The 8 safety modules have a guide time of about 70
--      minutes, so they fit. The rest of the starting course is due 28 days
--      after the block, on later working days.
--   2. When a session is booked, moved, cancelled, deleted or given to
--      another tutor, the block follows the tutor's first upcoming session
--      (but a block that has started is not moved). It is only made for
--      casual tutors (not admins, part-time or full-time staff, or the
--      owner) who have never had a session. Once their first session has
--      happened, the block stays as a record. The tutor gets a notice when
--      the block is booked or moves.
--   2a. The block is busy time: free times for booking, moving and
--      make-ups leave it out, and no session can be booked into it.
--   3. A new casual tutor's compulsory modules are not due until they have
--      a block, so they are never held from matching before they have a
--      student. The safety modules are due in the block and become overdue
--      when it ends (which holds new matches). 30 minutes before the first
--      session, if any safety module is not finished, admins are told
--      straight away so CLG can decide about the session, and the tutor is
--      reminded.
--   4. Until their first session has happened, a new casual tutor can only
--      do training from the start of their block (not before), on that day,
--      or on a day they have admin work logged.
--   5. Three notices still said modules are "paid for their set time"; they
--      now say paid for the time spent.
--
-- Reads sessions, available times and time off (scheduling) and staff pay
-- details (billing); writes only training's own tables and notices. The
-- scheduling free-time checks get one extra line each that reads the block.
-- Safe to run more than once. Run after every earlier file.

-- ---------------------------------------------------------------------------
-- 1. The blocks.
-- ---------------------------------------------------------------------------
create table if not exists public.training_blocks ( -- each new casual tutor's training block
  account_id uuid primary key references public.accounts (id) on delete cascade, -- the tutor (one block each; removed with their account)
  session_id uuid references public.sessions (id) on delete set null, -- their first session, which the block comes before
  starts_at timestamptz not null, -- when the block starts
  ends_at timestamptz not null, -- when it ends (2 hours later, by the time the session starts)
  outside_hours boolean not null default false, -- true when 2 hours did not fit their available times, so it is straight before the session
  checked_at timestamptz, -- when the "safety training not finished" check ran for this block
  updated_at timestamptz not null default now(), -- when it was booked or last moved
  check (ends_at > starts_at) -- it ends after it starts
); -- end of the table
alter table public.training_blocks add column if not exists outside_hours boolean not null default false; -- (adds the column if an earlier copy of the table lacks it)
alter table public.training_blocks add column if not exists checked_at timestamptz; -- (the same)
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
-- Finds where the block goes: the latest 2 hours inside the tutor's
-- available times on the day of their first session, ending by the time it
-- starts (so straight before it whenever their available times allow). It
-- stays on the session's day, so the training is on a working day and
-- counts towards that day's paid hours. It never starts in the past. If no
-- 2 hours fit, it gives back nothing and the caller uses the 2 hours
-- straight before the session (and says so).
create or replace function private.training_block_start(p_session public.sessions) -- takes the first session
returns timestamptz language plpgsql stable security definer -- gives back when the block starts (or nothing); reads with the owner's rights
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the steps:
declare -- working values:
  v_tz text; -- the time zone the available times are in (the student's, as elsewhere in the app)
  v_local timestamp; -- the session's start on that clock
  v_day date; -- the session's day on that clock
  v_end time; -- the latest end found
begin -- start of the steps
  select coalesce(private.state_timezone(st.state), 'Australia/Adelaide') into v_tz -- the student's time zone (Adelaide if missing)
  from public.students st where st.id = p_session.student_id; -- for the session's student
  v_tz := coalesce(v_tz, 'Australia/Adelaide'); -- Adelaide if the student was not found
  v_local := p_session.starts_at at time zone v_tz; -- the session's start on that clock
  v_day := v_local::date; -- its day
  select max(least(w.w1, v_local::time)) into v_end -- the latest end, no later than the session start:
  from ( -- the tutor's available times that day:
    select av.starts_at as w0, av.ends_at as w1 -- their usual weekly times
    from public.tutor_availability av -- from their available times
    where av.tutor_id = p_session.tutor_id and av.weekday = extract(isodow from v_day)::smallint -- on that day of the week
      and not exists (select 1 from public.away_dates a where a.tutor_id = p_session.tutor_id and v_day between a.from_date and a.to_date -- unless they are away that day
                      and (not a.online_ok or a.online_hours = 'different')) -- (fully away, or working different online hours)
    union all -- plus
    select ot.starts_at, ot.ends_at -- their different online times during time off
    from public.away_dates a join public.away_online_times ot on ot.away_id = a.id -- from their time off
    where a.tutor_id = p_session.tutor_id and v_day between a.from_date and a.to_date and a.online_ok and a.online_hours = 'different' -- covering that day
      and ot.weekday = extract(isodow from v_day)::smallint -- on that day of the week
  ) w -- (the times)
  where least(w.w1, v_local::time) >= time '02:00' -- (the end is not just after midnight, so 2 hours fit in the day)
    and least(w.w1, v_local::time) - interval '2 hours' >= w.w0 -- 2 whole hours fit inside the window
    and (v_day + least(w.w1, v_local::time) - interval '2 hours') at time zone v_tz >= now(); -- and the block would not start in the past
  if v_end is null then return null; end if; -- nothing fits: the caller decides
  return (v_day + v_end - interval '2 hours') at time zone v_tz; -- the start of the latest 2 hours that fit
end; -- end of the steps
$$; -- end of the function
revoke all on function private.training_block_start(public.sessions) from public, anon, authenticated; -- only used inside the database

-- Books, moves or removes the block, and tells the tutor (and admins when
-- the block has to sit outside the tutor's available times).
create or replace function private.training_place_block(p_account uuid) -- takes the tutor
returns void language plpgsql security definer -- gives back nothing; runs with the owner's rights
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the steps:
declare -- working values:
  se public.sessions; -- their first upcoming session
  b public.training_blocks; -- their block now (if any)
  v_start timestamptz; -- when the block should start
  v_outside boolean; -- whether it sits outside their available times
  v_name text; -- the tutor's name (for admins)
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
  if b.account_id is not null and b.session_id is not distinct from se.id and b.starts_at <= now() then -- the block before this session has already started:
    return; -- it is not moved part way through
  end if; -- end of that check
  v_start := private.training_block_start(se); -- the latest 2 hours inside their available times that day
  v_outside := v_start is null; -- none fit:
  if v_outside then v_start := se.starts_at - interval '2 hours'; end if; -- uses the 2 hours straight before the session
  if b.account_id is not null and b.session_id is not distinct from se.id and b.starts_at = v_start then -- already in the right place:
    return; -- nothing to change
  end if; -- end of that check
  insert into public.training_blocks (account_id, session_id, starts_at, ends_at, outside_hours, checked_at, updated_at) -- books the block:
  values (p_account, se.id, v_start, v_start + interval '2 hours', v_outside, null, now()) -- 2 hours, ending by the session start
  on conflict (account_id) do update set session_id = excluded.session_id, starts_at = excluded.starts_at, ends_at = excluded.ends_at, -- or moves it
    outside_hours = excluded.outside_hours, checked_at = null, updated_at = now(); -- (and checks it again)
  perform private.add_notice(p_account, null, null, 'check_renewal', -- tells the tutor:
    case when b.account_id is null then 'Training block booked' else 'Training block moved' end, -- booked or moved,
    'Your 2-hour training block is ' || to_char(v_start at time zone 'Australia/Adelaide', 'FMDay FMDD FMMonth, FMHH12:MI am') -- when it starts,
      || ' to ' || to_char((v_start + interval '2 hours') at time zone 'Australia/Adelaide', 'FMHH12:MI am') || ' (Adelaide time), before your first session at ' -- when it ends,
      || to_char(se.starts_at at time zone 'Australia/Adelaide', 'FMHH12:MI am') || '.' -- and the session time
      || ' Please keep the whole 2 hours free: 30 minutes to prepare for your first student, and the rest for the compulsory training modules under Training. It is all paid.' -- what it is for
      || case when v_outside then ' This is outside your usual available times. If you cannot do it, please tell CLG straight away.' else '' end, now()); -- (and a note when outside their times)
  if v_outside then -- outside their available times:
    select full_name into v_name from public.accounts where id = p_account; -- their name
    perform private.notify_admins('Training block outside available times: ' || coalesce(v_name, 'a new tutor'), -- admins are told
      coalesce(v_name, 'A new tutor') || '''s first session is at ' || private.when_text(se.starts_at) -- who and when
      || ', but 2 hours before it do not fit their available times that day. Their training block is booked for the 2 hours straight before the session. Please check they can do it, or move the session.'); -- what to do
  end if; -- end of telling admins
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

-- ---------------------------------------------------------------------------
-- 2a. The block is busy time: no other session can be booked into it.
-- ---------------------------------------------------------------------------
-- Whether a time overlaps a tutor's training block that has not finished.
create or replace function private.training_block_clash(p_tutor uuid, p_from timestamptz, p_to timestamptz) -- takes the tutor and the time
returns boolean language sql stable security definer -- true or false; reads with the owner's rights
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the answer:
  select exists (select 1 from public.training_blocks tb -- a block
    where tb.account_id = p_tutor and tb.ends_at > now() -- of this tutor, not finished yet,
      and tb.starts_at < p_to and tb.ends_at > p_from) -- that overlaps the time
$$; -- end of the function
revoke all on function private.training_block_clash(uuid, timestamptz, timestamptz) from public, anon, authenticated; -- only used inside the database

-- Stops any session (from any screen or job) being booked or moved into a
-- tutor's training block. Cancelling is never stopped.
create or replace function private.training_block_guard() -- runs before a session is added or changed
returns trigger language plpgsql security definer -- a trigger function; runs with the owner's rights
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the steps:
begin -- start of the steps
  if new.status::text <> 'scheduled' or new.tutor_id is null then return new; end if; -- not going ahead (or no tutor): nothing to check
  if exists (select 1 from public.training_blocks tb -- a block
             where tb.account_id = new.tutor_id and tb.ends_at > now() -- of this tutor, not finished yet,
               and tb.session_id is distinct from new.id -- that is not before this very session,
               and tb.starts_at < new.ends_at and tb.ends_at > new.starts_at) then -- overlapping this session
    raise exception 'That time is the tutor''s 2-hour training block before their first session (%). Please choose another time.', private.when_text((select tb.starts_at from public.training_blocks tb where tb.account_id = new.tutor_id)) -- refuses, in plain words
      using errcode = '23514'; -- (the "rule broken" error code)
  end if; -- end of the check
  return new; -- no clash: goes ahead
end; -- end of the steps
$$; -- end of the function
revoke all on function private.training_block_guard() from public, anon, authenticated; -- only used by the trigger
drop trigger if exists training_block_guard on public.sessions; -- removes the old trigger (so this file can run twice)
create trigger training_block_guard before insert or update of starts_at, ends_at, tutor_id, status on public.sessions -- before a session is booked, moved or given to another tutor
  for each row execute function private.training_block_guard(); -- refuses a clash

-- Free times shown to families and CLG (booking, moving and make-ups) leave
-- the block out. Each function is edited in place, adding one check after
-- its "already a session" check, so every other rule in it stays.
do $$ -- a one-off block
declare -- working values:
  v_def text; -- a function's current code
  v_old text; -- the text the new check goes after
begin -- start
  -- Free times for booking and moving (tutor_free_times):
  v_def := replace(pg_get_functiondef('public.tutor_free_times(uuid, uuid, text, integer, date, date, uuid)'::regprocedure), chr(13), ''); -- reads its code
  v_old := E'and x.starts_at < p.at_utc + make_interval(mins => p_minutes) and x.ends_at > p.at_utc) -- overlapping\n'; -- the end of its session check
  if strpos(v_def, 'training_block_clash') = 0 then -- not changed yet:
    if strpos(v_def, v_old) = 0 then raise exception 'public.tutor_free_times has changed since this update was written. Ask for an updated file.'; end if; -- stops, so nothing half-changes
    execute replace(v_def, v_old, v_old || E'    and not private.training_block_clash(v_tutor, p.at_utc, p.at_utc + make_interval(mins => p_minutes)) -- not in a new tutor''s training block\n'); -- adds the check
  end if; -- end of tutor_free_times
  -- Moving one session (move_time_problem) and make-up times (makeup_time_problem):
  foreach v_old in array array['private.move_time_problem(public.sessions, timestamptz, interval)', 'private.makeup_time_problem(public.sessions, timestamptz, interval)'] loop -- each of the two
    v_def := replace(pg_get_functiondef(v_old::regprocedure), chr(13), ''); -- reads its code
    if strpos(v_def, 'training_block_clash') > 0 then continue; end if; -- already changed: skips it
    if strpos(v_def, E'  if private.away_blocks(') = 0 then raise exception '% has changed since this update was written. Ask for an updated file.', v_old; end if; -- stops, so nothing half-changes
    execute replace(v_def, E'  if private.away_blocks(', -- adds a check before the away check:
      E'  if private.training_block_clash(p_session.tutor_id, p_at, p_at + v_length) then -- the tutor''s training block is then:\n'
      || E'    return ''The tutor has their 2-hour training block before their first session at '' || private.when_text(p_at) || ''. Please choose another time.''; -- plain message\n'
      || E'  end if; -- (end of that check)\n'
      || E'  if private.away_blocks('); -- (then the away check, as before)
  end loop; -- end of the two
  -- Weekly times for new bookings and matching (find_session_times): a weekly
  -- time that would land in the block on its day is left out, as every week
  -- of a booking becomes a session. (Times are compared on Adelaide clocks,
  -- like the block; all students are in South Australia for now.)
  v_def := replace(pg_get_functiondef('public.find_session_times(uuid, text, integer, boolean, uuid[], date, smallint[], time, time)'::regprocedure), chr(13), ''); -- reads its code
  v_old := E'    -- the student is free then\n'; -- the line the new check goes before
  if strpos(v_def, 'training_blocks') = 0 then -- not changed yet:
    if strpos(v_def, v_old) = 0 then raise exception 'public.find_session_times has changed since this update was written. Ask for an updated file.'; end if; -- stops, so nothing half-changes
    execute replace(v_def, v_old, -- adds the check before the student check:
      E'    -- not in a new tutor''s 2-hour training block (on that weekday, from the first date on)\n'
      || E'    and not exists (select 1 from public.training_blocks tb where tb.account_id = o.tid and tb.ends_at > now() -- a block of this tutor, not finished yet,\n'
      || E'      and (tb.starts_at at time zone ''Australia/Adelaide'')::date >= v_first -- on or after the first date,\n'
      || E'      and extract(isodow from tb.starts_at at time zone ''Australia/Adelaide'') = o.weekday -- on this weekday,\n'
      || E'      and (tb.starts_at at time zone ''Australia/Adelaide'')::time < o.st + make_interval(mins => p_minutes) -- starting before this time ends\n'
      || E'      and (tb.ends_at at time zone ''Australia/Adelaide'')::time > o.st) -- and ending after it starts\n'
      || v_old); -- (then the student check, as before)
  end if; -- end of find_session_times
end; -- finish
$$; -- end of the block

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
  v_new text := E'  if m.holds_matching and exists (select 1 from public.training_blocks tb where tb.account_id = p_account -- a tutor given a training block before their first session (Carla, 30 Dec 2026),\n'
    || E'       and coalesce(m.required_since, (tb.starts_at at time zone ''Australia/Adelaide'')::date) <= (tb.starts_at at time zone ''Australia/Adelaide'')::date) then -- for a safety module that was already compulsory then:\n'
    || E'    return query select case when exists (select 1 from public.training_blocks tb where tb.account_id = p_account and tb.ends_at <= now()) then ''overdue'' else ''to_do'' end, -- due in the block: overdue once it has ended and the module is not done\n'
    || E'      (select (tb.starts_at at time zone ''Australia/Adelaide'')::date from public.training_blocks tb where tb.account_id = p_account), -- due on the day of the block\n'
    || E'      c.completed_on, c.expires_on, c.id; -- plus any older completion''s dates\n'
    || E'    return; -- finished\n'
    || E'  end if; -- end of the safety modules in the block\n'
    || E'  if private.training_new_casual_tutor(p_account) and not exists (select 1 from public.training_blocks tb where tb.account_id = p_account) then -- a new casual tutor with no student confirmed yet:\n'
    || E'    return query select ''to_do''::text, null::date, c.completed_on, c.expires_on, c.id; -- not due yet (so never held from matching before a student)\n'
    || E'    return; -- finished\n'
    || E'  end if; -- end of the new tutor case\n'
    || E'  v_joined := greatest(v_joined, (select (tb.starts_at at time zone ''Australia/Adelaide'')::date from public.training_blocks tb where tb.account_id = p_account)); -- other compulsory modules: the usual days allowed, counted from the block day\n'; -- the new cases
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
-- 3a. 30 minutes before the first session: are the safety modules done?
-- ---------------------------------------------------------------------------
-- Every 15 minutes, for each block whose last 30 minutes (the preparation
-- time) have begun, checks once whether the tutor has finished every
-- compulsory safety module. If not, admins are told straight away, so CLG
-- can decide whether the first session goes ahead (Carla's 16 Nov 2026 rule:
-- CLG may hold sessions by hand), and the tutor is reminded. The session is
-- not cancelled by the app.
create or replace function private.training_block_checks() -- no inputs: checks every block due a check
returns integer language plpgsql security definer -- gives back how many were not finished; runs with the owner's rights
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the steps:
declare -- working values:
  r record; -- one block at a time
  v_left text; -- the safety modules not finished
  n int := 0; -- how many tutors had modules left
begin -- start of the steps
  for r in -- each block due a check:
    select tb.account_id, tb.ends_at, a.full_name -- the tutor, when the session starts, and their name
    from public.training_blocks tb join public.accounts a on a.id = tb.account_id -- from the blocks, with the tutor's account
    where tb.checked_at is null -- not checked yet,
      and tb.ends_at - interval '30 minutes' <= now() -- the preparation time has begun,
      and tb.ends_at > now() - interval '1 day' -- (and it was not long ago, so old blocks are not reported)
  loop -- for each one:
    update public.training_blocks set checked_at = now() where account_id = r.account_id; -- marks it checked (so it runs once)
    select string_agg('"' || m.title || '"', ', ' order by m.position) into v_left -- lists the safety modules not finished:
    from public.training_modules m -- from the modules
    cross join lateral private.training_state(r.account_id, m.id) s -- with where the tutor is up to
    where m.status = 'published' and m.holds_matching and m.audience <> 'admin' -- published safety modules for tutors,
      and private.training_fits(r.account_id, m.audience) -- that are for this tutor,
      and s.state not in ('done', 'renew_soon'); -- and not finished
    if v_left is not null then -- some are not finished:
      perform private.notify_admins('Safety training not finished: ' || coalesce(r.full_name, 'a new tutor'), -- admins are told
        coalesce(r.full_name, 'A new tutor') || ' has not finished ' || v_left || ', and their first session starts at ' || private.when_text(r.ends_at) -- who, what and when
        || '. Please decide straight away whether the session goes ahead. New matches are held until the modules are done.'); -- what to do
      perform private.add_notice(r.account_id, null, null, 'check_renewal', 'Please finish your safety training', -- the tutor is reminded
        'Your first session starts soon and these compulsory modules are not finished yet: ' || v_left || '. Please finish them under Training. CLG has been told and may contact you about the session.', now()); -- what is left
      n := n + 1; -- counts them
    end if; -- end of the case
  end loop; -- end of the blocks
  return n; -- how many had modules left
end; -- end of the steps
$$; -- end of the function
revoke all on function private.training_block_checks() from public, anon, authenticated; -- for the database's own use

-- Runs the check every 15 minutes, where the database has the scheduler.
do $$ -- a block of steps:
begin -- start of the steps
  if exists (select 1 from pg_available_extensions where name = 'pg_cron') then -- the scheduler is available:
    execute 'create extension if not exists pg_cron with schema pg_catalog'; -- turns it on if needed
    execute $job$ select cron.schedule('clg-training-block-checks', '*/15 * * * *', 'select private.training_block_checks()') $job$; -- schedules the check (same name replaces the old schedule)
  end if; -- end of that case
end; -- end of the steps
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
  'so CLG does not ask for training on days with no other work.' || chr(10) || '- New casual tutors: your compulsory training is not due until your first student is confirmed. CLG then books a 2-hour training block in your available times before your first session, on the same day: 30 minutes to prepare for your student, and the rest for the compulsory safety modules. Keep the whole 2 hours free. You can start the training when your block starts.') -- the new line
where body like '%so CLG does not ask for training on days with no other work.%' -- pages with the work-day rule
  and body not like '%New casual tutors: your compulsory training is not due%'; -- that do not have the new line yet
