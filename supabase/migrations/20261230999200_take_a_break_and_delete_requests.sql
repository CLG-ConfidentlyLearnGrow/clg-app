-- Taking a break, deleting a profile on request, and warnings before
-- automatic deletion. Carla, 30 Dec 2026.
--
-- Carla asked: "Can someone delete their profile? Maybe they have an option
-- to archive their profile? ... Or is it their profile is deleted after a
-- certain time of no activity?" She then decided (30 Dec 2026):
--   1. Any parent linked to the family (or an adult learner) can take a
--      break themselves. Deleting is always a request that comes to Carla.
--   2. Deleting one parent's login keeps the family and the children. The
--      other parent must agree (by accepting the family terms) before they
--      become the bill payer. Deleting a child's information needs one
--      parent's request; the other parent is told and can object, and then
--      Carla decides.
--   3. A child of any age can ask (Carla handles it personally). A student
--      aged 15 or over can ask for their own information to be deleted.
--   4. 14 days to change your mind, which the owner can skip ("Delete now")
--      when the legal time limit would otherwise be passed.
--   5. Sessions paid for in advance and not yet held are refunded. Credits
--      are not refunded.
--   6. Warning emails 30 days and 7 days before an automatic deletion, with
--      a "Keep my account" button.
--   7. No limit on how long a break lasts. The usual 2-year rule still runs
--      from the last lesson.
--   8. Child safety records are kept (they are never deleted by any of this).
--
-- What this file does, in three parts:
--   Part 1 (module: account_closure) "Take a break": a family pauses with
--          no sessions booked; its tutor matches end and its waiting list
--          places close; nothing new can be booked until "Come back".
--   Part 2 (module: account_closure) Deletion requests: asked for on Your
--          privacy, checked and approved by the owner, then carried out 14
--          days later by the nightly job (or straight away with "Delete now").
--   Part 3 (shared core: retention) Warning emails 30 and 7 days before the
--          nightly clean-up deletes a learner's records or an unused login,
--          and "Keep my account".
--
-- See docs/features/take-a-break-and-delete-requests.md. Safe to run more
-- than once. Run after 20261230998100.

-- ===========================================================================
-- Part 0: a notice kind for these changes
-- ===========================================================================

-- Adds "account_change" to the list of notice kinds, keeping every kind
-- already allowed (the same way the add-ons shop added its kind).
do $$ -- a one-off block
declare -- working values:
  v_def text; -- the current list of kinds, as the database writes it
begin -- start
  select pg_get_constraintdef(oid) into v_def from pg_constraint where conname = 'session_notices_kind_check'; -- reads the current list
  if v_def is null or strpos(v_def, '''account_change''') > 0 then return; end if; -- no list, or already added: nothing to do
  if strpos(v_def, 'ARRAY[') = 0 then -- the list is written in an unexpected way:
    raise exception 'The notice kinds list has changed since this update was written. Ask for an updated file.'; -- stops, so nothing half-changes
  end if; -- end of the check
  alter table public.session_notices drop constraint session_notices_kind_check; -- removes the old list
  execute 'alter table public.session_notices add constraint session_notices_kind_check ' -- adds the list back,
    || replace(v_def, 'ARRAY[', 'ARRAY[''account_change''::text, '); -- with the new kind at the front
end; -- finish
$$; -- end of the block

-- ===========================================================================
-- Part 1: Take a break (module: account_closure)
-- ===========================================================================

-- One row per break a family takes. A break with no end date is the
-- family's current break.
create table if not exists public.family_breaks ( -- one row per break
  id uuid primary key default gen_random_uuid(), -- its id
  family_id uuid not null references public.families (id) on delete cascade, -- the family taking the break (the row goes if the family is deleted)
  started_at timestamptz not null default now(), -- when the break started
  started_by uuid references public.accounts (id) on delete set null, -- who started it (kept empty if that login is deleted)
  reason text check (char_length(reason) <= 500), -- why, if they said (optional)
  ended_at timestamptz, -- when they came back (empty while the break goes on)
  ended_by uuid references public.accounts (id) on delete set null, -- who ended it
  check (ended_at is null or ended_at >= started_at) -- a break cannot end before it starts
); -- end of family_breaks
create unique index if not exists family_breaks_one_open on public.family_breaks (family_id) where ended_at is null; -- at most one current break per family (and a quick lookup of it)
create index if not exists family_breaks_family on public.family_breaks (family_id, started_at desc); -- quick: a family's breaks, newest first
create index if not exists family_breaks_started_by on public.family_breaks (started_by) where started_by is not null; -- quick clean-up when a login is deleted
create index if not exists family_breaks_ended_by on public.family_breaks (ended_by) where ended_by is not null; -- quick clean-up when a login is deleted
alter table public.family_breaks enable row level security; -- turns on access rules
revoke all on public.family_breaks from anon; -- people who are not signed in get nothing
revoke insert, update, delete, truncate on public.family_breaks from authenticated; -- changes only go through the functions below
grant select on public.family_breaks to authenticated; -- signed-in people may read, but only the rows the rule below allows
drop trigger if exists audit on public.family_breaks; -- removes the old trigger (so this file can run twice)
create trigger audit after insert or update or delete on public.family_breaks -- logs each change
  for each row execute function private.audit_change(); -- in the shared activity log

-- True when the signed-in person may take a break for a family: a parent or
-- carer linked to one of its children with "can manage", or an adult
-- learner (18 or over) who is in the family themselves.
create or replace function private.can_manage_family(p_family uuid) -- the family
returns boolean language sql stable security definer -- gives back true or false; runs with the owner's rights so it can read the links
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the check
  select (select auth.uid()) is not null and ( -- someone is signed in, and they are:
    exists ( -- a parent or carer who manages one of the family's children,
      select 1 from public.students s -- a child
      join public.parent_student_links l on l.student_id = s.id -- with a parent link
      where s.family_id = p_family and l.parent_id = (select auth.uid()) and l.can_manage -- in this family, to this person, who can manage them
    ) -- end of the parent case
    or exists ( -- or an adult learner in the family
      select 1 from public.students s -- their own student record
      where s.family_id = p_family and s.account_id = (select auth.uid()) -- in this family, for this person
        and s.date_of_birth <= current_date - interval '18 years' -- who is 18 or over
    ) -- end of the learner case
  ) -- end of the list
$$; -- end of the function
revoke all on function private.can_manage_family(uuid) from public, anon; -- not for people who are not signed in
grant execute on function private.can_manage_family(uuid) to authenticated; -- used by the reading rule below (it only answers about the signed-in person)

-- True when a family is on a break now.
create or replace function private.family_on_break(p_family uuid) -- the family
returns boolean language sql stable security definer -- gives back true or false; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the check
  select p_family is not null and exists (select 1 from public.family_breaks b where b.family_id = p_family and b.ended_at is null) -- a current break for this family
$$; -- end of the function
revoke all on function private.family_on_break(uuid) from public; -- for the database's own use only

-- Reading rule: the family's own parents and adult learners, and full
-- admins. Checks are wrapped in (select ...) where they do not depend on the
-- row, so they run once per query (app speed rule).
drop policy if exists "family and admins read breaks" on public.family_breaks; -- removes the old rule (so this file can run twice)
create policy "family and admins read breaks" on public.family_breaks -- reading breaks
  for select to authenticated using ((select private.is_admin()) or private.can_manage_family(family_id)); -- full admins, or the family

-- Stops new bookings, waiting list places and tutor matches while a family
-- is on a break, so "Come back" is the way back in. Refusing a change does
-- not write the other module's table.
create or replace function private.refuse_while_on_break() -- runs before a row is added
returns trigger language plpgsql security definer -- gives back the row; runs with the owner's rights so it can read the family
set search_path = '' -- no hidden schema lookups (safety)
as $$
declare
  v_family uuid; -- the family the row belongs to
begin
  if tg_table_name = 'bookings' then -- a booking (only bookings have a family column):
    v_family := new.family_id; -- uses the family it names (if any)
  end if; -- end of the booking case
  if v_family is null then -- no family named:
    select s.family_id into v_family from public.students s where s.id = new.student_id; -- the learner's family
  end if; -- end of the choice
  if private.family_on_break(v_family) then -- the family is on a break:
    raise exception 'This family is taking a break. Press "Come back" on the Your privacy page first, then try again.' using errcode = '23514'; -- refuses, saying what to do
  end if; -- end of the check
  return new; -- otherwise the row is added as it is
end;
$$;
revoke all on function private.refuse_while_on_break() from public; -- for the database's own use only
drop trigger if exists refuse_while_on_break on public.bookings; -- removes the old trigger (so this file can run twice)
create trigger refuse_while_on_break before insert on public.bookings -- before a new booking is added,
  for each row execute function private.refuse_while_on_break(); -- checks for a break
drop trigger if exists refuse_while_on_break on public.waitlist; -- removes the old trigger (so this file can run twice)
create trigger refuse_while_on_break before insert on public.waitlist -- before a new waiting list place is added,
  for each row execute function private.refuse_while_on_break(); -- checks for a break
drop trigger if exists refuse_while_on_break on public.tutor_assignments; -- removes the old trigger (so this file can run twice)
create trigger refuse_while_on_break before insert on public.tutor_assignments -- before a new tutor match is added,
  for each row execute function private.refuse_while_on_break(); -- checks for a break

-- Starts a break for a family. Refused while sessions or regular bookings
-- are still coming up (cancel them first, under the usual cancellation
-- rules), or while a learner has a Student Success Program place (that
-- program has its own rules, so CLG talks with the family first). Ends the
-- family's tutor matches and closes its waiting list places, and tells the
-- owner and Operations admins (no names in the notice).
create or replace function public.family_break_start(p_family uuid, p_reason text default null) -- the family, and why (optional)
returns void language plpgsql security definer -- gives nothing back; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
declare
  v_reason text := nullif(btrim(coalesce(p_reason, '')), ''); -- the reason, tidied (empty becomes nothing)
begin
  if not (private.can_manage_family(p_family) or private.is_admin()) then -- not a parent of the family, an adult learner in it, or a full admin
    raise exception 'Only a parent or carer in the family, or an adult learner, can take a break for this family.' using errcode = '42501'; -- refuses
  end if; -- end of the access check
  if v_reason is not null and char_length(v_reason) > 500 then -- reason too long
    raise exception 'Please keep the reason under 500 characters.' using errcode = '22023'; -- says so
  end if; -- end of the length check
  perform 1 from public.families f where f.id = p_family for update; -- holds the family, so two presses cannot start two breaks
  if not found then -- no such family
    raise exception 'That family was not found.' using errcode = '02000'; -- says so
  end if; -- end of the family check
  if private.family_on_break(p_family) then -- already on a break
    raise exception 'This family is already taking a break.' using errcode = '23514'; -- says so
  end if; -- end of the break check
  if exists ( -- a session still coming up:
    select 1 from public.sessions x -- a session
    where x.status = 'scheduled' and x.starts_at > now() -- booked and still to come,
      and (x.family_id = p_family or x.student_id in (select s.id from public.students s where s.family_id = p_family)) -- for this family
  ) then -- (end of the check)
    raise exception 'Some sessions are still booked. Please cancel them first (the usual cancellation rules apply), then take a break.' using errcode = '23514'; -- explains what to do
  end if; -- end of the sessions check
  if exists ( -- a regular booking still going:
    select 1 from public.bookings b -- a booking
    where b.status in ('requested', 'confirmed') and b.last_date >= current_date -- asked for or confirmed, and not finished,
      and (b.family_id = p_family or b.student_id in (select s.id from public.students s where s.family_id = p_family)) -- for this family
  ) then -- (end of the check)
    raise exception 'A regular booking is still going. Please end it first (or ask CLG to), then take a break.' using errcode = '23514'; -- explains what to do
  end if; -- end of the bookings check
  if exists ( -- a Student Success Program place:
    select 1 from public.ssp_enrolments e -- a program place
    where e.status in ('approved', 'secured', 'enrolled') -- that is offered, held or in use,
      and e.student_id in (select s.id from public.students s where s.family_id = p_family) -- for a learner in this family
  ) then -- (end of the check)
    raise exception 'A learner has a Student Success Program place, which has its own rules. Please message CLG in the help chat before taking a break.' using errcode = '23514'; -- explains what to do
  end if; -- end of the program check

  insert into public.family_breaks (family_id, started_by, reason) -- starts the break:
  values (p_family, (select auth.uid()), v_reason); -- for this family, by this person, with the reason

  update public.tutor_assignments a -- ends the family's current tutor matches:
  set ends_on = greatest(a.starts_on, current_date) -- today (or the start day, for a match that has not started)
  where a.student_id in (select s.id from public.students s where s.family_id = p_family) -- the family's learners,
    and (a.ends_on is null or a.ends_on > greatest(a.starts_on, current_date)); -- whose match is still going

  update public.waitlist w -- closes the family's waiting list places:
  set closed_at = now(), closed_reason = 'withdrawn' -- now, as withdrawn by the family
  where w.closed_at is null -- places still open,
    and w.student_id in (select s.id from public.students s where s.family_id = p_family); -- for the family's learners

  perform private.log_event('family_break_start', 'families', p_family::text); -- notes it in the activity log
  perform private.notify_admins( -- tells the owner and Operations admins (no names):
    'A family is taking a break', -- the heading,
    'A family has started a break. Their tutor matches have ended and their waiting list places are closed. Nothing else is needed unless they ask for help.' -- and the message
  ); -- end of the notice
end;
$$;
revoke all on function public.family_break_start(uuid, text) from public, anon; -- not for people who are not signed in
grant execute on function public.family_break_start(uuid, text) to authenticated; -- signed-in people (the function checks who)

-- Ends a family's break ("Come back"). Tells the owner and Operations
-- admins, so they can help the family find a tutor again.
create or replace function public.family_break_end(p_family uuid) -- the family
returns void language plpgsql security definer -- gives nothing back; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
begin
  if not (private.can_manage_family(p_family) or private.is_admin()) then -- not the family, and not a full admin
    raise exception 'Only a parent or carer in the family, or an adult learner, can end this break.' using errcode = '42501'; -- refuses
  end if; -- end of the access check
  update public.family_breaks b set ended_at = now(), ended_by = (select auth.uid()) -- ends the break now, by this person
  where b.family_id = p_family and b.ended_at is null; -- the family's current break
  if not found then -- there was no current break
    raise exception 'This family is not taking a break.' using errcode = '23514'; -- says so
  end if; -- end of the check
  perform private.log_event('family_break_end', 'families', p_family::text); -- notes it in the activity log
  perform private.notify_admins( -- tells the owner and Operations admins (no names):
    'A family is back from a break', -- the heading,
    'A family has ended their break. Open Matching to help them find a tutor and times again.' -- and what to do
  ); -- end of the notice
end;
$$;
revoke all on function public.family_break_end(uuid) from public, anon; -- not for people who are not signed in
grant execute on function public.family_break_end(uuid) to authenticated; -- signed-in people (the function checks who)

-- The families the signed-in person can take a break for, with whether
-- each one is on a break now, since when, and how many sessions are still
-- booked (shown on the Your privacy page).
create or replace function public.my_break_families() -- no inputs: always the signed-in person
returns table (family_id uuid, family_name text, on_break boolean, break_since timestamptz, sessions_booked integer) -- one row per family
language sql stable security definer -- reads only; runs with the owner's rights (filtered to the person's own families)
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the query
  with mine as ( -- the person's families:
    select distinct s.family_id from public.students s -- each learner's family
    join public.parent_student_links l on l.student_id = s.id -- through a parent link
    where l.parent_id = (select auth.uid()) and l.can_manage and s.family_id is not null -- to this person, who can manage the child
    union -- and
    select s.family_id from public.students s -- their own family, as an adult learner
    where s.account_id = (select auth.uid()) and s.family_id is not null -- their own record, in a family,
      and s.date_of_birth <= current_date - interval '18 years' -- aged 18 or over
  ) -- end of the list
  select f.id, f.name, -- the family and its name,
    b.id is not null, b.started_at, -- whether it is on a break, and since when,
    (select count(*)::int from public.sessions x -- and how many sessions are still booked:
     where x.status = 'scheduled' and x.starts_at > now() -- booked and still to come,
       and (x.family_id = f.id or x.student_id in (select s2.id from public.students s2 where s2.family_id = f.id))) -- for this family
  from mine m -- each family
  join public.families f on f.id = m.family_id -- with its details
  left join public.family_breaks b on b.family_id = f.id and b.ended_at is null -- and its current break, if any
  order by f.name -- in name order
$$; -- end of the function
revoke all on function public.my_break_families() from public, anon; -- not for people who are not signed in
grant execute on function public.my_break_families() to authenticated; -- signed-in people (it only shows their own families)

-- ===========================================================================
-- Part 2: deletion requests (module: account_closure)
-- ===========================================================================

-- One row per request to delete a login and/or learners' records. It is
-- tied to a privacy request, so the usual 28-day reply clock and the admin
-- privacy list still apply. Names are cleared once the deletion is done
-- (kept only until any refund is marked done), so the row stays as proof
-- the request was handled without holding the person's details.
create table if not exists public.deletion_requests ( -- one row per request
  id uuid primary key default gen_random_uuid(), -- its id
  privacy_request_id uuid references public.privacy_requests (id) on delete set null, -- the privacy request it belongs to
  asked_by uuid references public.accounts (id) on delete set null, -- who asked (empty once their login is deleted)
  own_account uuid references public.accounts (id) on delete set null, -- the asker's own login, when they asked for it to be deleted
  student_ids uuid[] not null default '{}', -- the learners whose records are to be deleted (ids only)
  names text check (char_length(names) <= 1000), -- who is being deleted, in words, for the asker and the owner (cleared when done)
  reason text check (char_length(reason) <= 1000), -- why, if the asker said (cleared when done)
  status text not null default 'waiting' check (status in ('waiting', 'cooling_off', 'objected', 'done', 'cancelled', 'refused')), -- waiting for the owner, in the 14 days, objected to, done, cancelled, or refused
  legal_due_on date not null, -- the date CLG must have finished by (the privacy request's due date)
  approved_at timestamptz, -- when the owner approved it
  approved_by uuid references public.accounts (id) on delete set null, -- the owner who approved it
  delete_on timestamptz, -- when it will be carried out (14 days after approval, unless done sooner)
  objected_at timestamptz, -- when another parent objected
  objected_by uuid references public.accounts (id) on delete set null, -- the parent who objected
  objection text check (char_length(objection) <= 1000), -- what they said (cleared when done)
  refund_cents integer not null default 0 check (refund_cents >= 0), -- sessions paid in advance and not yet held, to refund (worked out when approved)
  deposit_cents integer not null default 0 check (deposit_cents >= 0), -- booking deposits still held, for the owner to check
  unpaid_cents integer not null default 0 check (unpaid_cents >= 0), -- invoices still owing (they stay owing; worked out when approved)
  refund_done_at timestamptz, -- when the owner marked the refund done
  refund_done_by uuid references public.accounts (id) on delete set null, -- the owner who marked it
  answer text check (char_length(answer) <= 2000), -- the owner's words to the asker (for example why it was refused)
  confirm_email text, -- the asker's email, kept only until the "it is done" email is sent (when their login was deleted)
  confirm_emailed_at timestamptz, -- when that email was handed to the email sender
  confirm_email_id uuid, -- the id given to that email
  done_at timestamptz, -- when it was carried out (or closed)
  created_at timestamptz not null default now() -- when it was asked for
); -- end of deletion_requests
create index if not exists deletion_requests_open on public.deletion_requests (delete_on) where status in ('waiting', 'cooling_off', 'objected'); -- quick: open requests, and the ones due tonight
create index if not exists deletion_requests_students on public.deletion_requests using gin (student_ids) where status in ('waiting', 'cooling_off', 'objected'); -- quick: open requests about a learner (for the other parent's view)
create index if not exists deletion_requests_asked_by on public.deletion_requests (asked_by) where asked_by is not null; -- quick: a person's own requests (and clean-up when a login is deleted)
create index if not exists deletion_requests_own_account on public.deletion_requests (own_account) where own_account is not null; -- quick clean-up when a login is deleted
create index if not exists deletion_requests_privacy on public.deletion_requests (privacy_request_id) where privacy_request_id is not null; -- quick: the deletion tied to a privacy request
create index if not exists deletion_requests_approved_by on public.deletion_requests (approved_by) where approved_by is not null; -- quick clean-up when a login is deleted
create index if not exists deletion_requests_objected_by on public.deletion_requests (objected_by) where objected_by is not null; -- quick clean-up when a login is deleted
create index if not exists deletion_requests_refund_by on public.deletion_requests (refund_done_by) where refund_done_by is not null; -- quick clean-up when a login is deleted
create index if not exists deletion_requests_confirm on public.deletion_requests (done_at) where confirm_email is not null; -- quick: "it is done" emails still to send
alter table public.deletion_requests enable row level security; -- turns on access rules
revoke all on public.deletion_requests from anon; -- people who are not signed in get nothing
revoke insert, update, delete, truncate on public.deletion_requests from authenticated; -- changes only go through the functions below
revoke select on public.deletion_requests from authenticated; -- reading the whole row is not allowed (it holds the email kept for the "it is done" email)
grant select (id, privacy_request_id, asked_by, own_account, student_ids, names, reason, status, legal_due_on, approved_at, delete_on, -- signed-in people may read these columns,
  objected_at, objected_by, objection, refund_cents, deposit_cents, unpaid_cents, refund_done_at, answer, done_at, created_at) -- (never the email),
  on public.deletion_requests to authenticated; -- but only the rows the rule below allows
drop trigger if exists audit on public.deletion_requests; -- removes the old trigger (so this file can run twice)
create trigger audit after insert or update or delete on public.deletion_requests -- logs each change
  for each row execute function private.audit_change(); -- in the shared activity log

-- Reading rule: the person who asked; another parent linked to one of the
-- learners (so they can see it and object); and full admins.
drop policy if exists "asker, other parents and admins read deletion requests" on public.deletion_requests; -- removes the old rule (so this file can run twice)
create policy "asker, other parents and admins read deletion requests" on public.deletion_requests -- reading requests
  for select to authenticated using ( -- a row can be read when:
    asked_by = (select auth.uid()) -- the reader asked for it,
    or (select private.is_admin()) -- or is a full admin,
    or exists (select 1 from public.parent_student_links l -- or is linked as a parent
               where l.parent_id = (select auth.uid()) and l.student_id = any (student_ids)) -- to one of the learners in it
  ); -- end of the rule

-- Words for a set of learners and a login, such as "my login, Rory Smith".
create or replace function private.deletion_names(p_own uuid, p_students uuid[]) -- the login (or nothing) and the learners
returns text language sql stable security definer -- gives back the words; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the words
  select concat_ws(', ', -- joined with commas:
    case when p_own is not null then (select a.full_name || ' (login)' from public.accounts a where a.id = p_own) end, -- the login's owner, marked as a login,
    (select string_agg(s.full_name, ', ' order by s.full_name) from public.students s where s.id = any (p_students)) -- and each learner, in name order
  ) -- end of the words
$$; -- end of the function
revoke all on function private.deletion_names(uuid, uuid[]) from public; -- for the database's own use only

-- Asks CLG to delete information: the person's own login (p_own), and/or
-- learners' records (p_students: their children, or their own learner
-- record). The owner checks it first. The other parents of each learner
-- are told and can object. Gives back the request's id.
create or replace function public.deletion_request_make(p_own boolean, p_students uuid[], p_reason text default null) -- own login (true or false), the learners, and why (optional)
returns uuid language plpgsql security definer -- gives back the id; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
declare
  v_me uuid := (select auth.uid()); -- the person asking
  v_students uuid[]; -- the learners, each once
  v_reason text := nullif(btrim(coalesce(p_reason, '')), ''); -- the reason, tidied
  v_student uuid; -- one learner
  v_left text; -- a child who would be left with no parent in the app
  v_privacy uuid; -- the privacy request made for it
  v_names text; -- who is being deleted, in words
  v_id uuid; -- the new request's id
  r record; -- another parent to tell
begin
  if v_me is null then -- not signed in
    raise exception 'Please sign in first.' using errcode = '42501'; -- refuses
  end if; -- end of the sign-in check
  select coalesce(array_agg(distinct x), '{}') into v_students from unnest(coalesce(p_students, '{}')) x where x is not null; -- each learner once
  if not coalesce(p_own, false) and cardinality(v_students) = 0 then -- nothing chosen
    raise exception 'Please tick what you would like deleted.' using errcode = '22023'; -- asks for a choice
  end if; -- end of the choice check
  if v_reason is not null and char_length(v_reason) > 1000 then -- reason too long
    raise exception 'Please keep the reason under 1,000 characters.' using errcode = '22023'; -- says so
  end if; -- end of the length check
  foreach v_student in array v_students loop -- for each learner:
    if not (private.can_manage_student(v_student) or private.is_student_self(v_student)) then -- not their child, and not themselves
      raise exception 'You can only ask about yourself or a child you look after.' using errcode = '42501'; -- refuses
    end if; -- end of the check
  end loop; -- next learner
  if coalesce(p_own, false) then -- their own login:
    if private.is_staff_account(v_me) then -- CLG staff:
      raise exception 'CLG must keep staff records under employment law. Please use "Ask CLG about your information" instead, and CLG will tell you what can be deleted.' using errcode = '23514'; -- explains the other way
    end if; -- end of the staff check
    select s.full_name into v_left -- a child who would be left with nobody:
    from public.parent_student_links l -- the person's children
    join public.students s on s.id = l.student_id -- with their records
    where l.parent_id = v_me -- linked to this person,
      and s.account_id is null -- with no login of their own,
      and not (s.id = any (v_students)) -- not ticked to be deleted too,
      and not exists (select 1 from public.parent_student_links o where o.student_id = s.id and o.parent_id <> v_me) -- and with no other parent in the app
    limit 1; -- (one is enough to explain)
    if v_left is not null then -- there is such a child:
      raise exception '% has no other parent or carer in the app. Please tick % too, or ask CLG to link another parent first.', v_left, private.first_name(v_left) using errcode = '23514'; -- explains what to do
    end if; -- end of the check
  end if; -- end of the own login part
  if exists (select 1 from public.deletion_requests d where d.asked_by = v_me and d.status in ('waiting', 'cooling_off', 'objected')) then -- one already open
    raise exception 'You already have a deletion request open. You can follow it, or cancel it, below.' using errcode = '23514'; -- says so
  end if; -- end of the open check

  v_names := private.deletion_names(case when coalesce(p_own, false) then v_me end, v_students); -- who is being deleted, in words
  insert into public.privacy_requests (account_id, student_id, kind, details) -- the privacy request, so the reply clock and list work as usual:
  values (v_me, v_students[1], 'deletion', -- from this person, about the first learner (if any), a deletion,
    left('Delete: ' || v_names || coalesce(E'\nReason: ' || v_reason, ''), 2000)) -- with what to delete and why
  returning id into v_privacy; -- keeps its id
  insert into public.deletion_requests (privacy_request_id, asked_by, own_account, student_ids, names, reason, legal_due_on) -- the deletion request:
  select v_privacy, v_me, case when coalesce(p_own, false) then v_me end, v_students, v_names, v_reason, p.due_on -- tied to the privacy request, with its due date
  from public.privacy_requests p where p.id = v_privacy -- (read from the privacy request)
  returning id into v_id; -- keeps its id

  perform private.notify_admins( -- tells the owner and Operations admins (no names):
    'Deletion request to check', -- the heading,
    'Someone has asked CLG to delete information. Open Admin, then Privacy requests, to check and approve it.' -- and what to do
  ); -- end of the notice
  for r in -- each other parent of the learners:
    select distinct l.parent_id, s.full_name -- the parent and the learner
    from public.parent_student_links l -- the parent links
    join public.students s on s.id = l.student_id -- with the learner
    where l.student_id = any (v_students) and l.parent_id <> v_me -- for these learners, not the person asking
  loop -- (each one)
    perform private.add_notice(r.parent_id, null, null, 'account_change', -- tells them in the app:
      'A request to delete ' || private.first_name(r.full_name) || '''s information', -- the heading,
      'Another parent or carer has asked CLG to delete ' || private.first_name(r.full_name) || '''s information. CLG checks every request first. If you do not agree, open Your privacy and press "I do not agree".', -- and what they can do
      now()); -- now
  end loop; -- next parent
  return v_id; -- gives back the id
end;
$$;
revoke all on function public.deletion_request_make(boolean, uuid[], text) from public, anon; -- not for people who are not signed in
grant execute on function public.deletion_request_make(boolean, uuid[], text) to authenticated; -- signed-in people (the function checks who)

-- The person who asked cancels their request before it is carried out.
create or replace function public.deletion_request_cancel(p_id uuid) -- the request
returns void language plpgsql security definer -- gives nothing back; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
declare
  v_privacy uuid; -- its privacy request
begin
  update public.deletion_requests d set status = 'cancelled', done_at = now(), names = null, reason = null, objection = null -- closes it, clearing the details
  where d.id = p_id and d.asked_by = (select auth.uid()) and d.status in ('waiting', 'cooling_off', 'objected') -- this request, asked for by this person, still open
  returning d.privacy_request_id into v_privacy; -- keeps the privacy request's id
  if not found then -- nothing changed
    raise exception 'That request was not found, or it can no longer be cancelled.' using errcode = '23514'; -- says so
  end if; -- end of the check
  update public.privacy_requests p set status = 'done', outcome = 'You cancelled this request. Nothing was deleted.', -- closes the privacy request too, saying nothing was deleted,
    acknowledged_at = coalesce(p.acknowledged_at, now()), closed_at = now() -- (acknowledged and closed now)
  where p.id = v_privacy and p.closed_at is null; -- if it is still open
  perform private.notify_admins('Deletion request cancelled', 'Someone cancelled their deletion request. Nothing was deleted.'); -- tells the owner and Operations admins
end;
$$;
revoke all on function public.deletion_request_cancel(uuid) from public, anon; -- not for people who are not signed in
grant execute on function public.deletion_request_cancel(uuid) to authenticated; -- signed-in people (the function checks who)

-- Another parent of one of the learners says they do not agree. The
-- request stops until the owner decides.
create or replace function public.deletion_request_object(p_id uuid, p_why text) -- the request, and why
returns void language plpgsql security definer -- gives nothing back; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
declare
  v_why text := nullif(btrim(coalesce(p_why, '')), ''); -- what they said, tidied
begin
  if v_why is null or char_length(v_why) > 1000 then -- nothing said, or too long
    raise exception 'Please say briefly why you do not agree (up to 1,000 characters).' using errcode = '22023'; -- asks for a reason
  end if; -- end of the check
  update public.deletion_requests d -- marks it objected to:
  set status = 'objected', objected_at = now(), objected_by = (select auth.uid()), objection = v_why -- now, by this person, with their words
  where d.id = p_id and d.status in ('waiting', 'cooling_off') -- this request, still open,
    and d.asked_by is distinct from (select auth.uid()) -- not by the person who asked,
    and exists (select 1 from public.parent_student_links l where l.parent_id = (select auth.uid()) and l.student_id = any (d.student_ids)); -- by a parent of one of the learners
  if not found then -- nothing changed
    raise exception 'That request was not found, or it can no longer be objected to.' using errcode = '23514'; -- says so
  end if; -- end of the check
  perform private.notify_admins('Deletion request objected to', 'A parent does not agree with a request to delete a child''s information. Open Admin, then Privacy requests, to decide.'); -- tells the owner and Operations admins
end;
$$;
revoke all on function public.deletion_request_object(uuid, text) from public, anon; -- not for people who are not signed in
grant execute on function public.deletion_request_object(uuid, text) to authenticated; -- signed-in people (the function checks who)

-- Sessions paid for in advance and not yet held, for these learners (in
-- cents, GST included). Credits are not counted: they are not refunded.
create or replace function private.deletion_prepaid_cents(p_students uuid[]) -- the learners
returns integer language sql stable security definer -- gives back the amount; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the sum
  select coalesce(sum(l.amount_cents), 0)::int -- adds up the session lines (they include GST)
  from public.billing_invoice_lines l -- each invoice line
  join public.billing_invoices i on i.id = l.invoice_id -- on its invoice
  join public.sessions x on x.id = l.session_id -- for a session
  where l.active and i.status = 'paid' -- still on a paid invoice,
    and x.student_id = any (p_students) and x.status = 'scheduled' and x.starts_at > now() -- for these learners, booked and still to come
$$; -- end of the function
revoke all on function private.deletion_prepaid_cents(uuid[]) from public; -- for the database's own use only

-- The families a request touches: the learners' families, and families the
-- login pays for.
create or replace function private.deletion_families(p_own uuid, p_students uuid[]) -- the login and the learners
returns setof uuid language sql stable security definer -- gives back family ids; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the list
  select s.family_id from public.students s where s.id = any (p_students) and s.family_id is not null -- the learners' families,
  union -- and
  select b.family_id from public.billing_accounts b where p_own is not null and b.bill_payer_id = p_own -- the families the login pays for
$$; -- end of the function
revoke all on function private.deletion_families(uuid, uuid[]) from public; -- for the database's own use only

-- The owner approves a request: the 14 days to change your mind start.
-- Works out any refund of prepaid sessions, held booking deposits and
-- unpaid invoices, so the owner can see them.
create or replace function public.deletion_request_approve(p_id uuid, p_note text default null) -- the request, and words to the asker (optional)
returns void language plpgsql security definer -- gives nothing back; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
declare
  d public.deletion_requests; -- the request
  v_note text := nullif(btrim(coalesce(p_note, '')), ''); -- the owner's words, tidied
begin
  if not private.is_owner() then -- only the owner decides (Carla, 30 Dec 2026)
    raise exception 'Only the owner can approve a deletion request.' using errcode = '42501'; -- refuses
  end if; -- end of the access check
  select * into d from public.deletion_requests where id = p_id for update; -- reads the request, holding it
  if d.id is null or d.status not in ('waiting', 'objected') then -- missing, or not waiting for a decision
    raise exception 'That request is not waiting for a decision.' using errcode = '23514'; -- says so
  end if; -- end of the check
  update public.deletion_requests set -- approves it:
    status = 'cooling_off', approved_at = now(), approved_by = (select auth.uid()), -- now, by the owner,
    delete_on = now() + interval '14 days', -- carried out in 14 days
    refund_cents = private.deletion_prepaid_cents(d.student_ids), -- prepaid sessions to refund,
    deposit_cents = (select coalesce(sum(x.amount_cents), 0)::int from public.billing_booking_deposits x -- booking deposits still held,
                     where x.student_id = any (d.student_ids) and x.status = 'held'), -- (for these learners)
    unpaid_cents = (select coalesce(sum(i.total_cents), 0)::int from public.billing_invoices i -- and invoices still owing
                    where i.status = 'open' and i.family_id in (select private.deletion_families(d.own_account, d.student_ids))), -- (for the families touched)
    answer = coalesce(v_note, answer) -- and any words to the asker
  where id = p_id; -- this request
  update public.privacy_requests p set status = 'in_progress', acknowledged_at = coalesce(p.acknowledged_at, now()), handled_by = (select auth.uid()), -- the privacy request is being worked on,
    outcome = 'CLG has approved your request. The information will be deleted on ' || to_char((now() + interval '14 days') at time zone 'Australia/Adelaide', 'FMDD FMMonth YYYY') -- saying when it will be deleted,
      || '. Until then you can change your mind and cancel it on Your privacy.' || coalesce(' ' || v_note, '') -- that they can cancel until then, and the owner's words
  where p.id = d.privacy_request_id and p.closed_at is null; -- if it is still open
  if d.asked_by is not null then -- the asker still has a login:
    perform private.add_notice(d.asked_by, null, null, 'account_change', 'Your deletion request was approved', -- tells them in the app:
      'CLG will delete the information on ' || to_char((now() + interval '14 days') at time zone 'Australia/Adelaide', 'FMDD FMMonth YYYY') || '. Until then you can cancel it on Your privacy.', now()); -- when, and that they can cancel
  end if; -- end of the notice
  perform private.log_event('deletion_request_approve', 'deletion_requests', p_id::text); -- notes it in the activity log
end;
$$;
revoke all on function public.deletion_request_approve(uuid, text) from public, anon; -- not for people who are not signed in
grant execute on function public.deletion_request_approve(uuid, text) to authenticated; -- signed-in people (the function checks for the owner)

-- The owner refuses a request, giving the reason (shown to the asker, who
-- can then complain to the privacy regulator).
create or replace function public.deletion_request_refuse(p_id uuid, p_reason text) -- the request, and why
returns void language plpgsql security definer -- gives nothing back; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
declare
  v_reason text := nullif(btrim(coalesce(p_reason, '')), ''); -- the reason, tidied
  v_privacy uuid; -- its privacy request
begin
  if not private.is_owner() then -- only the owner decides
    raise exception 'Only the owner can refuse a deletion request.' using errcode = '42501'; -- refuses
  end if; -- end of the access check
  if v_reason is null or char_length(v_reason) > 2000 then -- no reason, or too long
    raise exception 'Write the reason for refusing (up to 2,000 characters). The person will see it, and they can complain to the privacy regulator.' using errcode = '23514'; -- asks for one
  end if; -- end of the reason check
  update public.deletion_requests d set status = 'refused', answer = v_reason, done_at = now(), names = null, reason = null, objection = null -- closes it with the reason, clearing the details
  where d.id = p_id and d.status in ('waiting', 'cooling_off', 'objected') -- this request, still open
  returning d.privacy_request_id into v_privacy; -- keeps the privacy request's id
  if not found then -- nothing changed
    raise exception 'That request is not open.' using errcode = '23514'; -- says so
  end if; -- end of the check
  update public.privacy_requests p set status = 'refused', outcome = v_reason, handled_by = (select auth.uid()), -- the privacy request is refused with the same reason,
    acknowledged_at = coalesce(p.acknowledged_at, now()), closed_at = now() -- and closed now
  where p.id = v_privacy and p.closed_at is null; -- if it is still open
  perform private.log_event('deletion_request_refuse', 'deletion_requests', p_id::text); -- notes it in the activity log
end;
$$;
revoke all on function public.deletion_request_refuse(uuid, text) from public, anon; -- not for people who are not signed in
grant execute on function public.deletion_request_refuse(uuid, text) to authenticated; -- signed-in people (the function checks for the owner)

-- The owner marks the refund of prepaid sessions as done (paid back in
-- Stripe or Xero). Once the deletion is also done, the names are cleared.
create or replace function public.deletion_request_refund_done(p_id uuid) -- the request
returns void language plpgsql security definer -- gives nothing back; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
begin
  if not private.is_owner() then -- only the owner handles refunds here
    raise exception 'Only the owner can mark a refund as done.' using errcode = '42501'; -- refuses
  end if; -- end of the access check
  update public.deletion_requests d set refund_done_at = now(), refund_done_by = (select auth.uid()), -- marks the refund done now, by the owner,
    names = case when d.status = 'done' then null else d.names end -- and clears the names if the deletion is already done
  where d.id = p_id and d.refund_done_at is null and (d.refund_cents > 0 or d.deposit_cents > 0); -- this request, with money to give back, not yet marked
  if not found then -- nothing changed
    raise exception 'That request has no refund waiting.' using errcode = '23514'; -- says so
  end if; -- end of the check
end;
$$;
revoke all on function public.deletion_request_refund_done(uuid) from public, anon; -- not for people who are not signed in
grant execute on function public.deletion_request_refund_done(uuid) to authenticated; -- signed-in people (the function checks for the owner)

-- Carries out an approved request: tells tutors about their sessions that
-- are no longer happening, tells other parents if the family has lost its
-- bill payer, deletes the learners' records and the login, closes the
-- privacy request, and clears the names. Records CLG must keep by law
-- (invoices, payments, contracts, pay records and child safety records) are
-- never deleted: their link to the person is cleared instead. Raises an
-- error, changing nothing, when there is a hold on the records.
create or replace function private.deletion_request_carry_out(p_id uuid) -- the request
returns void language plpgsql security definer -- gives nothing back; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
declare
  d public.deletion_requests; -- the request
  v_student uuid; -- one learner
  v_email text; -- the asker's email, for the "it is done" email
  r record; -- one session or parent to tell
begin
  select * into d from public.deletion_requests where id = p_id for update; -- reads the request, holding it
  if d.id is null or d.status <> 'cooling_off' then -- missing, or not approved and waiting
    raise exception 'That request is not approved and waiting to be carried out.' using errcode = '23514'; -- says so
  end if; -- end of the check
  if private.has_hold(null, d.own_account) or exists (select 1 from unnest(d.student_ids) x where private.has_hold(x, null)) then -- a hold on the login or a learner
    raise exception 'There is a hold on these records, so they cannot be deleted yet. Release the hold first, or refuse the request with the reason.' using errcode = '23514'; -- explains
  end if; -- end of the hold check

  for r in -- each session still to come for these learners:
    select x.tutor_id, x.starts_at from public.sessions x -- the session's tutor and start time
    where x.student_id = any (d.student_ids) and x.status = 'scheduled' and x.starts_at > now() -- booked and still to come
  loop -- (each session)
    perform private.add_notice(r.tutor_id, null, null, 'session_cancelled', 'Session cancelled', -- tells the tutor (no names, as the family's information is being deleted):
      'Your session on ' || to_char(r.starts_at at time zone 'Australia/Adelaide', 'FMDay FMDD FMMonth "at" FMHH12:MI am') -- when it was,
        || ' (Adelaide time) is cancelled because the family has left CLG. Nothing else is needed from you.', now()); -- and why
  end loop; -- next session

  if d.own_account is not null then -- the login is being deleted:
    for r in -- each other parent of a family this login pays for, where the family carries on:
      select distinct l.parent_id from public.billing_accounts b -- the family's billing
      join public.students s on s.family_id = b.family_id -- its learners
      join public.parent_student_links l on l.student_id = s.id -- their parents
      where b.bill_payer_id = d.own_account -- paid for by this login,
        and not (s.id = any (d.student_ids)) -- learners who stay,
        and l.parent_id <> d.own_account -- and parents other than this login
    loop -- (each parent)
      perform private.add_notice(r.parent_id, null, null, 'account_change', 'Your family needs a bill payer', -- tells them in the app:
        'The person who paid for your family''s sessions has left CLG. To keep booking sessions, open Billing and accept the family terms to become the bill payer. Nothing is charged to you until you agree.', now()); -- what to do, and that nothing is charged until they agree
    end loop; -- next parent
  end if; -- end of the bill payer part
  select ap.email into v_email from public.account_private ap where ap.account_id = d.asked_by; -- the asker's email, in case their login is deleted below

  foreach v_student in array d.student_ids loop -- for each learner:
    if exists (select 1 from public.students s where s.id = v_student) then -- still there
      perform private.delete_student(v_student); -- deletes their records (and their own login, if it holds no other role)
    end if; -- end of the check
  end loop; -- next learner
  if d.own_account is not null and not private.is_staff_account(d.own_account) then -- the login, if it is not a staff login
    delete from auth.users where id = d.own_account; -- deletes it (its profile, links and settings go with it)
  end if; -- end of the login part

  update public.privacy_requests p set status = 'done', closed_at = now(), acknowledged_at = coalesce(p.acknowledged_at, now()), -- closes the privacy request as done,
    outcome = 'Done. The information was deleted on ' || to_char(now() at time zone 'Australia/Adelaide', 'FMDD FMMonth YYYY') -- saying when,
      || '. CLG keeps only what the law requires: invoices and payment records, and any child safety records.' -- and what is kept by law
  where p.id = d.privacy_request_id and p.closed_at is null; -- if it is still open
  update public.deletion_requests set status = 'done', done_at = now(), -- marks the request done now,
    names = case when (refund_cents > 0 or deposit_cents > 0) and refund_done_at is null then names end, -- keeping the names only while a refund is waiting,
    reason = null, objection = null, -- clearing the details,
    confirm_email = case when exists (select 1 from public.accounts a where a.id = d.asked_by) then null else v_email end -- and, when the asker's login is gone, keeping their email only until the "it is done" email is sent
  where id = p_id; -- this request
  if d.asked_by is not null and d.asked_by is distinct from d.own_account and exists (select 1 from public.accounts a where a.id = d.asked_by) then -- the asker still has a login (they asked about a child only):
    perform private.add_notice(d.asked_by, null, null, 'account_change', 'Information deleted', -- tells them in the app
      'CLG has deleted the information you asked about. CLG keeps only what the law requires: invoices and payment records, and any child safety records.', now()); -- what was done and what is kept
  end if; -- end of the notice
  perform private.log_event('erase_on_request', 'deletion_requests', p_id::text); -- notes it in the activity log (ids only)
end;
$$;
revoke all on function private.deletion_request_carry_out(uuid) from public; -- for the database's own use only

-- The owner skips the rest of the 14 days and deletes now, for example when
-- the legal time limit would otherwise be passed.
create or replace function public.deletion_request_delete_now(p_id uuid) -- the request
returns void language plpgsql security definer -- gives nothing back; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
begin
  if not private.is_owner() then -- only the owner can skip the 14 days
    raise exception 'Only the owner can delete straight away.' using errcode = '42501'; -- refuses
  end if; -- end of the access check
  perform private.deletion_request_carry_out(p_id); -- carries it out now
end;
$$;
revoke all on function public.deletion_request_delete_now(uuid) from public, anon; -- not for people who are not signed in
grant execute on function public.deletion_request_delete_now(uuid) to authenticated; -- signed-in people (the function checks for the owner)

-- The nightly job: carries out every approved request whose 14 days are
-- over. One that cannot be carried out (a hold) is left open and the owner
-- and Operations admins are told. Gives back how many were carried out.
create or replace function private.run_deletion_requests() -- no inputs
returns integer language plpgsql security definer -- gives back the count; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
declare
  v_id uuid; -- one request
  v_done integer := 0; -- how many were carried out
begin
  for v_id in select d.id from public.deletion_requests d where d.status = 'cooling_off' and d.delete_on <= now() order by d.delete_on loop -- each one due, oldest first
    begin -- tries it on its own, so one problem does not stop the others
      perform private.deletion_request_carry_out(v_id); -- carries it out
      v_done := v_done + 1; -- counts it
    exception when others then -- it could not be carried out:
      perform private.notify_admins('A deletion could not be carried out', 'An approved deletion request could not be carried out tonight: ' || left(sqlerrm, 300) || ' Open Admin, then Privacy requests.'); -- tells the owner and Operations admins why
    end; -- end of this one
  end loop; -- next request
  return v_done; -- gives back the count
end;
$$;
revoke all on function private.run_deletion_requests() from public; -- for the database's own use only

-- "It is done" emails to people whose login was deleted, so they still get
-- an answer. The email address is cleared as soon as it is handed over.
create or replace function private.deletion_done_emails_waiting() -- no inputs
returns boolean language sql stable security definer -- gives back true or false; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the check
  select exists (select 1 from public.deletion_requests d where d.confirm_email is not null and d.confirm_emailed_at is null) -- any email still to send
$$; -- end of the function
revoke all on function private.deletion_done_emails_waiting() from public; -- for the database's own use only

-- Hands the waiting "it is done" emails to the email sender.
create or replace function public.deletion_done_emails_claim(p_limit integer default 50) -- up to this many emails
returns table (id uuid, email text, first_name text, subject text, body text, link text, button text, footer text) -- one email per request
language plpgsql security definer -- reads and marks the emails; runs with the owner's rights
set search_path = '' -- only fully named tables, for safety
as $$
begin
  return query -- gives back:
  with due as ( -- the emails to send:
    select d.id from public.deletion_requests d -- each request
    where d.confirm_email is not null and d.confirm_emailed_at is null -- with an email still to send
    order by d.done_at -- oldest first
    limit least(greatest(p_limit, 1), 100) -- at most the number asked for (1 to 100)
    for update skip locked -- so two senders never take the same one
  ), marked as ( -- marks them handed over:
    update public.deletion_requests d set confirm_emailed_at = now(), confirm_email_id = gen_random_uuid() -- the time and a new email id
    from due where d.id = due.id -- (only the ones taken)
    returning d.confirm_email_id, d.confirm_email -- what the email needs
  ) -- end of the steps
  select m.confirm_email_id, m.confirm_email, -- the email's id and address,
    ''::text, -- no first name (it has been deleted),
    'Your information has been deleted'::text, -- the subject,
    'As you asked, CLG Tutoring has deleted your login and the information you asked about.' -- what was done,
      || E'\n\nCLG keeps only what the law requires: invoices and payment records (for tax law), and any child safety records.' -- what is kept and why,
      || E'\n\nIf a refund of sessions you paid for in advance is due, CLG will pay it back to the card or account you paid with.' -- about refunds,
      || E'\n\nIf you have a question or are not happy with how this was handled, the privacy policy below explains how to contact CLG. You can also complain to the Office of the Australian Information Commissioner (oaic.gov.au).' -- where to ask or complain,
      || E'\n\nWarm regards,\nThe CLG Tutoring team', -- and the sign-off,
    '/privacy'::text, -- the button opens the privacy policy (there is no login any more),
    'Read the privacy policy'::text, -- the button's words
    'ABN 61 247 841 912. You received this email because you asked CLG to delete your information.'::text -- and the small print
  from marked m; -- each email taken
  update public.deletion_requests d set confirm_email = null -- clears the address now it has been handed over
  where d.confirm_emailed_at is not null and d.confirm_email is not null; -- (every one already handed over)
end;
$$;
revoke all on function public.deletion_done_emails_claim(integer) from public, anon, authenticated; -- the server only
grant execute on function public.deletion_done_emails_claim(integer) to service_role; -- the email sender

-- If sending failed, the address is already cleared, so the email cannot be
-- tried again: the owner is told instead, to answer by hand.
create or replace function public.deletion_done_emails_release(p_ids uuid[]) -- the emails that failed
returns void language plpgsql security definer -- gives nothing back; runs with the owner's rights
set search_path = '' -- only fully named tables, for safety
as $$
begin
  if exists (select 1 from public.deletion_requests d where d.confirm_email_id = any (p_ids)) then -- one of ours failed
    perform private.notify_admins('A "your information has been deleted" email failed', 'The email could not be sent, and the address has already been deleted. The privacy request in Admin shows the deletion was done.'); -- tells the owner and Operations admins
  end if; -- end of the check
end;
$$;
revoke all on function public.deletion_done_emails_release(uuid[]) from public, anon, authenticated; -- the server only
grant execute on function public.deletion_done_emails_release(uuid[]) to service_role; -- the email sender

-- ===========================================================================
-- Part 3: warnings before automatic deletion (shared core: retention)
-- ===========================================================================

-- "Keep my account": the last time a person asked CLG to keep their login
-- or a learner's records. Counts as activity, so the keeping period starts
-- again from then.
create table if not exists public.retention_keeps ( -- one row per login or learner kept
  id uuid primary key default gen_random_uuid(), -- its id
  account_id uuid references public.accounts (id) on delete cascade, -- a login kept (the row goes with the login)
  student_id uuid references public.students (id) on delete cascade, -- or a learner's records kept (the row goes with the learner)
  kept_at timestamptz not null default now(), -- when they last asked
  kept_by uuid references public.accounts (id) on delete set null, -- who asked
  check (num_nonnulls(account_id, student_id) = 1) -- exactly one of the two
); -- end of retention_keeps
create unique index if not exists retention_keeps_account on public.retention_keeps (account_id) where account_id is not null; -- one row per login (and a quick lookup)
create unique index if not exists retention_keeps_student on public.retention_keeps (student_id) where student_id is not null; -- one row per learner (and a quick lookup)
create index if not exists retention_keeps_kept_by on public.retention_keeps (kept_by) where kept_by is not null; -- quick clean-up when a login is deleted
alter table public.retention_keeps enable row level security; -- turns on access rules
revoke all on public.retention_keeps from anon, authenticated; -- nobody reads or writes it directly (only the functions here)

-- One row per warning email: who it goes to, what is due to be deleted,
-- the date, and which warning (30 days or 7 days before).
create table if not exists public.retention_warnings ( -- one row per warning to one person
  account_id uuid not null references public.accounts (id) on delete cascade, -- who it goes to
  kind text not null check (kind in ('student', 'account')), -- a learner's records, or an unused login
  record_id uuid not null, -- which learner or login
  due_on date not null, -- the day it is due to be deleted
  stage smallint not null check (stage in (30, 7)), -- the 30-day or the 7-day warning
  name text not null check (char_length(name) <= 200), -- the learner's or person's name, for the email
  email_id uuid, -- the id given to the email when it was sent
  emailed_at timestamptz, -- when it was sent (empty while waiting)
  created_at timestamptz not null default now(), -- when it was queued
  primary key (account_id, kind, record_id, due_on, stage) -- each warning once
); -- end of retention_warnings
create index if not exists retention_warnings_waiting on public.retention_warnings (created_at) where emailed_at is null; -- quick: the emails still to send
create index if not exists retention_warnings_record on public.retention_warnings (kind, record_id, emailed_at); -- quick: whether a record was warned about
alter table public.retention_warnings enable row level security; -- turns on access rules
revoke all on public.retention_warnings from anon, authenticated; -- nobody reads or writes it directly (only the functions here)

-- A learner's last activity, as before (last update, matches, enrolments
-- and session notes), plus the last time someone pressed "Keep my account".
create or replace function private.student_last_activity(p_student uuid) -- the learner
returns timestamptz language sql stable -- gives back a time; reads only
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the latest of:
  select greatest( -- the latest of these:
    s.last_activity_at, -- the last update to the learner,
    s.created_at, -- when they were added,
    (select max(case when a.ends_on is null or a.ends_on >= current_date then now() -- a tutor match still going counts as now,
                     else a.ends_on::timestamptz end) -- otherwise the day it ended,
     from public.tutor_assignments a where a.student_id = s.id), -- (from the learner's matches)
    (select max(case when e.status <> 'ended' or e.ends_on >= current_date then now() -- an enrolment still going counts as now,
                     else coalesce(e.ends_on::timestamptz, e.created_at) end) -- otherwise the day it ended,
     from public.enrolments e where e.student_id = s.id), -- (from the learner's enrolments)
    (select max(n.session_date)::timestamptz from public.session_notes n where n.student_id = s.id), -- the last session note,
    (select k.kept_at from public.retention_keeps k where k.student_id = s.id) -- and the last "Keep my account"
  ) -- end of the list
  from public.students s where s.id = p_student -- for this learner
$$; -- end of the function

-- The list of records due for deletion by a given time. Same as before,
-- except an unused login's period also starts again from "Keep my account".
create or replace function private.retention_due(p_at timestamptz) -- the time to check against
returns table (kind text, record_id uuid, due_at timestamptz) -- what kind of record, which one, and when it is due
language sql stable -- reads only
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the query:
  select 'student', s.id, private.student_last_activity(s.id) + private.keep_for('student_records') -- a learner, and when they are due,
  from public.students s -- from every learner,
  where private.student_last_activity(s.id) + private.keep_for('student_records') <= p_at -- whose keeping period has passed,
    and not private.has_hold(s.id, s.account_id) -- and who has no hold

  union all -- plus:

  select 'tutor', t.account_id, t.ended_on::timestamptz + private.keep_for('former_tutors') -- a former tutor, and when they are due,
  from public.tutor_profiles t -- from every tutor profile,
  where not t.active -- that is switched off,
    and t.ended_on is not null -- with a finish date,
    and t.ended_on::timestamptz + private.keep_for('former_tutors') <= p_at -- whose keeping period has passed,
    and not private.has_hold(null, t.account_id) -- and who has no hold

  union all -- plus:

  select 'account', a.id, greatest(a.created_at, u.last_sign_in_at, k.kept_at) + private.keep_for('unused_accounts') -- a login, and when it is due,
  from public.accounts a -- from every login,
  join auth.users u on u.id = a.id -- with its sign-in details,
  left join public.retention_keeps k on k.account_id = a.id -- and its last "Keep my account", if any,
  where greatest(a.created_at, u.last_sign_in_at, k.kept_at) + private.keep_for('unused_accounts') <= p_at -- unused for the set period,
    and not exists (select 1 from public.account_roles r -- with no
                    where r.account_id = a.id and r.role in ('admin', 'tutor')) -- staff role,
    and not exists (select 1 from public.parent_student_links l where l.parent_id = a.id) -- no linked children,
    and not exists (select 1 from public.students s where s.account_id = a.id) -- no learner record,
    and not exists (select 1 from public.staff_departures sd -- not someone who left the staff
                    where sd.account_id = a.id -- (this person)
                      and sd.left_on::timestamptz + private.keep_for('former_tutors') > p_at) -- less than 7 years ago,
    and not exists (select 1 from public.tutor_profiles tp -- not a former tutor
                    where tp.account_id = a.id -- (this person)
                      and coalesce(tp.ended_on, current_date)::timestamptz + private.keep_for('former_tutors') > p_at) -- whose tutor records are still being kept,
    and not private.has_hold(null, a.id) -- and with no hold
$$; -- end of the function
revoke execute on function private.retention_due(timestamptz) from public; -- nobody calls it directly; only the clean-up functions use it

-- Who is warned about a record: the login itself; or, for a learner, their
-- own login and every linked parent.
create or replace function private.retention_recipients(p_kind text, p_record uuid) -- the kind and which record
returns table (account_id uuid) -- one row per person
language sql stable security definer -- reads only; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the list
  select p_record where p_kind = 'account' -- an unused login: the person themselves
  union -- and
  select s.account_id from public.students s where p_kind = 'student' and s.id = p_record and s.account_id is not null -- a learner's own login
  union -- and
  select l.parent_id from public.parent_student_links l where p_kind = 'student' and l.student_id = p_record -- every linked parent
$$; -- end of the function
revoke all on function private.retention_recipients(text, uuid) from public; -- for the database's own use only

-- True when a record may now be deleted: it was warned about at least 6
-- days ago, or there is nobody to warn, or it is more than 60 days past its
-- date (so a broken email service cannot keep records for ever).
create or replace function private.retention_warned_enough(p_kind text, p_record uuid, p_due timestamptz) -- the kind, which record, and when it was due
returns boolean language sql stable security definer -- gives back true or false; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the check
  select p_kind not in ('student', 'account') -- other kinds (former tutors) have no warning,
    or p_due < now() - interval '60 days' -- or it is long past its date,
    or not exists (select 1 from private.retention_recipients(p_kind, p_record)) -- or there is nobody to warn,
    or exists (select 1 from public.retention_warnings w -- or a warning went out
               where w.kind = p_kind and w.record_id = p_record and w.emailed_at <= now() - interval '6 days') -- at least 6 days ago
$$; -- end of the function
revoke all on function private.retention_warned_enough(text, uuid, timestamptz) from public; -- for the database's own use only

-- The nightly clean-up, as before, except learners and unused logins are
-- only deleted once their warning has gone out (see above).
create or replace function private.run_retention() -- no inputs
returns table (kind text, deleted integer) -- how many of each kind were deleted
language plpgsql security definer -- runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
declare
  r record; -- one record due
  v_students integer := 0; -- learners deleted
  v_tutors integer := 0; -- former tutors deleted
  v_accounts integer := 0; -- unused logins deleted
  v_log integer := 0; -- old activity log rows deleted
begin
  for r in select d.kind, d.record_id, d.due_at from private.retention_due(now()) d loop -- each record due:
    if r.kind = 'student' and private.retention_warned_enough('student', r.record_id, r.due_at) then -- a learner, warned in time:
      perform private.delete_student(r.record_id); -- deletes their records
      v_students := v_students + 1; -- counts it
    elsif r.kind = 'tutor' then -- a former tutor:
      perform private.delete_former_tutor(r.record_id); -- deletes their tutor records
      v_tutors := v_tutors + 1; -- counts it
    end if; -- (logins are done below)
  end loop; -- next record

  -- Logins are checked after learners, so a parent whose last child was
  -- just removed is judged on their own sign-in date.
  for r in select d.record_id, d.due_at from private.retention_due(now()) d where d.kind = 'account' loop -- each unused login due:
    if private.retention_warned_enough('account', r.record_id, r.due_at) then -- warned in time:
      delete from auth.users where id = r.record_id; -- deletes it
      v_accounts := v_accounts + 1; -- counts it
    end if; -- end of the check
  end loop; -- next login

  delete from public.audit_log where at < now() - private.keep_for('activity_log'); -- old activity log rows
  get diagnostics v_log = row_count; -- counts them

  perform private.purge_login_attempts(); -- failed-login records (90 days) and old account locks
  delete from public.retention_warnings w where w.due_on < current_date - 90; -- old warning rows (the record is long gone or kept)

  insert into public.retention_log (kind, deleted) values -- notes the counts:
    ('student_records', v_students), -- learners,
    ('former_tutors', v_tutors), -- former tutors,
    ('unused_accounts', v_accounts), -- unused logins,
    ('activity_log', v_log); -- and activity log rows

  return query values -- gives back the counts:
    ('student_records'::text, v_students), -- learners,
    ('former_tutors', v_tutors), -- former tutors,
    ('unused_accounts', v_accounts), -- unused logins,
    ('activity_log', v_log); -- and activity log rows
end;
$$;
revoke execute on function private.run_retention() from public; -- for the nightly job only

-- Queues the warning emails each night: a 30-day warning when a learner's
-- records or an unused login are due to be deleted in 8 to 30 days, and a
-- 7-day warning when 7 days or fewer are left. Gives back how many were
-- queued.
create or replace function private.queue_retention_warnings() -- no inputs
returns integer language plpgsql security definer -- gives back the count; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
declare
  v_count integer; -- how many were queued
begin
  insert into public.retention_warnings (account_id, kind, record_id, due_on, stage, name) -- queues:
  select p.account_id, d.kind, d.record_id, -- for each person to tell, the record,
    greatest(d.due_at, now() + interval '7 days')::date, -- the day it will be deleted (never sooner than 7 days from now, as deletion waits for the warning),
    case when d.due_at <= now() + interval '7 days' then 7 else 30 end, -- which warning,
    left(coalesce(s.full_name, a.full_name, 'your account'), 200) -- and the name
  from private.retention_due(now() + interval '30 days') d -- each learner or login due in the next 30 days
  cross join lateral private.retention_recipients(d.kind, d.record_id) p -- with each person to tell
  left join public.students s on d.kind = 'student' and s.id = d.record_id -- (the learner's name)
  left join public.accounts a on d.kind = 'account' and a.id = d.record_id -- (the person's name)
  join public.account_private ap on ap.account_id = p.account_id -- (only people with an email address)
  where d.kind in ('student', 'account') -- learners and unused logins only
    and not exists (select 1 from public.retention_warnings w -- not already warned at this stage
                    where w.account_id = p.account_id and w.kind = d.kind and w.record_id = d.record_id -- (same person and record)
                      and w.stage = case when d.due_at <= now() + interval '7 days' then 7 else 30 end -- (same stage)
                      and w.created_at > now() - interval '45 days') -- (in this round)
  on conflict do nothing; -- each warning once
  get diagnostics v_count = row_count; -- counts them
  return v_count; -- gives back the count
end;
$$;
revoke all on function private.queue_retention_warnings() from public; -- for the nightly job only

-- Whether any warning email is waiting (wakes the email sender).
create or replace function private.retention_warning_emails_waiting() -- no inputs
returns boolean language sql stable security definer -- gives back true or false; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the check
  select exists (select 1 from public.retention_warnings w where w.emailed_at is null and w.created_at > now() - interval '3 days') -- any warning waiting, and not too old
$$; -- end of the function
revoke all on function private.retention_warning_emails_waiting() from public; -- for the database's own use only

-- A keeping period in words, such as "12 months" or "2 years".
create or replace function private.period_words(p interval) -- the period
returns text language sql immutable -- gives back the words; the same input always gives the same words
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the words
  select case -- by size:
    when (extract(year from p) * 12 + extract(month from p)) = 0 then extract(day from p)::int || ' days' -- under a month: in days,
    when (extract(year from p) * 12 + extract(month from p))::int % 12 = 0 and extract(year from p) > 1 then extract(year from p)::int || ' years' -- whole years (2 or more): in years,
    else (extract(year from p) * 12 + extract(month from p))::int || ' months' -- otherwise in months
  end -- end of the choice
$$; -- end of the function
revoke all on function private.period_words(interval) from public; -- for the database's own use only

-- Hands the waiting warning emails to the email sender.
create or replace function public.retention_warning_emails_claim(p_limit integer default 50) -- up to this many emails
returns table (id uuid, email text, first_name text, subject text, body text, link text, button text, footer text) -- one email per warning
language plpgsql security definer -- reads and marks the emails; runs with the owner's rights
set search_path = '' -- only fully named tables, for safety
as $$
begin
  return query -- gives back:
  with due as ( -- the emails to send:
    select w.account_id, w.kind, w.record_id, w.due_on, w.stage from public.retention_warnings w -- each warning
    where w.emailed_at is null and w.created_at > now() - interval '3 days' -- waiting, and not too old
    order by w.created_at -- oldest first
    limit least(greatest(p_limit, 1), 100) -- at most the number asked for (1 to 100)
    for update skip locked -- so two senders never take the same one
  ), marked as ( -- marks them sent:
    update public.retention_warnings w set email_id = gen_random_uuid(), emailed_at = now() -- a new email id and the time
    from due where w.account_id = due.account_id and w.kind = due.kind and w.record_id = due.record_id and w.due_on = due.due_on and w.stage = due.stage -- (only the ones taken)
    returning w.email_id, w.account_id, w.kind, w.record_id, w.due_on, w.name -- what the email needs
  ) -- end of the steps
  select m.email_id, -- the email's id,
    ap.email, -- who it goes to,
    private.first_name(a.full_name), -- their first name,
    case when m.kind = 'account' then 'Your CLG Tutoring login will be deleted on ' || to_char(m.due_on, 'FMDD FMMonth YYYY') -- the subject, for a login,
         else private.first_name(m.name) || '''s CLG records will be deleted on ' || to_char(m.due_on, 'FMDD FMMonth YYYY') end, -- or for a learner,
    case when m.kind = 'account' then -- the message, for a login:
      'Your CLG Tutoring login has not been used for ' || private.period_words(private.keep_for('unused_accounts')) || '. To protect your privacy, CLG deletes logins that are no longer used.' -- why,
      || E'\n\nYour login will be deleted on ' || to_char(m.due_on, 'FMDD FMMonth YYYY') || '.' -- when,
      || E'\n\nIf you would like to keep it, press "Keep my account", sign in, and press "Keep my account" again on the Your privacy page.' -- how to keep it,
    else -- or for a learner:
      'CLG keeps a learner''s records for ' || private.period_words(private.keep_for('student_records')) || ' after their last session, then deletes them to protect their privacy.' -- why,
      || E'\n\n' || m.name || '''s records will be deleted on ' || to_char(m.due_on, 'FMDD FMMonth YYYY') || '. Before then, you can download a copy from the Your privacy page.' -- when, and the download,
      || E'\n\nIf you would like CLG to keep them, press "Keep my account", sign in, and press "Keep my account" again on the Your privacy page.' -- how to keep them,
    end
      || E'\n\nIf you are happy for this to happen, there is nothing you need to do.' -- that nothing is needed otherwise,
      || E'\n\nWarm regards,\nThe CLG Tutoring team', -- and the sign-off,
    '/my-privacy?keep=1'::text, -- the page the button opens,
    'Keep my account'::text, -- the button's words,
    'ABN 61 247 841 912. You received this email because you have a profile at app.clgtutoring.com.'::text -- and the small print
  from marked m -- each email taken
  join public.account_private ap on ap.account_id = m.account_id -- their email
  join public.accounts a on a.id = m.account_id; -- their name
end;
$$;
revoke all on function public.retention_warning_emails_claim(integer) from public, anon, authenticated; -- the server only
grant execute on function public.retention_warning_emails_claim(integer) to service_role; -- the email sender

-- Puts warning emails back if sending failed (only ones taken in the last hour).
create or replace function public.retention_warning_emails_release(p_ids uuid[]) -- the emails that failed
returns void language sql security definer -- gives nothing back; runs with the owner's rights
set search_path = '' -- only fully named tables, for safety
as $$ -- the change
  update public.retention_warnings set email_id = null, emailed_at = null -- marks them as not sent
  where email_id = any (p_ids) and emailed_at > now() - interval '1 hour' -- for these emails, taken in the last hour
$$; -- end of the function
revoke all on function public.retention_warning_emails_release(uuid[]) from public, anon, authenticated; -- the server only
grant execute on function public.retention_warning_emails_release(uuid[]) to service_role; -- the email sender

-- Wakes the email sender for these emails too. The shared check is
-- extended rather than copied, so changes other modules made to it stay.
do $$ -- a small block of code
declare -- working values:
  v_def text; -- the shared check's code
  v_add text; -- the checks to add
begin -- start
  if to_regprocedure('private.emails_waiting()') is null then return; end if; -- the shared check is not there: nothing to do
  v_def := replace(pg_catalog.pg_get_functiondef('private.emails_waiting()'::regprocedure), chr(13), ''); -- reads its current code (without Windows line endings)
  v_add := ''; -- nothing to add yet
  if strpos(v_def, 'private.retention_warning_emails_waiting()') = 0 then v_add := v_add || E'\n  or private.retention_warning_emails_waiting()'; end if; -- the warning emails, if not there yet
  if strpos(v_def, 'private.deletion_done_emails_waiting()') = 0 then v_add := v_add || E'\n  or private.deletion_done_emails_waiting()'; end if; -- the "it is done" emails, if not there yet
  if v_add <> '' then -- something to add:
    v_def := regexp_replace(v_def, '\s*\$function\$\s*$', v_add || E'\n$function$\n'); -- adds them at the end
    execute v_def; -- saves the new code
  end if; -- end of the check
end; -- finish
$$; -- end of the block

-- "Keep my account": the signed-in person asks CLG to keep their login and
-- the records of the learners they look after (or their own learner
-- record). The keeping periods start again from now. Gives back how many
-- logins and learners were kept.
create or replace function public.retention_keep_mine() -- no inputs: always the signed-in person
returns integer language plpgsql security definer -- gives back the count; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
declare
  v_me uuid := (select auth.uid()); -- the person
  v_count integer := 0; -- how many were kept
  v_rows integer; -- rows changed by one step
begin
  if v_me is null then -- not signed in
    raise exception 'Please sign in first.' using errcode = '42501'; -- refuses
  end if; -- end of the check
  insert into public.retention_keeps (account_id, kept_by) values (v_me, v_me) -- keeps their login,
  on conflict (account_id) where account_id is not null do update set kept_at = now(), kept_by = v_me; -- (or updates the time)
  v_count := 1; -- counts the login
  insert into public.retention_keeps (student_id, kept_by) -- keeps each learner they look after:
  select x.id, v_me from ( -- (each learner once)
    select l.student_id as id from public.parent_student_links l where l.parent_id = v_me and l.can_manage -- their children,
    union -- and
    select s.id from public.students s where s.account_id = v_me -- their own learner record
  ) x -- end of the list
  on conflict (student_id) where student_id is not null do update set kept_at = now(), kept_by = v_me; -- (or updates the time)
  get diagnostics v_rows = row_count; -- counts them
  perform private.log_event('retention_keep', 'accounts', v_me::text); -- notes it in the activity log
  return v_count + v_rows; -- gives back the count
end;
$$;
revoke all on function public.retention_keep_mine() from public, anon; -- not for people who are not signed in
grant execute on function public.retention_keep_mine() to authenticated; -- signed-in people (only their own records)

-- What of the signed-in person's is due to be deleted in the next 30 days:
-- their own login, and the learners they look after (shown on Your
-- privacy, with "Keep my account").
create or replace function public.my_retention_due() -- no inputs: always the signed-in person
returns table (kind text, name text, due_on date) -- one row per login or learner due
language sql stable security definer -- reads only; runs with the owner's rights (filtered to the person's own records)
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the list
  select 'student', s.full_name, (private.student_last_activity(s.id) + private.keep_for('student_records'))::date -- a learner, and the day they are due
  from public.students s -- from the learners
  where (s.account_id = (select auth.uid()) -- that are the person themselves,
         or exists (select 1 from public.parent_student_links l where l.student_id = s.id and l.parent_id = (select auth.uid()) and l.can_manage)) -- or a child they look after,
    and private.student_last_activity(s.id) + private.keep_for('student_records') <= now() + interval '30 days' -- due in the next 30 days,
    and not private.has_hold(s.id, s.account_id) -- with no hold
  union all -- plus:
  select 'account', a.full_name, (greatest(a.created_at, u.last_sign_in_at, k.kept_at) + private.keep_for('unused_accounts'))::date -- their own login, and the day it is due
  from public.accounts a -- their login
  join auth.users u on u.id = a.id -- with its sign-in details
  left join public.retention_keeps k on k.account_id = a.id -- and its last "Keep my account", if any
  where a.id = (select auth.uid()) -- only their own login,
    and greatest(a.created_at, u.last_sign_in_at, k.kept_at) + private.keep_for('unused_accounts') <= now() + interval '30 days' -- due in the next 30 days,
    and not exists (select 1 from public.account_roles r where r.account_id = a.id and r.role in ('admin', 'tutor')) -- with no staff role (the same rules as the nightly clean-up),
    and not exists (select 1 from public.parent_student_links l where l.parent_id = a.id) -- no linked children,
    and not exists (select 1 from public.students s where s.account_id = a.id) -- no learner record,
    and not exists (select 1 from public.staff_departures sd where sd.account_id = a.id) -- not former staff (kept 7 years),
    and not exists (select 1 from public.tutor_profiles tp where tp.account_id = a.id) -- not a former tutor (kept 7 years),
    and not private.has_hold(null, a.id) -- and with no hold
$$; -- end of the function
revoke all on function public.my_retention_due() from public, anon; -- not for people who are not signed in
grant execute on function public.my_retention_due() to authenticated; -- signed-in people (only their own records)

-- ===========================================================================
-- Nightly jobs (Supabase's pg_cron; skipped where it is not installed, such
-- as the local test database)
-- ===========================================================================
do $$ -- a small block of code
begin -- start
  if exists (select 1 from pg_available_extensions where name = 'pg_cron') then -- pg_cron is available:
    execute 'create extension if not exists pg_cron with schema pg_catalog'; -- turns it on (if it is not already)
    execute $job$ select cron.schedule('clg-retention-warnings-nightly', '45 16 * * *', 'select private.queue_retention_warnings()') $job$; -- queues warning emails at 16:45 UTC (about 3:15 am in Adelaide), before the clean-up at 17:00
    execute $job$ select cron.schedule('clg-deletion-requests-nightly', '5 17 * * *', 'select private.run_deletion_requests()') $job$; -- carries out approved deletions at 17:05 UTC (about 3:35 am in Adelaide)
  end if; -- end of the check
end; -- finish
$$; -- end of the block
