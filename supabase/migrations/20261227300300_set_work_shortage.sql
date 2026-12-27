-- Summary: "set work" for tutors, and a warning when a tutor has less than
-- 2 hours of set work ready (Carla, 27 Dec 2026).
--
-- Carla: when a family cancels with under 2 hours' notice, or the student
-- does not come, "the tutor is required to work the whole usual time they
-- normally work, going through training modules, prep and other tutoring
-- admin that is set for them (if any is set). Need the app to notify if
-- there is a tutor who has less than 2 hours of work available outside of
-- tutoring (training modules and other set tutoring admin work), to make
-- sure this can be set accordingly so not paying anyone to just sit around
-- and not work."
--
-- This file adds:
--   1. public.tutor_set_work: admin work CLG sets for one tutor (a title,
--      what to do, the minutes it takes, an optional due date). The tutor
--      marks it done with a short note; an admin can cancel it.
--   2. Functions to set, finish and cancel set work (the table itself is
--      written only through these).
--   3. private.set_work_ready_minutes: the minutes of set work a tutor has
--      ready: training modules still to do (compulsory or assigned to them)
--      plus open set work.
--   4. public.set_work_shortage: for full admins, every active tutor with
--      less than 2 hours (120 minutes) ready.
--
-- This is its own module ("set work"). It only reads the training tables
-- (never writes them). Safe to run more than once. Run after every earlier
-- file.

-- ===========================================================================
-- 1. The set work table
-- ===========================================================================
create table if not exists public.tutor_set_work ( -- the set work
  id uuid primary key default gen_random_uuid(), -- its id
  account_id uuid not null references public.accounts (id) on delete cascade, -- the tutor it is for (removed with their account)
  title text not null check (char_length(title) between 2 and 150), -- a short name, for example "Make 10 fraction flash cards"
  details text not null default '' check (char_length(details) <= 2000), -- what to do, in more detail
  minutes int not null check (minutes between 5 and 480), -- about how long it takes
  due_on date, -- when it is due (blank: whenever there is time)
  status text not null default 'set' check (status in ('set', 'done', 'cancelled')), -- set (still to do), done or cancelled
  done_note text check (done_note is null or char_length(done_note) <= 1000), -- what the tutor did, in their words
  done_at timestamptz, -- when the tutor marked it done
  set_by uuid references public.accounts (id) on delete set null, -- the admin who set it
  set_at timestamptz not null default now(), -- when it was set
  constraint tutor_set_work_done_has_time check ((status = 'done') = (done_at is not null)) -- done always has a time, and only done has one
); -- end of the table
create index if not exists tutor_set_work_open on public.tutor_set_work (account_id) where status = 'set'; -- quick lookup of each tutor's open set work

-- Access rules: the tutor (with two-step sign-in) sees their own, full admins see all; nobody writes directly.
alter table public.tutor_set_work enable row level security; -- turns on access rules
revoke all on public.tutor_set_work from anon; -- signed-out visitors get nothing
drop policy if exists "own set work, admins all" on public.tutor_set_work; -- removes the old rule (so this file can run twice)
create policy "own set work, admins all" on public.tutor_set_work -- who can see set work:
  for select to authenticated using ((account_id = auth.uid() and private.has_aal2()) or private.is_admin()); -- their own, or a full admin
revoke insert, update, delete, truncate on public.tutor_set_work from authenticated; -- only the functions below write it
grant select on public.tutor_set_work to authenticated; -- reading is allowed (the rule above limits which rows)

-- ===========================================================================
-- 2. Setting, finishing and cancelling set work
-- ===========================================================================
-- A full admin sets work for a tutor.
create or replace function public.set_work_add(p_account uuid, p_title text, p_details text, p_minutes int, p_due date default null) -- takes the tutor, name, details, minutes and due date
returns uuid language plpgsql security definer -- gives back the new id; runs with the owner's rights (checks below)
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the steps:
declare -- working values:
  v_id uuid; -- the new set work's id
begin -- start
  if not (private.is_admin() and private.has_aal2()) then -- not a full admin with two-step sign-in:
    raise exception 'Only CLG owner or operations admins can set work' using errcode = '42501'; -- refuses, in plain words
  end if; -- end of that check
  if not private.account_has_role(p_account, 'tutor') then -- the person is not a tutor:
    raise exception 'Set work is for tutors. Please choose a tutor' using errcode = '22023'; -- refuses, in plain words
  end if; -- end of that check
  if p_due is not null and p_due < (now() at time zone 'Australia/Adelaide')::date then -- a due date already past:
    raise exception 'The due date has already passed. Please choose today or later' using errcode = '22023'; -- refuses, in plain words
  end if; -- end of that check
  insert into public.tutor_set_work (account_id, title, details, minutes, due_on, set_by) -- adds it:
  values (p_account, btrim(p_title), coalesce(btrim(p_details), ''), p_minutes, p_due, auth.uid()) -- with what the admin gave, and who set it
  returning id into v_id; -- keeps its id
  return v_id; -- hands back the id
end; -- finish
$$; -- end of the function
revoke all on function public.set_work_add(uuid, text, text, int, date) from public, anon; -- not for visitors
grant execute on function public.set_work_add(uuid, text, text, int, date) to authenticated; -- signed-in people (checked inside)

-- The tutor marks their own set work done, saying what they did.
create or replace function public.set_work_done(p_id uuid, p_note text) -- takes the set work and the tutor's note
returns void language plpgsql security definer -- gives back nothing; runs with the owner's rights (checks below)
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the steps:
begin -- start
  if not private.has_aal2() then -- no two-step sign-in:
    raise exception 'Please sign in with your second step first' using errcode = '42501'; -- refuses, in plain words
  end if; -- end of that check
  if char_length(btrim(coalesce(p_note, ''))) < 3 then -- no real note:
    raise exception 'Please say briefly what you did' using errcode = '22023'; -- asks for one, in plain words
  end if; -- end of that check
  update public.tutor_set_work -- marks it done:
  set status = 'done', done_note = left(btrim(p_note), 1000), done_at = now() -- done, with the note and the time
  where id = p_id and account_id = auth.uid() and status = 'set'; -- only their own, still-open set work
  if not found then -- nothing changed:
    raise exception 'This set work was not found, or is already done or cancelled' using errcode = '22023'; -- says so, in plain words
  end if; -- end of that check
end; -- finish
$$; -- end of the function
revoke all on function public.set_work_done(uuid, text) from public, anon; -- not for visitors
grant execute on function public.set_work_done(uuid, text) to authenticated; -- signed-in people (checked inside)

-- A full admin cancels set work that is no longer needed.
create or replace function public.set_work_cancel(p_id uuid) -- takes the set work
returns void language plpgsql security definer -- gives back nothing; runs with the owner's rights (checks below)
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the steps:
begin -- start
  if not (private.is_admin() and private.has_aal2()) then -- not a full admin with two-step sign-in:
    raise exception 'Only CLG owner or operations admins can cancel set work' using errcode = '42501'; -- refuses, in plain words
  end if; -- end of that check
  update public.tutor_set_work set status = 'cancelled' where id = p_id and status = 'set'; -- cancels it, if still open
  if not found then -- nothing changed:
    raise exception 'This set work was not found, or is already done or cancelled' using errcode = '22023'; -- says so, in plain words
  end if; -- end of that check
end; -- finish
$$; -- end of the function
revoke all on function public.set_work_cancel(uuid) from public, anon; -- not for visitors
grant execute on function public.set_work_cancel(uuid) to authenticated; -- signed-in people (checked inside)

-- ===========================================================================
-- 3. How many minutes of set work a tutor has ready
-- ===========================================================================
-- Training modules count when they are published, made for the tutor, and
-- still "to do" or "overdue" for them (compulsory ones, and any module an
-- admin assigned to them). Optional modules nobody assigned do not count,
-- as they are not set work.
create or replace function private.set_work_ready_minutes(p_account uuid) -- takes the tutor
returns table (training_minutes int, set_work_minutes int) -- the training minutes and the set work minutes
language sql stable security definer -- reads with the owner's rights
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the sums:
  select -- adds up:
    coalesce((select sum(m.minutes) -- the set time of each module
              from public.training_modules m -- from the modules
              cross join lateral private.training_state(p_account, m.id) s -- with where the tutor is up to
              where m.status = 'published' -- published,
                and private.training_fits(p_account, m.audience) -- made for them,
                and s.state in ('to_do', 'overdue')), 0)::int, -- and still to do
    coalesce((select sum(w.minutes) from public.tutor_set_work w -- the minutes of each piece of set work
              where w.account_id = p_account and w.status = 'set'), 0)::int -- that is theirs and still open
$$; -- end of the function
revoke all on function private.set_work_ready_minutes(uuid) from public; -- for the database's own use

-- ===========================================================================
-- 4. Tutors short of set work (full admins)
-- ===========================================================================
-- Every active tutor with less than p_min minutes (2 hours by default) of
-- set work ready, shortest first.
create or replace function public.set_work_shortage(p_min int default 120) -- takes the minimum (2 hours unless asked otherwise)
returns table (account_id uuid, full_name text, training_minutes int, set_work_minutes int, total_minutes int) -- each tutor and their minutes
language plpgsql stable security definer -- runs with the owner's rights (checks below)
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the steps:
begin -- start
  if not private.is_admin() then -- not a full admin:
    raise exception 'Only CLG owner or operations admins can see set work' using errcode = '42501'; -- refuses, in plain words
  end if; -- end of that check
  return query -- gives back:
    select a.id, a.full_name, r.training_minutes, r.set_work_minutes, r.training_minutes + r.set_work_minutes -- the tutor, their minutes and the total
    from public.accounts a -- from the accounts
    join public.tutor_profiles tp on tp.account_id = a.id and tp.active -- that are active tutors
    cross join lateral private.set_work_ready_minutes(a.id) r -- with their minutes ready
    where private.account_has_role(a.id, 'tutor') -- who still have the tutor role
      and r.training_minutes + r.set_work_minutes < p_min -- and less than the minimum ready
    order by r.training_minutes + r.set_work_minutes, a.full_name; -- shortest first, then by name
end; -- finish
$$; -- end of the function
revoke all on function public.set_work_shortage(int) from public, anon; -- not for visitors
grant execute on function public.set_work_shortage(int) to authenticated; -- signed-in people (checked inside)
