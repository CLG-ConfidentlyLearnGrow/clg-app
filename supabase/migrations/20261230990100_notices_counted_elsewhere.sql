-- Summary: stops one job being counted twice in the side menu (Carla,
-- 28-30 Dec 2026: a new tutoring enquiry showed on both "Tutoring
-- enquiries" and "Sessions"). Some staff notices tell admins about a job
-- that already has its own menu number, such as a new tutoring enquiry, a
-- library to confirm, award rates to load, a probation review or a meeting
-- request. Those notices still show in Sessions > Notices, and still send
-- their email and pop-up, but they no longer add to the Sessions number.
--   1. A new column on session notices: counted_elsewhere.
--   2. A list of the staff notice titles whose job has its own number.
--   3. A rule that marks those notices as they are saved.
--   4. The same mark on such notices already waiting.
--   5. The Sessions "notices" number leaves the marked notices out.
-- Only reads and marks notices; nothing is deleted.

-- ---------------------------------------------------------------------------
-- 1. The new column
-- ---------------------------------------------------------------------------
alter table public.session_notices -- on the session notices table,
  add column if not exists counted_elsewhere boolean not null default false; -- adds a yes/no: true when another menu item already counts this job (no by default)
comment on column public.session_notices.counted_elsewhere is -- explains the column for anyone reading the database:
  'True when this notice is about a job that already has its own menu number (for example Tutoring enquiries), so it is not counted again on Sessions.'; -- (the explanation)

-- ---------------------------------------------------------------------------
-- 2. Which staff notices are about a job with its own menu number
-- ---------------------------------------------------------------------------
-- Takes a notice's kind and title and answers yes when the job it is about
-- is already counted on another menu item for the same people. Each title
-- is written exactly as the app sends it; tests check the list.
create or replace function private.notice_counted_elsewhere(p_kind text, p_title text) -- takes: the notice's kind and title
returns boolean -- gives back yes or no
language sql immutable -- the answer only depends on the inputs, so the database can work it out quickly
set search_path = '' -- looks nothing up by name, for safety
as $$ -- the code:
  select p_kind = 'staff_alert' -- only staff alerts, never notices about a family's own session,
     and (p_title in ( -- with one of these exact titles:
            'New tutoring enquiry', -- counted on Tutoring enquiries
            'New family profile', -- counted on Tutoring enquiries (new family profiles, 30 Dec 2026)
            'Library to confirm', -- counted on Sessions > Libraries
            'Library opening hours needed', -- counted on Sessions > Libraries
            'New award pay rates are due', -- counted on Billing > Pay
            'Learning suggested for the team', -- counted on Learnings
            'Meeting request', -- counted on Meetings
            'Urgent meeting request') -- counted on Meetings
          or p_title like 'Probation review due: %') -- or a probation review (counted on Staff probation), which ends with the person's name
$$; -- end of the function
revoke all on function private.notice_counted_elsewhere(text, text) from public; -- only the database itself uses it

-- ---------------------------------------------------------------------------
-- 3. Mark those notices as they are saved
-- ---------------------------------------------------------------------------
-- Runs just before each new notice is saved, so every place in the app that
-- sends one is covered without changing it.
create or replace function private.mark_notice_counted_elsewhere() -- no inputs: it works on the notice being saved
returns trigger -- it is a rule that runs on saving
language plpgsql -- (written in the database's own language)
set search_path = '' -- looks nothing up by name, for safety
as $$ -- the code:
begin -- start
  new.counted_elsewhere := new.counted_elsewhere or private.notice_counted_elsewhere(new.kind, new.title); -- marks it when its job has its own number (keeps a mark already set)
  return new; -- saves the notice
end; -- finish
$$; -- end of the function
revoke all on function private.mark_notice_counted_elsewhere() from public; -- only the rule below uses it

drop trigger if exists mark_counted_elsewhere on public.session_notices; -- removes an older copy of the rule, if any, so this file can be run again
create trigger mark_counted_elsewhere -- the rule:
  before insert on public.session_notices -- just before each new notice is saved,
  for each row execute function private.mark_notice_counted_elsewhere(); -- marks it if its job has its own number

-- ---------------------------------------------------------------------------
-- 4. Mark the matching notices that are already waiting
-- ---------------------------------------------------------------------------
update public.session_notices -- in the session notices,
set counted_elsewhere = true -- marks
where read_at is null -- the unread ones (read ones are not counted anyway)
  and not counted_elsewhere -- not already marked
  and private.notice_counted_elsewhere(kind, title); -- whose job has its own number

-- ---------------------------------------------------------------------------
-- 5. The Sessions "notices" number leaves the marked notices out
-- ---------------------------------------------------------------------------
-- The to-do numbers come from public.to_do_counts(). Only its notices line
-- changes; everything else stays as it is on the live database.
do $$ -- a one-off block
declare -- working values:
  v_def text; -- the function's current code
  v_old text := 'where account_id = v_me and read_at is null and deliver_at <= now());'; -- the notices line as it is now
  v_new text := 'where account_id = v_me and read_at is null and deliver_at <= now() and not counted_elsewhere); -- not ones counted on another menu item (30 Dec 2026)'; -- the notices line from now on
begin -- start
  v_def := pg_catalog.pg_get_functiondef('public.to_do_counts()'::regprocedure); -- reads its current code
  if strpos(v_def, 'and not counted_elsewhere') > 0 then return; end if; -- already changed: nothing to do (so this file can be run again)
  if strpos(v_def, v_old) = 0 then -- the line is not where it was expected:
    raise exception 'The to-do numbers could not be updated: the notices line was not found. Nothing was changed.'; -- stops, and nothing in this file is saved
  end if; -- end of the check
  execute replace(v_def, v_old, v_new); -- saves the changed function
end; -- finish
$$; -- end of the block
