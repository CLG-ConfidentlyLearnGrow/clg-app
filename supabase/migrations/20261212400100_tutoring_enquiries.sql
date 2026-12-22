-- Tutoring enquiries (module: tutoring_enquiries). Carla, 12 Dec 2026.
--
-- "Build three separate entry links into the app, replacing Typeform:
-- register tutoring interest (short form, no account), apply for a job,
-- and create a profile."
--
-- This file holds the first link: a short public "Register tutoring
-- interest" form that anyone can send without an account. Each enquiry
-- holds the contact person's details, a few details about each learner
-- (first name, year level, subjects, what help they want), how and when
-- they would like tutoring, and what they agreed to.
--
-- Only front-desk admins (owner, Operations and Support, with two-step
-- login) can see enquiries. They mark each one as contacted, joined (the
-- family created a profile) or closed, and keep private notes. Owner and
-- Operations admins also get an app notice for each new enquiry (no names
-- or details in the notice).
--
-- The public form never writes here directly: the app's server checks the
-- form (spam checks included) and saves it with the server's own key. The
-- save function cannot be called with the public key, so the spam checks
-- cannot be skipped.
--
-- Keeping records small (APP 11.2): an enquiry is deleted 12 months after
-- it last changed. The scrambled internet address used for the spam limit
-- is cleared after 30 days. A nightly job does both.
--
-- This module writes only its own tables (and adds notices through the
-- shared private.notify_admins function). See docs/features/tutoring-enquiries.md.
-- Safe to run more than once.

-- ---------------------------------------------------------------------------
-- The enquiries themselves.
-- ---------------------------------------------------------------------------
create table if not exists public.tutoring_enquiries ( -- one row per enquiry
  id uuid primary key default gen_random_uuid(), -- its id
  created_at timestamptz not null default now(), -- when it was sent
  updated_at timestamptz not null default now(), -- when it last changed (the keeping period counts from here)
  -- Who sent it.
  enquirer text not null check (enquirer in ('parent', 'learner')), -- a parent or carer, or the learner (aged 16 or over)
  first_name text not null check (char_length(btrim(first_name)) between 1 and 100), -- the contact person's first name
  last_name text not null check (char_length(btrim(last_name)) between 1 and 100), -- their last name
  email text not null check (email = lower(email) and email ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' and char_length(email) <= 254), -- their email, in lower case
  phone text not null check (char_length(phone) between 6 and 30), -- their phone number
  state text not null check (state in ('SA', 'NSW', 'VIC', 'QLD', 'WA', 'TAS', 'ACT', 'NT')), -- the state they live in
  suburb text not null check (char_length(btrim(suburb)) between 1 and 100), -- their suburb or town (for library sessions)
  -- The learners: a list of 1 to 4 {first_name, year_level, subjects, other_subjects, goals}.
  learners jsonb not null check (jsonb_typeof(learners) = 'array' and jsonb_array_length(learners) between 1 and 4), -- 1 to 4 learners
  -- How and when.
  delivery text not null check (delivery in ('online', 'library', 'either')), -- online, at a library, or either
  start_when text not null check (start_when in ('asap', 'term_1', 'later', 'not_sure')), -- as soon as possible, Term 1, later, or not sure
  interested_in text not null check (interested_in in ('weekly', 'termly', 'student_success', 'not_sure')), -- weekly, termly, Student Success Program, or not sure
  preferred_times text check (char_length(preferred_times) <= 500), -- days and times that suit (optional)
  message text check (char_length(message) <= 2000), -- anything else they want to tell CLG (optional)
  heard_from text check (char_length(heard_from) <= 200), -- how they heard about CLG (optional)
  source text check (source ~ '^[a-z0-9_-]{1,40}$'), -- which advert or post the link came from, e.g. "facebook" (optional)
  -- What they agreed to.
  declared boolean not null check (declared), -- they are the parent or carer of the learners, or the learner aged 16 or over
  marketing_ok boolean not null default false, -- whether they asked for CLG news and offers by email (opt-in, never ticked for them)
  privacy_version text not null check (char_length(privacy_version) <= 40), -- which version of the collection notice they saw
  -- Spam limits: a scrambled copy of their internet address (never the address itself), cleared after 30 days.
  ip_hash text check (ip_hash ~ '^[0-9a-f]{64}$'), -- (empty once cleared)
  -- Where it is up to, kept by admins.
  status text not null default 'new' check (status in ('new', 'contacted', 'joined', 'closed')), -- new, contacted, joined or closed
  contacted_at timestamptz, -- when an admin first marked it contacted
  admin_notes text check (char_length(admin_notes) <= 4000), -- private notes
  reviewed_by uuid references public.accounts (id) on delete set null -- the admin who last changed it
); -- end of tutoring_enquiries
create index if not exists tutoring_enquiries_queue on public.tutoring_enquiries (status, created_at desc); -- quick queue: by status, newest first
create index if not exists tutoring_enquiries_ip on public.tutoring_enquiries (ip_hash, created_at) where ip_hash is not null; -- quick spam limit check
create index if not exists tutoring_enquiries_reviewer on public.tutoring_enquiries (reviewed_by) where reviewed_by is not null; -- quick clean-up when an admin account is removed
alter table public.tutoring_enquiries enable row level security; -- turns on access rules
revoke all on public.tutoring_enquiries from anon; -- people who are not signed in get nothing
revoke insert, update, delete, truncate on public.tutoring_enquiries from authenticated; -- changes only go through the functions below

-- Every change to an enquiry is logged in the shared activity log.
drop trigger if exists audit on public.tutoring_enquiries; -- removes the old trigger (so this file can run twice)
create trigger audit after insert or update or delete on public.tutoring_enquiries -- logs each change
  for each row execute function private.audit_change(); -- using the shared change log

-- ---------------------------------------------------------------------------
-- Access rule: only front-desk admins (owner, Operations, Support), with
-- two-step login. The check is wrapped in (select ...) so it runs once per
-- query, not once per row (app speed rule).
-- ---------------------------------------------------------------------------
drop policy if exists "front desk sees tutoring enquiries" on public.tutoring_enquiries; -- removes the old rule (so this file can run twice)
create policy "front desk sees tutoring enquiries" on public.tutoring_enquiries -- reading enquiries
  for select to authenticated using ((select private.is_front_desk())); -- owner, Operations or Support admin (this also checks two-step login)

-- ---------------------------------------------------------------------------
-- Sending an enquiry (the app's server only).
-- ---------------------------------------------------------------------------
-- Takes the form's answers as one bundle (p) and the scrambled internet
-- address (p_ip_hash). Checks each learner and the spam limits, saves the
-- enquiry, tells the owner and Operations admins, and gives back its id.
create or replace function public.tutoring_enquiry_submit(p jsonb, p_ip_hash text) -- the answers and the scrambled address
returns uuid language plpgsql security definer -- gives back the new id; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
declare
  v_email text := lower(btrim(coalesce(p ->> 'email', ''))); -- their email, tidied
  v_ip text := nullif(btrim(coalesce(p_ip_hash, '')), ''); -- the scrambled address (or nothing)
  v_learner jsonb; -- one learner, while checking them
  v_learners jsonb := '[]'::jsonb; -- the tidied list of learners
  v_subjects text[]; -- one learner's subjects
  v_id uuid; -- the new enquiry's id
begin
  if jsonb_typeof(p) is distinct from 'object' then -- the answers are not a bundle
    raise exception 'Your enquiry did not come through. Please try again.' using errcode = '22023'; -- plain message
  end if; -- end of the bundle check
  if v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then -- the email does not look right
    raise exception 'Please enter a valid email address.' using errcode = '22023'; -- says so
  end if; -- end of the email check
  if coalesce((p ->> 'declared')::boolean, false) is false then -- the declaration was not ticked
    raise exception 'Please confirm you are the parent or carer, or the learner aged 16 or over.' using errcode = '22023'; -- asks for it
  end if; -- end of the declaration check
  if jsonb_typeof(p -> 'learners') is distinct from 'array' or jsonb_array_length(p -> 'learners') not between 1 and 4 then -- not 1 to 4 learners
    raise exception 'Please tell us about 1 to 4 learners.' using errcode = '22023'; -- says how many
  end if; -- end of the learner count check
  if p ->> 'enquirer' = 'learner' and jsonb_array_length(p -> 'learners') <> 1 then -- a learner writing for more than themselves
    raise exception 'Please tell us about yourself only. A parent or carer can register interest for other learners.' using errcode = '22023'; -- explains
  end if; -- end of the learner-only check

  for v_learner in select value from jsonb_array_elements(p -> 'learners') loop -- for each learner
    if char_length(btrim(coalesce(v_learner ->> 'first_name', ''))) not between 1 and 60 then -- no first name, or too long
      raise exception 'Please give each learner''s first name.' using errcode = '22023'; -- asks for it
    end if; -- end of the name check
    if not coalesce(private.is_year_level(v_learner ->> 'year_level'), false) then -- not one of CLG's year levels
      raise exception 'Please choose each learner''s year level.' using errcode = '22023'; -- asks for it
    end if; -- end of the year level check
    if jsonb_typeof(v_learner -> 'subjects') is distinct from 'array' then -- subjects are not a list
      raise exception 'Please choose at least one subject for each learner.' using errcode = '22023'; -- asks for them
    end if; -- end of the list check
    v_subjects := array(select jsonb_array_elements_text(v_learner -> 'subjects')); -- reads the subjects as a list
    if cardinality(v_subjects) = 0 or not v_subjects <@ array['maths', 'english', 'physics', 'engineering', 'other'] then -- none, or one CLG does not offer
      raise exception 'Please choose at least one subject for each learner.' using errcode = '22023'; -- asks for them
    end if; -- end of the subjects check
    if char_length(coalesce(v_learner ->> 'other_subjects', '')) > 200 or char_length(coalesce(v_learner ->> 'goals', '')) > 1000 then -- an answer is too long
      raise exception 'Please keep each learner''s answers shorter.' using errcode = '22023'; -- says so
    end if; -- end of the length check
    v_learners := v_learners || jsonb_build_array(jsonb_build_object( -- adds the tidied learner to the list:
      'first_name', btrim(v_learner ->> 'first_name'), -- their first name,
      'year_level', v_learner ->> 'year_level', -- their year level,
      'subjects', to_jsonb(v_subjects), -- their subjects,
      'other_subjects', nullif(btrim(coalesce(v_learner ->> 'other_subjects', '')), ''), -- other subjects (or nothing),
      'goals', nullif(btrim(coalesce(v_learner ->> 'goals', '')), '') -- what help they want (or nothing)
    )); -- (nothing else the form sent is kept)
  end loop; -- end of the learners

  -- Spam limits.
  if v_ip is not null and (select count(*) from public.tutoring_enquiries e where e.ip_hash = v_ip and e.created_at > now() - interval '1 day') >= 3 then -- 3 or more today from the same place
    raise exception 'Too many enquiries have come from your connection today. Please try again tomorrow, or call us.' using errcode = '23514'; -- says why
  end if; -- end of the per-connection limit
  if (select count(*) from public.tutoring_enquiries e where e.created_at > now() - interval '1 day') >= 200 then -- 200 or more today in total (a flood)
    raise exception 'We are receiving a lot of enquiries right now. Please try again tomorrow, or call us.' using errcode = '23514'; -- says why
  end if; -- end of the flood limit

  insert into public.tutoring_enquiries ( -- saves the enquiry
    enquirer, first_name, last_name, email, phone, state, suburb, learners, -- who sent it and the learners,
    delivery, start_when, interested_in, preferred_times, message, heard_from, source, -- how and when, and where they heard,
    declared, marketing_ok, privacy_version, ip_hash -- what they agreed to, and the spam limit address
  ) values ( -- with:
    p ->> 'enquirer', btrim(p ->> 'first_name'), btrim(p ->> 'last_name'), v_email, btrim(p ->> 'phone'), -- who they are,
    p ->> 'state', btrim(p ->> 'suburb'), v_learners, -- where they live and the tidied learners,
    p ->> 'delivery', p ->> 'start_when', p ->> 'interested_in', -- how, when and what,
    nullif(btrim(coalesce(p ->> 'preferred_times', '')), ''), nullif(btrim(coalesce(p ->> 'message', '')), ''), -- times and message (or nothing),
    nullif(btrim(coalesce(p ->> 'heard_from', '')), ''), nullif(lower(btrim(coalesce(p ->> 'source', ''))), ''), -- how they heard and the link's source (or nothing),
    true, coalesce((p ->> 'marketing_ok')::boolean, false), coalesce(p ->> 'privacy_version', 'unknown'), v_ip -- the declaration, news opt-in, notice version and scrambled address
  ) returning id into v_id; -- keeps the new id (the table's own checks refuse anything out of range)

  perform private.notify_admins( -- tells the owner and Operations admins (no names or details, only that one arrived):
    'New tutoring enquiry', -- the heading,
    'Someone has registered interest in tutoring. Open Admin, then Tutoring enquiries, to contact them.' -- and the message.
  ); -- end of the notice
  return v_id; -- gives back the new id
end;
$$;
revoke execute on function public.tutoring_enquiry_submit(jsonb, text) from public, anon, authenticated; -- not callable with the public key, so the app's spam checks cannot be skipped
grant execute on function public.tutoring_enquiry_submit(jsonb, text) to service_role; -- only the app's server

-- ---------------------------------------------------------------------------
-- Front-desk admins: move an enquiry along and keep notes.
-- ---------------------------------------------------------------------------
-- Sets the status (new, contacted, joined or closed) and the private notes.
-- The first time it is marked contacted (or further), the time is kept.
create or replace function public.tutoring_enquiry_save(p_id uuid, p_status text, p_notes text) -- which enquiry, its new status, and the notes
returns void language plpgsql security definer -- gives nothing back; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
begin
  if not private.is_front_desk() then -- not the owner, an Operations admin or a Support admin (with two-step login)
    raise exception 'Only the owner, Operations and Support admins can update tutoring enquiries.' using errcode = '42501'; -- refuses
  end if; -- end of the access check
  if p_status is null or p_status not in ('new', 'contacted', 'joined', 'closed') then -- not one of the statuses
    raise exception 'Choose New, Contacted, Joined or Closed.' using errcode = '22023'; -- explains
  end if; -- end of the status check
  if char_length(coalesce(p_notes, '')) > 4000 then -- the notes are too long
    raise exception 'Please keep the notes under 4,000 characters.' using errcode = '22023'; -- says so
  end if; -- end of the notes check
  update public.tutoring_enquiries e set -- saves the change:
    status = p_status, -- the status,
    contacted_at = case when p_status <> 'new' then coalesce(e.contacted_at, now()) else e.contacted_at end, -- when first contacted (kept once set),
    admin_notes = nullif(btrim(coalesce(p_notes, '')), ''), -- the notes (or nothing),
    reviewed_by = (select auth.uid()), -- who changed it,
    updated_at = now() -- and when (the keeping period starts again)
  where e.id = p_id; -- only this enquiry
  if not found then -- no such enquiry
    raise exception 'That enquiry was not found. It may have been deleted at the end of its keeping period.' using errcode = '02000'; -- says so
  end if; -- end of the found check
end;
$$;
revoke execute on function public.tutoring_enquiry_save(uuid, text, text) from public, anon; -- not for people who are not signed in
grant execute on function public.tutoring_enquiry_save(uuid, text, text) to authenticated; -- signed-in people (the function checks for a front-desk admin)

-- ---------------------------------------------------------------------------
-- Nightly tidy-up: delete enquiries 12 months after they last changed, and
-- clear scrambled internet addresses after 30 days.
-- ---------------------------------------------------------------------------
create or replace function private.tutoring_enquiries_tidy() -- no inputs
returns void language sql security definer -- gives nothing back; runs with the owner's rights
set search_path = '' -- only fully named tables, for safety
as $$ -- the changes
  delete from public.tutoring_enquiries e where e.updated_at < now() - interval '12 months'; -- enquiries untouched for 12 months
  update public.tutoring_enquiries e set ip_hash = null -- clears the scrambled address
  where e.ip_hash is not null and e.created_at < now() - interval '30 days'; -- once it is 30 days old (it is only needed for the daily limit)
$$; -- end of the function
revoke all on function private.tutoring_enquiries_tidy() from public; -- for the database's own use only

-- Runs the tidy-up every night, where the job scheduler (pg_cron) is available. Supabase has it.
do $$ -- a small block of code
begin -- starts the block
  if exists (select 1 from pg_available_extensions where name = 'pg_cron') then -- the job scheduler is available
    execute 'create extension if not exists pg_cron with schema pg_catalog'; -- turns it on if needed
    execute $job$ select cron.schedule('clg-tutoring-enquiries-tidy', '50 17 * * *', 'select private.tutoring_enquiries_tidy()') $job$; -- every night in the early morning, Adelaide time (re-running replaces the same named job)
  end if; -- end of the check
end; -- ends the block
$$; -- end of the code
