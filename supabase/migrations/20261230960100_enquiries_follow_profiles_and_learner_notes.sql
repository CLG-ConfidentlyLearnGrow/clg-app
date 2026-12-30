-- Enquiries follow families into the app, new profiles are followed up, and
-- notes about a learner travel with them. Carla, 30 Dec 2026.
--
-- Carla asked: "Can the status be auto set? If they are contacted it can be
-- recorded here, but once they make a profile ... it should go to waitlist
-- or matched or whatever. Then the notes added to this are connected to
-- their actual profile", with "admin only" and "tutor and admin" notes, so
-- goals are not written twice. She also asked that someone who makes a
-- profile with no interest form still gets a call from the CLG team.
--
-- What this file does, in three parts:
--
-- 1. Learner notes (module: learner_notes). A note about one learner, seen
--    by front-desk admins only, or by front-desk admins and the learner's
--    current tutors. A note can be written on an enquiry before the family
--    has a profile; it moves to the learner's student record once the
--    enquiry is connected, so nothing is written twice. Families never see
--    these notes in the app.
--
-- 2. Enquiries connect to profiles (module: tutoring_enquiries). When a
--    person confirms the email address of a new family or learner profile,
--    any open enquiry sent from that same email address connects to the
--    profile, and its status becomes "Has a profile" by itself. Each learner
--    on the enquiry connects to the child (or learner) with the same first
--    name. Admins can connect or disconnect by hand. The enquiries page then
--    shows each learner's real matching stage (needs a tutor, waitlist,
--    offer waiting, assigned, active). "Contacted" stays a choice that admins
--    make by hand.
--
--    Safety: only a confirmed email address connects, so a person must
--    control the inbox that sent the enquiry. Connecting gives the family no
--    access to anything: enquiries and learner notes stay staff-only.
--
-- 3. New profile follow-ups (module: tutoring_enquiries). A family or
--    learner who creates a profile with no matching enquiry gets a row in the
--    same Tutoring enquiries list, so the front desk can contact them and
--    mark them Contacted. The owner and Operations admins get a "New family
--    profile" notice (no names in it). Every new family or learner also gets
--    a "Welcome to CLG Tutoring" email 5 minutes after confirming their email.
--
-- The enquiry's old single "Private notes" box is replaced by learner notes;
-- any notes already saved move across as admin-only notes about the first
-- learner. See docs/features/enquiry-to-profile.md. Safe to run more than
-- once. Run after 20261212400100 and 20261230400100.

-- ===========================================================================
-- Part 1: learner notes (module: learner_notes)
-- ===========================================================================

-- One note about one learner.
create table if not exists public.learner_notes ( -- one row per note
  id uuid primary key default gen_random_uuid(), -- its id
  student_id uuid references public.students (id) on delete cascade, -- the learner's student record (empty while the note sits on an enquiry)
  enquiry_id uuid references public.tutoring_enquiries (id) on delete cascade, -- the enquiry it sits on, until the learner has a profile
  from_enquiry_id uuid, -- the enquiry it was written on (kept as a plain id, so the note survives when the enquiry is deleted after 12 months)
  learner_index smallint check (learner_index between 0 and 3), -- which learner on the enquiry (0 is the first)
  seen_by text not null check (seen_by in ('admins', 'tutors')), -- "admins": front-desk admins only; "tutors": front-desk admins and the learner's current tutors
  body text not null check (char_length(body) between 1 and 4000), -- the note itself
  written_by uuid references public.accounts (id) on delete set null, -- who wrote it
  written_at timestamptz not null default now(), -- when
  check (student_id is not null or enquiry_id is not null), -- every note belongs to a learner or an enquiry
  check (enquiry_id is null or learner_index is not null) -- a note on an enquiry says which learner it is about
); -- end of learner_notes
create index if not exists learner_notes_student on public.learner_notes (student_id, written_at desc) where student_id is not null; -- quick: a learner's notes, newest first
create index if not exists learner_notes_enquiry on public.learner_notes (enquiry_id) where enquiry_id is not null; -- quick: the notes still sitting on an enquiry
create index if not exists learner_notes_from_enquiry on public.learner_notes (from_enquiry_id, learner_index) where from_enquiry_id is not null; -- quick: notes that came from an enquiry (to move them back if disconnected)
create index if not exists learner_notes_writer on public.learner_notes (written_by) where written_by is not null; -- quick clean-up when an account is removed
alter table public.learner_notes enable row level security; -- turns on access rules
revoke all on public.learner_notes from anon; -- people who are not signed in get nothing
revoke insert, update, delete, truncate on public.learner_notes from authenticated; -- changes only go through the functions below
grant select on public.learner_notes to authenticated; -- signed-in people may read, but only the rows the rule below allows

-- Every change to a note is logged in the shared activity log.
drop trigger if exists audit on public.learner_notes; -- removes the old trigger (so this file can run twice)
create trigger audit after insert or update or delete on public.learner_notes -- logs each change
  for each row execute function private.audit_change(); -- using the shared change log

-- Reading rule: front-desk admins see every note; a tutor sees "tutors"
-- notes only for a learner they are currently matched with (with current
-- checks and two-step login, inside private.is_tutor_of). The admin check is
-- wrapped in (select ...) so it runs once per query (app speed rule).
drop policy if exists "front desk and matched tutors read learner notes" on public.learner_notes; -- removes the old rule (so this file can run twice)
create policy "front desk and matched tutors read learner notes" on public.learner_notes -- reading notes
  for select to authenticated using ( -- a row can be read when:
    (select private.is_front_desk()) -- the reader is a front-desk admin,
    or (seen_by = 'tutors' and student_id is not null and private.is_tutor_of(student_id)) -- or it is a tutors note about a learner they tutor now
  ); -- end of the rule

-- Adds a note. Give either a student record, or an enquiry and which learner
-- on it. Front-desk admins may add either kind of note anywhere. A tutor may
-- add a "tutors" note for a learner they tutor now. A note added to an
-- enquiry learner who already has a profile goes straight onto the profile.
create or replace function public.learner_note_add(p_student uuid, p_enquiry uuid, p_learner smallint, p_seen_by text, p_body text) -- the learner (or enquiry and learner), who sees it, and the words
returns uuid language plpgsql security definer -- gives back the new note's id; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
declare
  v_body text := btrim(coalesce(p_body, '')); -- the words, tidied
  v_student uuid := p_student; -- the student record the note goes on (if any)
  v_id uuid; -- the new note's id
begin
  if v_body = '' or char_length(v_body) > 4000 then -- empty or too long
    raise exception 'Please write a note of up to 4,000 characters.' using errcode = '22023'; -- says so
  end if; -- end of the words check
  if p_seen_by is null or p_seen_by not in ('admins', 'tutors') then -- not one of the two choices
    raise exception 'Choose who can see the note: admins only, or tutors and admins.' using errcode = '22023'; -- explains
  end if; -- end of the choice check
  if (p_student is null) = (p_enquiry is null) then -- neither, or both, given
    raise exception 'Choose the learner the note is about.' using errcode = '22023'; -- asks for one
  end if; -- end of the learner check

  if p_enquiry is not null then -- a note on an enquiry:
    if not private.is_front_desk() then -- only front-desk admins see enquiries
      raise exception 'Only the owner, Operations and Support admins can add notes to an enquiry.' using errcode = '42501'; -- refuses
    end if; -- end of the access check
    if not exists ( -- the enquiry does not have that learner
      select 1 from public.tutoring_enquiries e
      where e.id = p_enquiry and p_learner is not null and p_learner >= 0 and p_learner < jsonb_array_length(e.learners)
    ) then -- (end of the check)
      raise exception 'That enquiry or learner was not found.' using errcode = '02000'; -- says so
    end if; -- end of the enquiry check
    select l.student_id into v_student -- the learner's student record, if they are connected to one
    from public.tutoring_enquiry_learners l where l.enquiry_id = p_enquiry and l.learner_index = p_learner; -- (one row at most)
    insert into public.learner_notes (student_id, enquiry_id, from_enquiry_id, learner_index, seen_by, body, written_by) -- saves the note:
    values ( -- with:
      v_student, -- on the profile if connected,
      case when v_student is null then p_enquiry end, -- otherwise on the enquiry,
      p_enquiry, p_learner, -- remembering where it was written,
      p_seen_by, v_body, (select auth.uid()) -- who sees it, the words, and who wrote it
    ) returning id into v_id; -- keeps the id
    return v_id; -- gives it back
  end if; -- end of the enquiry note

  -- A note on a learner's profile.
  if not (private.is_front_desk() or (p_seen_by = 'tutors' and private.is_tutor_of(v_student))) then -- not a front-desk admin, and not their tutor writing a tutors note
    raise exception 'Only CLG admins, or the learner''s current tutor (for notes tutors can see), can add learner notes.' using errcode = '42501'; -- refuses
  end if; -- end of the access check
  if not exists (select 1 from public.students s where s.id = v_student) then -- no such learner
    raise exception 'That learner was not found.' using errcode = '02000'; -- says so
  end if; -- end of the learner check
  insert into public.learner_notes (student_id, seen_by, body, written_by) -- saves the note
  values (v_student, p_seen_by, v_body, (select auth.uid())) -- on the learner, with who sees it, the words and the writer
  returning id into v_id; -- keeps the id
  return v_id; -- gives it back
end;
$$;
revoke execute on function public.learner_note_add(uuid, uuid, smallint, text, text) from public, anon; -- not for people who are not signed in
grant execute on function public.learner_note_add(uuid, uuid, smallint, text, text) to authenticated; -- signed-in people (the function checks who)

-- Removes a note: front-desk admins, or the person who wrote it while they
-- can still read it.
create or replace function public.learner_note_remove(p_id uuid) -- which note
returns void language plpgsql security definer -- gives nothing back; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
begin
  delete from public.learner_notes n -- removes the note
  where n.id = p_id -- this one,
    and (private.is_front_desk() -- when the person is a front-desk admin,
         or (n.written_by = (select auth.uid()) and n.student_id is not null and private.is_tutor_of(n.student_id))); -- or wrote it and still tutors the learner
  if not found then -- nothing removed
    raise exception 'That note was not found, or you cannot remove it.' using errcode = '42501'; -- says so
  end if; -- end of the check
end;
$$;
revoke execute on function public.learner_note_remove(uuid) from public, anon; -- not for people who are not signed in
grant execute on function public.learner_note_remove(uuid) to authenticated; -- signed-in people (the function checks who)

-- Moves an enquiry learner's notes when the learner is connected to a
-- student record (p_student given), or back onto the enquiry when they are
-- disconnected (p_student empty). Used by the tutoring_enquiries module, so
-- that module never writes this table itself.
create or replace function private.learner_notes_follow_link(p_enquiry uuid, p_learner smallint, p_student uuid) -- the enquiry, the learner on it, and the student record (or nothing)
returns void language plpgsql security definer -- gives nothing back; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
begin
  if p_student is not null then -- connecting:
    update public.learner_notes n set student_id = p_student, enquiry_id = null -- the notes move onto the student record,
    where n.from_enquiry_id = p_enquiry and n.learner_index = p_learner; -- every note written about this learner on this enquiry
  else -- disconnecting:
    update public.learner_notes n set enquiry_id = p_enquiry, student_id = null -- the notes go back onto the enquiry,
    where n.from_enquiry_id = p_enquiry and n.learner_index = p_learner -- the notes written on this enquiry about this learner
      and exists (select 1 from public.tutoring_enquiries e where e.id = p_enquiry); -- (only while the enquiry still exists)
  end if; -- end of the choice
end;
$$;
revoke all on function private.learner_notes_follow_link(uuid, smallint, uuid) from public; -- for the database's own use only

-- Checks new and changed notes for concerning words, like other notes.
do $$ -- a small block of code
begin -- starts the block
  if to_regprocedure('private.scan_watch_words()') is null then return; end if; -- the check is not installed: nothing to do
  drop trigger if exists watch_words_scan on public.learner_notes; -- removes the old check (so this file can run twice)
  create trigger watch_words_scan after insert or update of body on public.learner_notes -- after a new note or a changed note,
    for each row execute function private.scan_watch_words('body'); -- checks its words
end; -- ends the block
$$; -- end of the code

-- ===========================================================================
-- Part 2: enquiries connect to profiles (module: tutoring_enquiries)
-- ===========================================================================

-- Which profile an enquiry connected to, and whether to stop connecting by itself.
alter table public.tutoring_enquiries add column if not exists account_id uuid references public.accounts (id) on delete set null; -- the family or learner profile it connected to
alter table public.tutoring_enquiries add column if not exists linked_at timestamptz; -- when it connected
alter table public.tutoring_enquiries add column if not exists linked_by uuid references public.accounts (id) on delete set null; -- the admin who connected it (empty when the app did it by itself)
alter table public.tutoring_enquiries add column if not exists auto_link_off boolean not null default false; -- an admin disconnected it, so the app does not connect it again by itself
create index if not exists tutoring_enquiries_account on public.tutoring_enquiries (account_id) where account_id is not null; -- quick: the enquiries of one profile
create index if not exists tutoring_enquiries_unlinked_email on public.tutoring_enquiries (email) where account_id is null; -- quick: open enquiries waiting for a profile with this email
create index if not exists tutoring_enquiries_linker on public.tutoring_enquiries (linked_by) where linked_by is not null; -- quick clean-up when an admin account is removed

-- Which student record each learner on an enquiry became.
create table if not exists public.tutoring_enquiry_learners ( -- one row per connected learner
  enquiry_id uuid not null references public.tutoring_enquiries (id) on delete cascade, -- the enquiry
  learner_index smallint not null check (learner_index between 0 and 3), -- which learner on it (0 is the first)
  student_id uuid not null references public.students (id) on delete cascade, -- their student record
  linked_at timestamptz not null default now(), -- when they connected
  primary key (enquiry_id, learner_index), -- one student record per learner
  unique (enquiry_id, student_id) -- and each student record once per enquiry
); -- end of tutoring_enquiry_learners
create index if not exists tutoring_enquiry_learners_student on public.tutoring_enquiry_learners (student_id); -- quick: the enquiry a student came from
alter table public.tutoring_enquiry_learners enable row level security; -- turns on access rules
revoke all on public.tutoring_enquiry_learners from anon; -- people who are not signed in get nothing
revoke insert, update, delete, truncate on public.tutoring_enquiry_learners from authenticated; -- changes only go through the functions below
grant select on public.tutoring_enquiry_learners to authenticated; -- signed-in people may read, but only the rows the rule below allows
drop trigger if exists audit on public.tutoring_enquiry_learners; -- removes the old trigger (so this file can run twice)
create trigger audit after insert or update or delete on public.tutoring_enquiry_learners -- logs each change
  for each row execute function private.audit_change(); -- using the shared change log
drop policy if exists "front desk sees enquiry learners" on public.tutoring_enquiry_learners; -- removes the old rule (so this file can run twice)
create policy "front desk sees enquiry learners" on public.tutoring_enquiry_learners -- reading the connections
  for select to authenticated using ((select private.is_front_desk())); -- front-desk admins only (checked once per query)

-- The account's confirmed email, when the account is a family (parent) or a
-- learner with their own student record. Empty otherwise (staff only, or
-- email not confirmed yet).
create or replace function private.family_profile_email(p_account uuid) -- the account
returns text language sql stable security definer -- gives back the email (or nothing); runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the lookup
  select lower(u.email) -- the email in lower case (enquiry emails are kept in lower case)
  from auth.users u -- from the sign-in accounts
  where u.id = p_account and u.email_confirmed_at is not null -- this account, with its email confirmed,
    and (exists (select 1 from public.parent_profiles p where p.account_id = u.id) -- and it is a family profile,
         or exists (select 1 from public.students s where s.account_id = u.id)) -- or a learner's own profile
$$; -- end of the function
revoke all on function private.family_profile_email(uuid) from public; -- for the database's own use only

-- The students an account looks after: their children, or themselves.
create or replace function private.family_profile_students(p_account uuid) -- the account
returns setof uuid language sql stable security definer -- gives back student ids; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the lookup
  select psl.student_id from public.parent_student_links psl where psl.parent_id = p_account -- their children,
  union -- and
  select s.id from public.students s where s.account_id = p_account -- themselves, if they are a learner
$$; -- end of the function
revoke all on function private.family_profile_students(uuid) from public; -- for the database's own use only

-- Connects each learner on an enquiry to the profile's child (or learner)
-- with the same first name, when exactly one fits. Learners already
-- connected are left alone. Moves their notes across too.
create or replace function private.tutoring_enquiry_match_learners(p_enquiry uuid) -- the enquiry
returns void language plpgsql security definer -- gives nothing back; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
declare
  v_account uuid; -- the profile the enquiry connected to
  r record; -- one learner on the enquiry
  v_found uuid[]; -- the student records that fit
begin
  select e.account_id into v_account from public.tutoring_enquiries e where e.id = p_enquiry; -- reads the profile
  if v_account is null then return; end if; -- not connected: nothing to do
  for r in -- for each learner not yet connected:
    select (l.ord - 1)::smallint as idx, lower(btrim(l.value ->> 'first_name')) as first_name -- their place on the enquiry and first name
    from public.tutoring_enquiries e -- from the enquiry
    cross join lateral jsonb_array_elements(e.learners) with ordinality as l (value, ord) -- each learner on it
    where e.id = p_enquiry -- this enquiry,
      and not exists (select 1 from public.tutoring_enquiry_learners x where x.enquiry_id = e.id and x.learner_index = l.ord - 1) -- not yet connected
  loop -- (each learner)
    select array_agg(s.id) into v_found -- the profile's students
    from public.students s -- from the students
    where s.id in (select private.family_profile_students(v_account)) -- that this profile looks after,
      and lower(split_part(btrim(s.full_name), ' ', 1)) = r.first_name -- whose first name matches,
      and not exists (select 1 from public.tutoring_enquiry_learners x where x.enquiry_id = p_enquiry and x.student_id = s.id); -- and who is not already another learner on this enquiry
    if cardinality(v_found) = 1 then -- exactly one fits:
      insert into public.tutoring_enquiry_learners (enquiry_id, learner_index, student_id) values (p_enquiry, r.idx, v_found[1]); -- connects them,
      perform private.learner_notes_follow_link(p_enquiry, r.idx, v_found[1]); -- and moves their notes onto the student record
    end if; -- (none, or more than one: an admin chooses by hand)
  end loop; -- next learner
end;
$$;
revoke all on function private.tutoring_enquiry_match_learners(uuid) from public; -- for the database's own use only

-- Connects an enquiry to a profile: sets the status to "Has a profile",
-- keeps the first contacted time, connects the learners, and folds away any
-- separate new-profile follow-up for that profile (the enquiry carries it).
create or replace function private.tutoring_enquiry_connect_to(p_enquiry uuid, p_account uuid, p_by uuid) -- the enquiry, the profile, and the admin (or nothing when automatic)
returns void language plpgsql security definer -- gives nothing back; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
declare
  v_follow record; -- the separate follow-up for this profile, if any
begin
  select f.status, f.contacted_at into v_follow from public.profile_follow_ups f where f.account_id = p_account; -- reads it
  update public.tutoring_enquiries e set -- connects the enquiry:
    account_id = p_account, -- to the profile,
    status = 'joined', -- now "Has a profile",
    contacted_at = least(e.contacted_at, v_follow.contacted_at), -- keeping the earliest contact time (if any),
    linked_at = now(), linked_by = p_by, auto_link_off = false, -- when, and by whom,
    reviewed_by = coalesce(p_by, e.reviewed_by), updated_at = now() -- and the change (the keeping period starts again)
  where e.id = p_enquiry; -- only this enquiry
  delete from public.profile_follow_ups f where f.account_id = p_account; -- the enquiry now carries the follow-up for this profile
  perform private.tutoring_enquiry_match_learners(p_enquiry); -- connects the learners
end;
$$;
revoke all on function private.tutoring_enquiry_connect_to(uuid, uuid, uuid) from public; -- for the database's own use only

-- ===========================================================================
-- Part 3: new profile follow-ups (module: tutoring_enquiries)
-- ===========================================================================

-- A family or learner who created a profile with no interest form.
create table if not exists public.profile_follow_ups ( -- one row per new profile to contact
  account_id uuid primary key references public.accounts (id) on delete cascade, -- the profile
  created_at timestamptz not null default now(), -- when they confirmed their email
  updated_at timestamptz not null default now(), -- when it last changed
  status text not null default 'new' check (status in ('new', 'contacted', 'closed')), -- new, contacted or closed
  contacted_at timestamptz, -- when an admin first marked it contacted
  reviewed_by uuid references public.accounts (id) on delete set null -- the admin who last changed it
); -- end of profile_follow_ups
create index if not exists profile_follow_ups_queue on public.profile_follow_ups (status, created_at desc); -- quick queue: by status, newest first
create index if not exists profile_follow_ups_reviewer on public.profile_follow_ups (reviewed_by) where reviewed_by is not null; -- quick clean-up when an admin account is removed
alter table public.profile_follow_ups enable row level security; -- turns on access rules
revoke all on public.profile_follow_ups from anon; -- people who are not signed in get nothing
revoke insert, update, delete, truncate on public.profile_follow_ups from authenticated; -- changes only go through the functions below
grant select on public.profile_follow_ups to authenticated; -- signed-in people may read, but only the rows the rule below allows
drop trigger if exists audit on public.profile_follow_ups; -- removes the old trigger (so this file can run twice)
create trigger audit after insert or update or delete on public.profile_follow_ups -- logs each change
  for each row execute function private.audit_change(); -- using the shared change log
drop policy if exists "front desk sees profile follow-ups" on public.profile_follow_ups; -- removes the old rule (so this file can run twice)
create policy "front desk sees profile follow-ups" on public.profile_follow_ups -- reading follow-ups
  for select to authenticated using ((select private.is_front_desk())); -- front-desk admins only (checked once per query)

-- One welcome email per new family or learner profile (Carla, 30 Dec 2026),
-- sent 5 minutes after they confirm their email, so it arrives after the
-- confirmation has finished rather than at the same moment.
create table if not exists public.welcome_emails ( -- one row per welcome email
  account_id uuid primary key references public.accounts (id) on delete cascade, -- who it goes to
  due_at timestamptz not null default now() + interval '5 minutes', -- when it may be sent (5 minutes after they confirm)
  email_id uuid, -- the id given to the email when it was sent
  emailed_at timestamptz -- when it was sent (empty while waiting)
); -- end of welcome_emails
create index if not exists welcome_emails_waiting on public.welcome_emails (due_at) where emailed_at is null; -- quick: the emails still to send
alter table public.welcome_emails enable row level security; -- turns on access rules (no rule is added, so only the database and the email sender use it)
revoke all on public.welcome_emails from anon, authenticated; -- nobody reads or writes it directly

-- ===========================================================================
-- Automatic connecting
-- ===========================================================================

-- When a family or learner confirms their email: connects every open enquiry
-- sent from that email (unless an admin disconnected it), or, when there is
-- none, adds a new-profile follow-up and tells the owner and Operations
-- admins. Only profiles people made themselves count: staff who invited or
-- set up a family already know about them.
create or replace function private.tutoring_enquiries_on_confirm() -- runs as a trigger on the sign-in accounts
returns trigger language plpgsql security definer -- gives back the row; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
declare
  v_email text; -- the profile's confirmed email
  v_enquiry uuid; -- one enquiry from that email
  v_found boolean := false; -- whether any enquiry connected
begin
  if new.email_confirmed_at is null or (tg_op = 'UPDATE' and old.email_confirmed_at is not null) then return new; end if; -- only the moment the email is first confirmed
  if coalesce(new.raw_user_meta_data ->> 'signup_as', '') not in ('parent', 'learner') then return new; end if; -- only people who signed up themselves as a family or learner
  v_email := private.family_profile_email(new.id); -- the confirmed email of the family or learner profile
  if v_email is null then return new; end if; -- not a family or learner profile (yet): nothing to do
  for v_enquiry in -- for each open enquiry from that email:
    select e.id from public.tutoring_enquiries e -- the enquiries
    where e.email = v_email and e.account_id is null and e.status <> 'closed' and not e.auto_link_off -- from this email, not connected, not closed, and not disconnected by an admin
  loop -- (each enquiry)
    perform private.tutoring_enquiry_connect_to(v_enquiry, new.id, null); -- connects it (by itself)
    v_found := true; -- remembers one connected
  end loop; -- next enquiry
  insert into public.welcome_emails (account_id) values (new.id) on conflict (account_id) do nothing; -- queues one welcome email, sent about 5 minutes from now (Carla, 30 Dec 2026)
  if not v_found then -- no enquiry: a new profile to follow up
    insert into public.profile_follow_ups (account_id) values (new.id) on conflict (account_id) do nothing; -- adds it to the list (once)
    perform private.notify_admins( -- tells the owner and Operations admins (no names or details):
      'New family profile', -- the heading,
      'Someone created a profile without sending an interest form first. Open Admin, then Tutoring enquiries, to contact them.' -- and the message.
    ); -- end of the notice
  end if; -- end of the follow-up
  return new; -- the account is saved as it is
exception when others then -- if anything above went wrong:
  raise warning 'Connecting tutoring enquiries skipped: %', sqlerrm; -- notes it in the database log
  return new; -- and lets the person's sign-up go ahead anyway
end;
$$;
revoke all on function private.tutoring_enquiries_on_confirm() from public; -- for the database's own use only
drop trigger if exists tutoring_enquiries_on_confirm on auth.users; -- removes the old trigger (so this file can run twice)
create trigger tutoring_enquiries_on_confirm after insert or update of email_confirmed_at on auth.users -- when an account is made, or its email is confirmed,
  for each row execute function private.tutoring_enquiries_on_confirm(); -- connects enquiries or adds a follow-up

-- When a child is added to a family (or a learner's own record is made),
-- connects any learner on that family's enquiries with the same first name.
create or replace function private.tutoring_enquiries_on_new_student() -- runs as a trigger on parent links and students
returns trigger language plpgsql security definer -- gives back the row; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
declare
  v_account uuid; -- the profile: the parent, or the learner themselves
  v_enquiry uuid; -- one of that profile's enquiries
begin
  v_account := coalesce(to_jsonb(new) ->> 'parent_id', to_jsonb(new) ->> 'account_id')::uuid; -- the parent (on a parent link), or the learner's own login (on a student)
  if v_account is null then return new; end if; -- a student with no login of their own: the parent link does this
  for v_enquiry in select e.id from public.tutoring_enquiries e where e.account_id = v_account loop -- for each enquiry connected to the profile
    perform private.tutoring_enquiry_match_learners(v_enquiry); -- connects any learner that now fits
  end loop; -- next enquiry
  return new; -- the row is saved as it is
exception when others then -- if anything above went wrong:
  raise warning 'Connecting enquiry learners skipped: %', sqlerrm; -- notes it in the database log
  return new; -- and lets the child be added anyway
end;
$$;
revoke all on function private.tutoring_enquiries_on_new_student() from public; -- for the database's own use only
drop trigger if exists tutoring_enquiries_new_child on public.parent_student_links; -- removes the old trigger (so this file can run twice)
create trigger tutoring_enquiries_new_child after insert on public.parent_student_links -- when a child is linked to a parent,
  for each row execute function private.tutoring_enquiries_on_new_student(); -- connects matching enquiry learners
drop trigger if exists tutoring_enquiries_new_learner on public.students; -- removes the old trigger (so this file can run twice)
create trigger tutoring_enquiries_new_learner after insert or update of account_id on public.students -- when a learner's own record is made or gets a login,
  for each row when (new.account_id is not null) execute function private.tutoring_enquiries_on_new_student(); -- connects matching enquiry learners

-- ===========================================================================
-- Front-desk admin tools
-- ===========================================================================

-- The front-desk check, with the same plain message everywhere below.
create or replace function private.require_front_desk() -- no inputs
returns void language plpgsql stable security definer -- gives nothing back; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
begin
  if not private.is_front_desk() then -- not the owner, an Operations admin or a Support admin (with two-step login)
    raise exception 'Only the owner, Operations and Support admins can do this.' using errcode = '42501'; -- refuses
  end if; -- end of the check
end;
$$;
revoke all on function private.require_front_desk() from public; -- for the database's own use only

-- Saves an enquiry's status. "Has a profile" is set by connecting a profile,
-- so it cannot be chosen by hand; a connected enquiry can still be closed.
-- The first time it is marked contacted (or further), the time is kept.
-- This replaces the older save with notes (the notes are now learner notes).
drop function if exists public.tutoring_enquiry_save(uuid, text, text); -- removes the older save with one notes box
create or replace function public.tutoring_enquiry_save(p_id uuid, p_status text) -- which enquiry, and its new status
returns void language plpgsql security definer -- gives nothing back; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
declare
  v_account uuid; -- the profile it is connected to (if any)
begin
  perform private.require_front_desk(); -- front-desk admins only
  select e.account_id into v_account from public.tutoring_enquiries e where e.id = p_id; -- reads the connection
  if not found then -- no such enquiry
    raise exception 'That enquiry was not found. It may have been deleted at the end of its keeping period.' using errcode = '02000'; -- says so
  end if; -- end of the found check
  if p_status is null or p_status not in ('new', 'contacted', 'joined', 'closed') then -- not one of the statuses
    raise exception 'Choose New, Contacted or Closed.' using errcode = '22023'; -- explains
  end if; -- end of the status check
  if p_status = 'joined' and v_account is null then -- "Has a profile" with no profile
    raise exception 'Connect their profile first. The status then changes to Has a profile by itself.' using errcode = '22023'; -- explains
  end if; -- end of the profile check
  if p_status in ('new', 'contacted') and v_account is not null then -- going back to New or Contacted while connected
    raise exception 'This enquiry has a profile. Disconnect the profile first, or choose Closed.' using errcode = '22023'; -- explains
  end if; -- end of the connected check
  update public.tutoring_enquiries e set -- saves the change:
    status = p_status, -- the status,
    contacted_at = case when p_status <> 'new' then coalesce(e.contacted_at, now()) else e.contacted_at end, -- when first contacted (kept once set),
    reviewed_by = (select auth.uid()), -- who changed it,
    updated_at = now() -- and when (the keeping period starts again)
  where e.id = p_id; -- only this enquiry
end;
$$;
revoke execute on function public.tutoring_enquiry_save(uuid, text) from public, anon; -- not for people who are not signed in
grant execute on function public.tutoring_enquiry_save(uuid, text) to authenticated; -- signed-in people (the function checks for a front-desk admin)

-- Connects an enquiry to the family or learner profile with this email (the
-- email must be confirmed). Used when the family signed up with a different
-- email, or already had a profile before they sent the form.
create or replace function public.tutoring_enquiry_connect(p_id uuid, p_email text) -- which enquiry, and the profile's email
returns void language plpgsql security definer -- gives nothing back; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
declare
  v_email text := lower(btrim(coalesce(p_email, ''))); -- the email, tidied
  v_account uuid; -- the profile found
begin
  perform private.require_front_desk(); -- front-desk admins only
  if not exists (select 1 from public.tutoring_enquiries e where e.id = p_id) then -- no such enquiry
    raise exception 'That enquiry was not found. It may have been deleted at the end of its keeping period.' using errcode = '02000'; -- says so
  end if; -- end of the found check
  select u.id into v_account from auth.users u -- finds the account
  where lower(u.email) = v_email and private.family_profile_email(u.id) is not null; -- with this email, confirmed, that is a family or learner profile
  if v_account is null then -- none
    raise exception 'No family or learner profile with a confirmed email matches that address.' using errcode = '02000'; -- says so
  end if; -- end of the profile check
  delete from public.tutoring_enquiry_learners l where l.enquiry_id = p_id; -- clears any earlier learner connections (their notes move back first, below)
  perform private.learner_notes_follow_link(p_id, i::smallint, null) from generate_series(0, 3) i; -- moves any connected notes back onto the enquiry
  perform private.tutoring_enquiry_connect_to(p_id, v_account, (select auth.uid())); -- connects it, by this admin
end;
$$;
revoke execute on function public.tutoring_enquiry_connect(uuid, text) from public, anon; -- not for people who are not signed in
grant execute on function public.tutoring_enquiry_connect(uuid, text) to authenticated; -- signed-in people (the function checks for a front-desk admin)

-- Disconnects an enquiry from its profile (for example, the app connected
-- the wrong one). Notes go back onto the enquiry, the status goes back to
-- Contacted (or New), and the app stops connecting it by itself.
create or replace function public.tutoring_enquiry_disconnect(p_id uuid) -- which enquiry
returns void language plpgsql security definer -- gives nothing back; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
begin
  perform private.require_front_desk(); -- front-desk admins only
  perform private.learner_notes_follow_link(p_id, i::smallint, null) from generate_series(0, 3) i; -- moves the notes back onto the enquiry
  delete from public.tutoring_enquiry_learners l where l.enquiry_id = p_id; -- clears the learner connections
  update public.tutoring_enquiries e set -- disconnects the enquiry:
    account_id = null, linked_at = null, linked_by = null, auto_link_off = true, -- no profile, and no connecting by itself again,
    status = case when e.status = 'closed' then 'closed' when e.contacted_at is not null then 'contacted' else 'new' end, -- back to where it was up to,
    reviewed_by = (select auth.uid()), updated_at = now() -- who changed it, and when
  where e.id = p_id; -- only this enquiry
  if not found then -- no such enquiry
    raise exception 'That enquiry was not found. It may have been deleted at the end of its keeping period.' using errcode = '02000'; -- says so
  end if; -- end of the found check
end;
$$;
revoke execute on function public.tutoring_enquiry_disconnect(uuid) from public, anon; -- not for people who are not signed in
grant execute on function public.tutoring_enquiry_disconnect(uuid) to authenticated; -- signed-in people (the function checks for a front-desk admin)

-- Connects one learner on a connected enquiry to one of the profile's
-- children (or the learner themselves), or disconnects them (p_student empty).
create or replace function public.tutoring_enquiry_connect_learner(p_id uuid, p_learner smallint, p_student uuid) -- the enquiry, which learner, and the student record (or nothing)
returns void language plpgsql security definer -- gives nothing back; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
declare
  v_account uuid; -- the enquiry's profile
begin
  perform private.require_front_desk(); -- front-desk admins only
  select e.account_id into v_account from public.tutoring_enquiries e -- reads the profile
  where e.id = p_id and p_learner >= 0 and p_learner < jsonb_array_length(e.learners); -- (only if the enquiry has that learner)
  if v_account is null then -- no such enquiry or learner, or no profile
    raise exception 'Connect the enquiry to a profile first.' using errcode = '22023'; -- explains
  end if; -- end of the check
  if p_student is not null and p_student not in (select private.family_profile_students(v_account)) then -- the student is not in that profile
    raise exception 'Choose one of the learners in the connected profile.' using errcode = '22023'; -- explains
  end if; -- end of the student check
  perform private.learner_notes_follow_link(p_id, p_learner, null); -- moves this learner's notes back first
  delete from public.tutoring_enquiry_learners l where l.enquiry_id = p_id and (l.learner_index = p_learner or l.student_id = p_student); -- clears this learner's connection (and that student's other place on this enquiry)
  if p_student is not null then -- connecting:
    insert into public.tutoring_enquiry_learners (enquiry_id, learner_index, student_id) values (p_id, p_learner, p_student); -- connects them,
    perform private.learner_notes_follow_link(p_id, p_learner, p_student); -- and moves their notes onto the student record
  end if; -- end of the connection
  update public.tutoring_enquiries e set reviewed_by = (select auth.uid()), updated_at = now() where e.id = p_id; -- records who changed it, and when
end;
$$;
revoke execute on function public.tutoring_enquiry_connect_learner(uuid, smallint, uuid) from public, anon; -- not for people who are not signed in
grant execute on function public.tutoring_enquiry_connect_learner(uuid, smallint, uuid) to authenticated; -- signed-in people (the function checks for a front-desk admin)

-- Where each of a list of students is up to in matching, the least far along
-- of their subjects: no subjects, needs a tutor, waitlist, offer waiting,
-- assigned, or active. Reads the same stages as the Matching page.
create or replace function private.student_stages(p_students uuid[]) -- the students
returns table (student_id uuid, stage text) -- each student and their stage
language sql stable security definer -- reads only; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
  select s.id, coalesce(( -- each student, and their stage:
    select r.stage from private.matching_rows() r -- from the Matching stages
    where r.student_id = s.id -- of this student's subjects,
    order by array_position(array['needs_tutor', 'waitlist', 'tutor_to_confirm', 'assigned', 'active'], r.stage) -- least far along first
    limit 1 -- (just that one)
  ), 'no_subjects') -- or "no subjects yet"
  from public.students s where s.id = any (p_students) -- for the students asked about
$$; -- end of the function
revoke all on function private.student_stages(uuid[]) from public; -- for the database's own use only

-- One enquiry's profile details for the enquiry page: the connected profile
-- (or one that has the same email, to suggest), its learners and their
-- stages, and which learner on the enquiry each one is.
create or replace function public.tutoring_enquiry_profile(p_id uuid) -- which enquiry
returns jsonb language plpgsql stable security definer -- gives back the details; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
declare
  v_enq record; -- the enquiry
  v_suggest uuid; -- a profile with the same email, when not connected
  v_students uuid[]; -- the connected profile's students
begin
  perform private.require_front_desk(); -- front-desk admins only
  select e.id, e.email, e.account_id into v_enq from public.tutoring_enquiries e where e.id = p_id; -- reads the enquiry
  if not found then return null; end if; -- not found: nothing
  if v_enq.account_id is null then -- not connected:
    select u.id into v_suggest from auth.users u -- looks for a profile
    where lower(u.email) = v_enq.email and private.family_profile_email(u.id) is not null; -- with the same confirmed email
    return jsonb_build_object('account', null, 'suggest', (select jsonb_build_object('name', a.full_name, 'email', v_enq.email) from public.accounts a where a.id = v_suggest)); -- gives back the suggestion (or nothing)
  end if; -- end of the not-connected case
  v_students := array(select private.family_profile_students(v_enq.account_id)); -- the profile's students
  return jsonb_build_object( -- gives back:
    'account', (select jsonb_build_object('id', a.id, 'name', a.full_name, 'email', ap.email) from public.accounts a left join public.account_private ap on ap.account_id = a.id where a.id = v_enq.account_id), -- the profile's name and email,
    'students', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'name', s.full_name, 'year_level', s.year_level, 'stage', st.stage) order by s.full_name) -- each student, their year level and stage,
                 from public.students s join private.student_stages(v_students) st on st.student_id = s.id), '[]'::jsonb), -- (or none),
    'learners', coalesce((select jsonb_agg(jsonb_build_object('index', l.learner_index, 'student_id', l.student_id)) from public.tutoring_enquiry_learners l where l.enquiry_id = p_id), '[]'::jsonb) -- and which learner is which student.
  ); -- end of the details
end;
$$;
revoke execute on function public.tutoring_enquiry_profile(uuid) from public, anon; -- not for people who are not signed in
grant execute on function public.tutoring_enquiry_profile(uuid) to authenticated; -- signed-in people (the function checks for a front-desk admin)

-- The matching stage of each connected enquiry in a list (the least far
-- along of its learners), for the Status column. Enquiries with a profile
-- but no learners connected show "profile".
create or replace function public.tutoring_enquiry_stages(p_ids uuid[]) -- the enquiries on the page
returns table (enquiry_id uuid, stage text) -- each enquiry and its stage
language plpgsql stable security definer -- reads only; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
begin
  perform private.require_front_desk(); -- front-desk admins only
  return query -- gives back:
    with linked as ( -- the connected learners of these enquiries
      select l.enquiry_id, l.student_id from public.tutoring_enquiry_learners l where l.enquiry_id = any (p_ids) -- (only the enquiries asked about)
    ), stages as ( -- their stages, worked out once
      select * from private.student_stages(array(select student_id from linked)) -- for all of them together
    ) -- (end of the working lists)
    select e.id, coalesce(( -- each connected enquiry, and its stage:
      select st.stage from linked k join stages st on st.student_id = k.student_id -- its learners' stages,
      where k.enquiry_id = e.id -- for this enquiry,
      order by array_position(array['no_subjects', 'needs_tutor', 'waitlist', 'tutor_to_confirm', 'assigned', 'active'], st.stage) -- least far along first
      limit 1 -- (just that one)
    ), 'profile') -- or "has a profile" when no learner is connected yet
    from public.tutoring_enquiries e where e.id = any (p_ids) and e.account_id is not null; -- for the connected enquiries asked about
end;
$$;
revoke execute on function public.tutoring_enquiry_stages(uuid[]) from public, anon; -- not for people who are not signed in
grant execute on function public.tutoring_enquiry_stages(uuid[]) to authenticated; -- signed-in people (the function checks for a front-desk admin)

-- The new-profile follow-ups in the chosen statuses, with what the list
-- needs: name, when, the learners in words, and the stage.
create or replace function public.profile_follow_ups_list(p_statuses text[]) -- the statuses to show
returns table (account_id uuid, created_at timestamptz, full_name text, learners text, status text, stage text) -- one row per profile
language plpgsql stable security definer -- reads only; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
begin
  perform private.require_front_desk(); -- front-desk admins only
  return query -- gives back:
    with rows as ( -- the follow-ups asked for, newest first, at most 200
      select f.account_id, f.created_at, f.status, array(select private.family_profile_students(f.account_id)) as students -- each one and its students
      from public.profile_follow_ups f where f.status = any (p_statuses) order by f.created_at desc limit 200 -- (filtered and limited)
    ), stages as ( -- the students' stages, worked out once
      select * from private.student_stages(array(select unnest(r.students) from rows r)) -- for all of them together
    ) -- (end of the working lists)
    select r.account_id, r.created_at, a.full_name, -- the profile, when, and the name,
      (select string_agg(s.full_name || coalesce(' (' || s.year_level || ')', ''), ', ' order by s.full_name) from public.students s where s.id = any (r.students)), -- the learners and year levels in words,
      r.status, -- the status,
      (select st.stage from stages st where st.student_id = any (r.students) -- and the least far along stage of the learners
       order by array_position(array['no_subjects', 'needs_tutor', 'waitlist', 'tutor_to_confirm', 'assigned', 'active'], st.stage) limit 1) -- (or nothing when no learners yet)
    from rows r join public.accounts a on a.id = r.account_id -- with the names
    order by r.created_at desc; -- newest first
end;
$$;
revoke execute on function public.profile_follow_ups_list(text[]) from public, anon; -- not for people who are not signed in
grant execute on function public.profile_follow_ups_list(text[]) to authenticated; -- signed-in people (the function checks for a front-desk admin)

-- One new-profile follow-up in full: contact details, learners and stages.
create or replace function public.profile_follow_up_detail(p_account uuid) -- which profile
returns jsonb language plpgsql stable security definer -- gives back the details; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
declare
  v_students uuid[]; -- the profile's students
begin
  perform private.require_front_desk(); -- front-desk admins only
  if not exists (select 1 from public.profile_follow_ups f where f.account_id = p_account) then return null; end if; -- not on the list: nothing
  v_students := array(select private.family_profile_students(p_account)); -- the profile's students
  return ( -- gives back:
    select jsonb_build_object( -- one bundle:
      'account_id', f.account_id, 'created_at', f.created_at, 'status', f.status, 'contacted_at', f.contacted_at, -- the follow-up,
      'name', a.full_name, 'email', ap.email, 'phone', ap.phone, -- the name, email and phone,
      'kind', case when exists (select 1 from public.parent_profiles p where p.account_id = f.account_id) then 'family' else 'learner' end, -- a family or a learner,
      'students', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'name', s.full_name, 'year_level', s.year_level, 'stage', st.stage) order by s.full_name) -- each learner, year level and stage
                   from public.students s join private.student_stages(v_students) st on st.student_id = s.id), '[]'::jsonb) -- (or none)
    ) -- end of the bundle
    from public.profile_follow_ups f join public.accounts a on a.id = f.account_id -- from the follow-up and the profile,
    left join public.account_private ap on ap.account_id = f.account_id -- with the contact details,
    where f.account_id = p_account -- this one
  ); -- end of what is given back
end;
$$;
revoke execute on function public.profile_follow_up_detail(uuid) from public, anon; -- not for people who are not signed in
grant execute on function public.profile_follow_up_detail(uuid) to authenticated; -- signed-in people (the function checks for a front-desk admin)

-- Saves a new-profile follow-up's status (new, contacted or closed).
create or replace function public.profile_follow_up_save(p_account uuid, p_status text) -- which profile, and its new status
returns void language plpgsql security definer -- gives nothing back; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
begin
  perform private.require_front_desk(); -- front-desk admins only
  if p_status is null or p_status not in ('new', 'contacted', 'closed') then -- not one of the statuses
    raise exception 'Choose New, Contacted or Closed.' using errcode = '22023'; -- explains
  end if; -- end of the status check
  update public.profile_follow_ups f set -- saves the change:
    status = p_status, -- the status,
    contacted_at = case when p_status <> 'new' then coalesce(f.contacted_at, now()) else f.contacted_at end, -- when first contacted (kept once set),
    reviewed_by = (select auth.uid()), updated_at = now() -- who changed it, and when
  where f.account_id = p_account; -- only this one
  if not found then -- no such follow-up
    raise exception 'That profile is no longer on the follow-up list.' using errcode = '02000'; -- says so
  end if; -- end of the found check
end;
$$;
revoke execute on function public.profile_follow_up_save(uuid, text) from public, anon; -- not for people who are not signed in
grant execute on function public.profile_follow_up_save(uuid, text) to authenticated; -- signed-in people (the function checks for a front-desk admin)

-- ===========================================================================
-- Moving the old notes, and the nightly tidy-up
-- ===========================================================================

-- Moves notes saved in the old single "Private notes" box into admin-only
-- learner notes about the first learner, then removes the old box.
do $$ -- a small block of code
begin -- starts the block
  if exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'tutoring_enquiries' and column_name = 'admin_notes') then -- the old box is still there
    insert into public.learner_notes (enquiry_id, from_enquiry_id, learner_index, seen_by, body, written_by, written_at) -- copies each saved note:
    select e.id, e.id, 0, 'admins', left(e.admin_notes, 4000), e.reviewed_by, e.updated_at -- onto the first learner, admins only, keeping who and when
    from public.tutoring_enquiries e where nullif(btrim(e.admin_notes), '') is not null; -- (only enquiries with a note)
    alter table public.tutoring_enquiries drop column admin_notes; -- removes the old box
  end if; -- end of the check
end; -- ends the block
$$; -- end of the code

-- Nightly tidy-up: deletes enquiries 12 months after they last changed,
-- clears scrambled internet addresses after 30 days, and deletes contacted
-- or closed new-profile follow-ups 12 months after they last changed (new
-- ones stay until someone follows them up). Notes that moved onto a
-- learner's profile stay with the profile.
create or replace function private.tutoring_enquiries_tidy() -- no inputs
returns void language sql security definer -- gives nothing back; runs with the owner's rights
set search_path = '' -- only fully named tables, for safety
as $$ -- the changes
  delete from public.tutoring_enquiries e where e.updated_at < now() - interval '12 months'; -- enquiries untouched for 12 months
  update public.tutoring_enquiries e set ip_hash = null -- clears the scrambled address
  where e.ip_hash is not null and e.created_at < now() - interval '30 days'; -- once it is 30 days old (it is only needed for the daily limit)
  delete from public.profile_follow_ups f where f.status <> 'new' and f.updated_at < now() - interval '12 months'; -- followed-up profiles untouched for 12 months
  delete from public.welcome_emails w where w.due_at < now() - interval '30 days'; -- welcome email records once a month old (only needed to send it once)
$$; -- end of the function
revoke all on function private.tutoring_enquiries_tidy() from public; -- for the database's own use only

-- ===========================================================================
-- The welcome email (Carla, 30 Dec 2026)
-- ===========================================================================

-- Whether any welcome email is due (sent in the last 3 days at most).
create or replace function private.welcome_emails_waiting() -- no inputs
returns boolean language sql stable security definer -- yes or no; runs with the owner's rights
set search_path = '' -- only fully named tables, for safety
as $$ -- the check
  select exists ( -- any welcome email:
    select 1 from public.welcome_emails w -- each one
    where w.emailed_at is null and w.due_at <= now() and w.due_at > now() - interval '3 days' -- waiting, due, and not too old
  ) -- end of the check
$$; -- end of the function
revoke all on function private.welcome_emails_waiting() from public; -- used by the email sender only

-- The email sender collects due welcome emails and marks them sent. The
-- "we will contact you" line is left out when CLG has already contacted
-- them through their enquiry.
create or replace function public.welcome_emails_claim(p_limit integer default 50) -- up to this many emails
returns table (id uuid, email text, first_name text, subject text, body text, link text, button text, footer text) -- one email per new profile
language plpgsql security definer -- reads and marks the emails; runs with the owner's rights
set search_path = '' -- only fully named tables, for safety
as $$
begin
  return query -- gives back:
  with due as ( -- the emails to send:
    select w.account_id from public.welcome_emails w -- each one
    where w.emailed_at is null and w.due_at <= now() and w.due_at > now() - interval '3 days' -- waiting, due, and not too old
    order by w.due_at -- oldest first
    limit least(greatest(p_limit, 1), 100) -- at most the number asked for (1 to 100)
    for update skip locked -- so two senders never take the same one
  ), marked as ( -- marks them sent:
    update public.welcome_emails w set email_id = gen_random_uuid(), emailed_at = now() -- a new email id and the time
    from due where w.account_id = due.account_id -- (only the ones taken)
    returning w.email_id, w.account_id -- what the email needs
  ) -- end of the steps
  select m.email_id, -- the email's id,
    ap.email, -- who it goes to,
    private.first_name(a.full_name), -- their first name,
    'Welcome to CLG Tutoring'::text, -- the subject,
    'Thank you for creating your profile. We are glad you are here.' -- the message: thanks,
      || case when exists (select 1 from public.tutoring_enquiries e where e.account_id = m.account_id and e.contacted_at is not null) then '' -- (already contacted through their enquiry: no promise of contact)
              else E'\n\nA member of the CLG team will contact you, usually within two business days, to talk about what would help most.' end -- when CLG will be in touch,
      || E'\n\nWhile you wait, you can:\n- add each learner, with their year level, school and subjects\n- add their educational goal, such as more confidence in maths\n- tell us which days and times usually suit you' -- what they can do now,
      || E'\n\nIf you have already done this, there is nothing else you need to do for now.' -- that nothing else is needed,
      || E'\n\nIf you have a question, you can message us through the help chat in the app.' -- where to ask,
      || E'\n\nWarm regards,\nThe CLG Tutoring team', -- and the sign-off,
    '/dashboard'::text, -- the page the button opens,
    'Open my profile'::text, -- the button's words,
    'ABN 61 247 841 912. You received this email because you created a profile at app.clgtutoring.com.'::text -- and the small print (after "CLG Tutoring.")
  from marked m -- each email taken
  join public.account_private ap on ap.account_id = m.account_id -- their email
  join public.accounts a on a.id = m.account_id; -- their name
end;
$$;
revoke all on function public.welcome_emails_claim(integer) from public, anon, authenticated; -- the server only
grant execute on function public.welcome_emails_claim(integer) to service_role; -- the email sender

-- Puts welcome emails back if sending failed (only ones taken in the last hour).
create or replace function public.welcome_emails_release(p_ids uuid[]) -- the emails that failed
returns void language sql security definer -- gives nothing back; runs with the owner's rights
set search_path = '' -- only fully named tables, for safety
as $$ -- the change
  update public.welcome_emails set email_id = null, emailed_at = null -- marks them as not sent
  where email_id = any (p_ids) and emailed_at > now() - interval '1 hour' -- for these emails, taken in the last hour
$$; -- end of the function
revoke all on function public.welcome_emails_release(uuid[]) from public, anon, authenticated; -- the server only
grant execute on function public.welcome_emails_release(uuid[]) to service_role; -- the email sender

-- Wakes the email sender for welcome emails too. The shared check is
-- extended rather than copied, so changes other modules made to it stay.
do $$ -- a small block of code
declare -- working values:
  v_def text; -- the shared check's code
begin -- start
  if to_regprocedure('private.emails_waiting()') is null then return; end if; -- the shared check is not there: nothing to do
  v_def := replace(pg_catalog.pg_get_functiondef('private.emails_waiting()'::regprocedure), chr(13), ''); -- reads its current code (without Windows line endings)
  if strpos(v_def, 'private.welcome_emails_waiting()') = 0 then -- not added yet
    v_def := regexp_replace(v_def, '\s*\$function\$\s*$', E'\n  or private.welcome_emails_waiting()\n$function$\n'); -- adds "or a welcome email is waiting" at the end
    execute v_def; -- saves the new code
  end if; -- end of the check
end; -- finish
$$; -- end of the block
