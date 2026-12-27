-- Summary: one job application for tutoring, admin work or both, and an
-- interview score sheet (Carla, 27 Dec 2026). Module: tutor applications
-- (the table keeps its name, tutor_applications, so nothing else breaks).
--
-- Carla approved the question list on 27 Dec 2026:
--   * The applicant first chooses Tutoring, Admin, or both. Someone who
--     picks both answers the shared questions once and both sets of role
--     questions.
--   * New shared questions: preferred name (optional), type of work
--     (casual, part-time or full-time), earliest start date, conflicts of
--     interest (is anyone in their family a CLG student or family?), and
--     adjustments needed for the interview (optional). The "why CLG"
--     answer is now shared by both roles.
--   * Tutor questions: subjects picked from the app's own list, each with
--     a year range (instead of free text), an optional police check answer,
--     and reliable transport (only for in-person tutoring).
--   * Admin questions: areas of interest, work setting (remote, in-person
--     or both), admin or customer service experience, software skills, and
--     two "tell us about a time" questions (an upset customer, and private
--     information).
--   * The interview score sheet: each interview question is scored 1 to 4
--     with a short note. A score of 1 on any child safety question means
--     the person cannot be approved (the database refuses it).
--
-- What this file does:
--   1. Adds the new answers to tutor_applications. Tutor-only answers may
--      now be empty, but only when the person did not apply for tutoring
--      (and the same for admin answers).
--   2. Replaces tutor_application_submit to check and save the new answers.
--   3. Adds tutor_application_scores (the score sheet) and the function
--      that saves it. Only the owner and Operations admins see or change it.
--   4. Replaces tutor_application_approve so a child safety score of 1
--      blocks approval.
--
-- Changes only this module's own tables. Safe to run more than once.
-- Run after 20261227800300_application_checks_by_state.sql.

-- ---------------------------------------------------------------------------
-- 1. The new answers
-- ---------------------------------------------------------------------------
alter table public.tutor_applications -- the applications table:
  add column if not exists roles text[] not null default '{tutor}', -- the roles applied for (older applications were all tutoring)
  add column if not exists preferred_name text, -- the name they like to be called (optional)
  add column if not exists employment_type text, -- casual, part-time or full-time
  add column if not exists start_date date, -- the earliest date they could start
  add column if not exists family_conflict boolean, -- whether anyone in their family is a CLG student or family
  add column if not exists family_conflict_note text, -- who, if so
  add column if not exists adjustments text, -- adjustments they need for the interview (optional)
  add column if not exists teaching_subjects jsonb not null default '[]'::jsonb, -- tutors: each subject from the app's list, with a year range
  add column if not exists police_check_status text, -- tutors: whether they hold a national police check (optional)
  add column if not exists has_transport boolean, -- tutors teaching in-person: reliable transport to students' homes
  add column if not exists admin_areas text[] not null default '{}', -- admin: the areas they are interested in
  add column if not exists work_setting text, -- admin: remote, in-person or both
  add column if not exists admin_experience text, -- admin: admin, office or customer service experience
  add column if not exists software_skills text, -- admin: Xero, Microsoft 365 and other software
  add column if not exists upset_customer_example text, -- admin: a time they dealt with an upset customer or family
  add column if not exists confidential_example text; -- admin: a time they handled private or confidential information

-- Tutor-only answers can now be empty, for admin-only applicants.
alter table public.tutor_applications alter column teach_mode drop not null; -- how they would teach (tutors only)
alter table public.tutor_applications alter column subjects drop not null; -- the subjects summary (tutors only)
alter table public.tutor_applications alter column experience drop not null; -- teaching experience (tutors only)
alter table public.tutor_applications alter column helped_example drop not null; -- the "helped a young person" example (tutors only)

-- The rules for the new answers (dropped first, so this file can run again).
alter table public.tutor_applications drop constraint if exists tutor_applications_roles_ok; -- replaces the rule if run again
alter table public.tutor_applications add constraint tutor_applications_roles_ok check (cardinality(roles) between 1 and 2 and roles <@ array['tutor', 'admin']); -- tutoring, admin, or both
alter table public.tutor_applications drop constraint if exists tutor_applications_new_answers_ok; -- replaces the rule if run again
alter table public.tutor_applications add constraint tutor_applications_new_answers_ok check ( -- each new answer within its limits:
  char_length(preferred_name) <= 100 -- a short preferred name,
  and employment_type in ('casual', 'part_time', 'full_time') -- a known type of work,
  and char_length(family_conflict_note) <= 1000 -- a short family note,
  and char_length(adjustments) <= 1000 -- short adjustments,
  and police_check_status in ('held', 'not_held') -- a known police check answer,
  and work_setting in ('remote', 'in_person', 'both') -- a known work setting,
  and char_length(admin_experience) <= 3000 -- answers up to 3,000 characters:
  and char_length(software_skills) <= 1000 -- software up to 1,000 characters,
  and char_length(upset_customer_example) <= 3000 -- the upset customer example up to 3,000,
  and char_length(confidential_example) <= 3000 -- the private information example up to 3,000,
  and jsonb_typeof(teaching_subjects) = 'array' and jsonb_array_length(teaching_subjects) <= 30 -- at most 30 subjects
  and admin_areas <@ array['family_support', 'scheduling', 'finance', 'operations'] -- known admin areas only
); -- end of the rule (older applications pass, because their new answers are empty)
alter table public.tutor_applications drop constraint if exists tutor_applications_tutor_answers; -- replaces the rule if run again
alter table public.tutor_applications add constraint tutor_applications_tutor_answers check ( -- tutoring applicants answer the tutor questions:
  not ('tutor' = any (roles)) or (teach_mode is not null and subjects is not null and experience is not null and helped_example is not null) -- (admin-only applicants may leave them empty)
); -- end of the rule
alter table public.tutor_applications drop constraint if exists tutor_applications_admin_answers; -- replaces the rule if run again
alter table public.tutor_applications add constraint tutor_applications_admin_answers check ( -- admin applicants answer the admin questions:
  not ('admin' = any (roles)) or (cardinality(admin_areas) >= 1 and work_setting is not null and admin_experience is not null and software_skills is not null and upset_customer_example is not null and confidential_example is not null) -- (tutor-only applicants may leave them empty)
); -- end of the rule

-- ---------------------------------------------------------------------------
-- 2. Sending an application (the app's server only)
-- ---------------------------------------------------------------------------
-- Takes the form's answers as one bundle (p) and the scrambled internet
-- address (p_ip_hash). Checks the answers and the spam limits, then saves
-- the application and gives back its id. The table's own rules refuse
-- anything out of range.
create or replace function public.tutor_application_submit(p jsonb, p_ip_hash text) -- the answers and the scrambled address
returns uuid language plpgsql security definer -- gives back the new id; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
declare
  v_email text := lower(btrim(coalesce(p ->> 'email', ''))); -- their email, tidied
  v_cv text := nullif(btrim(coalesce(p ->> 'cv_path', '')), ''); -- their CV's path (or nothing)
  v_ip text := nullif(btrim(coalesce(p_ip_hash, '')), ''); -- the scrambled address (or nothing)
  v_checks jsonb := coalesce(p -> 'child_checks', '[]'::jsonb); -- each state's working with children check they hold or are applying for
  v_roles text[]; -- the roles applied for
  v_tutor boolean; -- whether they applied for tutoring
  v_admin boolean; -- whether they applied for admin work
  v_subjects jsonb := coalesce(p -> 'teaching_subjects', '[]'::jsonb); -- tutors: the subjects and year ranges
  v_areas text[]; -- admin: the areas of interest
  v_ref jsonb; -- one referee, while checking them
  v_id uuid; -- the new application's id
begin
  if jsonb_typeof(p) is distinct from 'object' then -- the answers are not a bundle
    raise exception 'Your application did not come through. Please try again.' using errcode = '22023'; -- plain message
  end if;
  if v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then -- the email does not look right
    raise exception 'Please enter a valid email address.' using errcode = '22023'; -- says so
  end if;
  if coalesce((p ->> 'declared_true')::boolean, false) is false or coalesce((p ->> 'declared_suitable')::boolean, false) is false then -- a declaration was not ticked
    raise exception 'Please tick both declarations to send your application.' using errcode = '22023'; -- asks for them
  end if;

  -- The roles: tutoring, admin, or both.
  if jsonb_typeof(p -> 'roles') is distinct from 'array' then -- no roles list
    raise exception 'Please choose Tutoring, Admin, or both.' using errcode = '22023'; -- asks for it
  end if;
  select coalesce(array_agg(distinct r.v order by r.v), '{}') into v_roles from jsonb_array_elements_text(p -> 'roles') r(v); -- reads the roles, once each
  if cardinality(v_roles) = 0 or not (v_roles <@ array['tutor', 'admin']) then -- none, or an unknown role
    raise exception 'Please choose Tutoring, Admin, or both.' using errcode = '22023'; -- asks again
  end if;
  v_tutor := 'tutor' = any (v_roles); -- applied for tutoring?
  v_admin := 'admin' = any (v_roles); -- applied for admin work?

  -- Two referees, each with a name, how they know the person, and a way to contact them.
  if jsonb_typeof(p -> 'referees') is distinct from 'array' or jsonb_array_length(p -> 'referees') <> 2 then -- not exactly two referees
    raise exception 'Please give two referees.' using errcode = '22023'; -- asks for two
  end if;
  for v_ref in select value from jsonb_array_elements(p -> 'referees') loop -- for each referee
    if char_length(btrim(coalesce(v_ref ->> 'name', ''))) < 2 -- no name,
       or char_length(btrim(coalesce(v_ref ->> 'relationship', ''))) < 2 -- or no "how they know you",
       or (char_length(btrim(coalesce(v_ref ->> 'email', ''))) < 5 and char_length(btrim(coalesce(v_ref ->> 'phone', ''))) < 6) then -- or no way to contact them
      raise exception 'Please give each referee''s name, how they know you, and an email or phone number.' using errcode = '22023'; -- says what is needed
    end if;
  end loop; -- end of the referees

  -- Each state's working with children check: at least one held or applied for.
  if jsonb_typeof(v_checks) is distinct from 'array' or jsonb_array_length(v_checks) = 0 then -- no check chosen
    raise exception 'Please choose a working with children check you have, or the one you have applied or are applying for.' using errcode = '22023'; -- asks for one
  end if;
  if jsonb_array_length(v_checks) > 8 -- more checks than there are states,
     or exists (select 1 from jsonb_array_elements(v_checks) c(x) -- or any check that is not right:
                where jsonb_typeof(c.x) is distinct from 'object' -- not a bundle,
                   or coalesce(c.x ->> 'kind', '') not in ('wwcc_sa', 'wwcc_nsw', 'wwc_vic', 'blue_card_qld', 'wwc_wa', 'rwvp_tas', 'wwvp_act', 'ochre_card_nt') -- an unknown check,
                   or coalesce(c.x ->> 'answer', '') not in ('held', 'applying') -- an unknown answer,
                   or char_length(coalesce(c.x ->> 'number', '')) > 50 -- a number that is too long,
                   or coalesce(c.x ->> 'expiry', '') !~ '^(|\d{4}-\d{2}-\d{2})$') -- or an expiry that is not a date,
     or (select count(distinct c.x ->> 'kind') from jsonb_array_elements(v_checks) c(x)) <> jsonb_array_length(v_checks) then -- or the same check twice
    raise exception 'Please answer the working with children check questions again.' using errcode = '22023'; -- asks again
  end if;

  -- The shared new answers.
  if coalesce(p ->> 'employment_type', '') not in ('casual', 'part_time', 'full_time') then -- no type of work chosen
    raise exception 'Please choose casual, part-time or full-time.' using errcode = '22023'; -- asks for it
  end if;
  if p ->> 'family_conflict' is null or p ->> 'family_conflict' not in ('true', 'false') then -- the family question was not answered
    raise exception 'Please say whether anyone in your family is a CLG student or family.' using errcode = '22023'; -- asks for it
  end if;
  if (p ->> 'family_conflict')::boolean and char_length(btrim(coalesce(p ->> 'family_conflict_note', ''))) < 2 then -- yes, but no detail
    raise exception 'Please tell us who in your family is a CLG student or family.' using errcode = '22023'; -- asks who
  end if;

  -- The tutor answers (only for tutoring).
  if v_tutor then -- applied for tutoring:
    if jsonb_typeof(v_subjects) is distinct from 'array' or jsonb_array_length(v_subjects) = 0 then -- no subjects
      raise exception 'Please add at least one subject you can tutor.' using errcode = '22023'; -- asks for one
    end if;
    if jsonb_array_length(v_subjects) > 30 -- too many subjects,
       or exists (select 1 from jsonb_array_elements(v_subjects) s(x) -- or any subject that is not right:
                  where char_length(btrim(coalesce(s.x ->> 'subject', ''))) not between 1 and 100 -- no subject name, or too long,
                     or private.year_level_rank(s.x ->> 'from_level') is null -- an unknown first year level,
                     or private.year_level_rank(s.x ->> 'to_level') is null -- an unknown last year level,
                     or private.year_level_rank(s.x ->> 'from_level') > private.year_level_rank(s.x ->> 'to_level')) then -- or a range the wrong way round
      raise exception 'Please check each subject has a year range from the lowest to the highest year.' using errcode = '22023'; -- asks again
    end if;
    if coalesce(p ->> 'teach_mode', '') in ('in_person', 'both') and coalesce(p ->> 'has_transport', '') not in ('true', 'false') then -- in-person, but no transport answer
      raise exception 'Please say whether you have reliable transport to students'' homes.' using errcode = '22023'; -- asks for it
    end if;
  end if;

  -- The admin answers (only for admin work).
  if v_admin then -- applied for admin work:
    if jsonb_typeof(p -> 'admin_areas') is distinct from 'array' then -- no areas list
      raise exception 'Please choose at least one admin area you are interested in.' using errcode = '22023'; -- asks for one
    end if;
    select coalesce(array_agg(distinct a.v order by a.v), '{}') into v_areas from jsonb_array_elements_text(p -> 'admin_areas') a(v); -- reads the areas, once each
    if cardinality(v_areas) = 0 then -- none chosen
      raise exception 'Please choose at least one admin area you are interested in.' using errcode = '22023'; -- asks for one
    end if;
  end if;

  -- Spam and mistake limits.
  if exists (select 1 from public.tutor_applications a where a.email = v_email and a.status in ('new', 'shortlisted')) then -- they already have an open application
    raise exception 'You already have an application with CLG. We will be in touch soon. To add something, reply to our email.' using errcode = '23505'; -- says so kindly
  end if;
  if v_ip is not null and (select count(*) from public.tutor_applications a where a.ip_hash = v_ip and a.created_at > now() - interval '1 day') >= 3 then -- 3 or more today from the same place
    raise exception 'Too many applications have come from your connection today. Please try again tomorrow.' using errcode = '23514'; -- says why
  end if;
  if (select count(*) from public.tutor_applications a where a.created_at > now() - interval '1 day') >= 100 then -- 100 or more today in total (a flood)
    raise exception 'We are receiving a lot of applications right now. Please try again tomorrow.' using errcode = '23514'; -- says why
  end if;
  if v_cv is not null and not exists (select 1 from storage.objects o where o.bucket_id = 'tutor-applications' and o.name = v_cv) then -- the CV is not in the file store
    raise exception 'Your CV did not upload. Please try again.' using errcode = '23514'; -- asks to try again
  end if;

  insert into public.tutor_applications ( -- saves the application
    roles, first_name, last_name, preferred_name, email, phone, state, suburb, right_to_work, -- the roles and about them,
    employment_type, availability, weekly_hours, start_date, qualifications, -- work wanted, availability and qualifications,
    teach_mode, subjects, teaching_subjects, teacher_registration, experience, police_check_status, has_transport, helped_example, -- tutor answers,
    admin_areas, work_setting, admin_experience, software_skills, upset_customer_example, confidential_example, -- admin answers,
    wwcc_status, wwcc_number, wwcc_state, wwcc_expiry, child_checks, rrhan_ec_status, first_aid_status, -- their checks,
    family_conflict, family_conflict_note, adjustments, -- conflicts and interview adjustments,
    referees, statement, heard_from, cv_path, -- referees, their words and CV,
    declared_true, declared_suitable, privacy_version, ip_hash -- what they agreed to, and the spam limit address
  ) values ( -- with:
    v_roles, btrim(p ->> 'first_name'), btrim(p ->> 'last_name'), nullif(btrim(coalesce(p ->> 'preferred_name', '')), ''), -- roles and names,
    v_email, btrim(p ->> 'phone'), p ->> 'state', btrim(p ->> 'suburb'), (p ->> 'right_to_work')::boolean, -- email, phone, state, suburb, right to work,
    p ->> 'employment_type', btrim(p ->> 'availability'), nullif(p ->> 'weekly_hours', '')::integer, nullif(p ->> 'start_date', '')::date, btrim(p ->> 'qualifications'), -- work wanted, availability, start date and qualifications,
    case when v_tutor then p ->> 'teach_mode' end, -- how they would teach (tutors only),
    case when v_tutor then (select string_agg(s.x ->> 'subject' || ' (' || (s.x ->> 'from_level') || case when s.x ->> 'from_level' = s.x ->> 'to_level' then '' else ' to ' || (s.x ->> 'to_level') end || ')', ', ') from jsonb_array_elements(v_subjects) s(x)) end, -- a readable list of subjects (tutors only),
    case when v_tutor then v_subjects else '[]'::jsonb end, -- the subjects and year ranges (tutors only),
    case when v_tutor then nullif(btrim(coalesce(p ->> 'teacher_registration', '')), '') end, -- teacher registration (tutors only),
    case when v_tutor then btrim(p ->> 'experience') end, -- teaching experience (tutors only),
    case when v_tutor then nullif(p ->> 'police_check_status', '') end, -- police check (tutors only, optional),
    case when v_tutor and p ->> 'teach_mode' in ('in_person', 'both') then (p ->> 'has_transport')::boolean end, -- transport (in-person tutors only),
    case when v_tutor then btrim(p ->> 'helped_example') end, -- the "helped a young person" example (tutors only),
    case when v_admin then v_areas else '{}' end, -- admin areas (admin only),
    case when v_admin then p ->> 'work_setting' end, -- work setting (admin only),
    case when v_admin then btrim(p ->> 'admin_experience') end, -- admin experience (admin only),
    case when v_admin then btrim(p ->> 'software_skills') end, -- software skills (admin only),
    case when v_admin then btrim(p ->> 'upset_customer_example') end, -- the upset customer example (admin only),
    case when v_admin then btrim(p ->> 'confidential_example') end, -- the private information example (admin only),
    p ->> 'wwcc_status', nullif(btrim(coalesce(p ->> 'wwcc_number', '')), ''), nullif(p ->> 'wwcc_state', ''), nullif(p ->> 'wwcc_expiry', '')::date, -- the short check summary,
    v_checks, p ->> 'rrhan_ec_status', p ->> 'first_aid_status', -- each state's check, RRHAN-EC and first aid,
    (p ->> 'family_conflict')::boolean, case when (p ->> 'family_conflict')::boolean then btrim(p ->> 'family_conflict_note') end, nullif(btrim(coalesce(p ->> 'adjustments', '')), ''), -- family conflict and adjustments,
    p -> 'referees', btrim(p ->> 'statement'), nullif(btrim(coalesce(p ->> 'heard_from', '')), ''), v_cv, -- referees, why CLG, how they heard, CV,
    true, true, coalesce(p ->> 'privacy_version', 'unknown'), v_ip -- both declarations, the notice version, and the scrambled address
  ) returning id into v_id; -- keeps the new id (the table's own checks refuse anything out of range)
  return v_id; -- gives back the new id
end;
$$;
revoke execute on function public.tutor_application_submit(jsonb, text) from public, anon, authenticated; -- not callable with the public key, so the app's spam checks cannot be skipped
grant execute on function public.tutor_application_submit(jsonb, text) to service_role; -- only the app's server

-- ---------------------------------------------------------------------------
-- 3. The interview score sheet
-- ---------------------------------------------------------------------------
-- One row per interview question scored. The questions themselves live in
-- the app (src/lib/tutor-applications.ts); child safety questions have keys
-- starting with "cs_".
create table if not exists public.tutor_application_scores ( -- the score sheet
  application_id uuid not null references public.tutor_applications (id) on delete cascade, -- which application (scores go when it is deleted)
  question_key text not null check (question_key ~ '^[a-z0-9_]{2,40}$'), -- which question
  score smallint not null check (score between 1 and 4), -- 4 strong, 3 good, 2 weak, 1 concern
  note text check (char_length(note) <= 1000), -- what they said, in brief
  scored_by uuid references public.accounts (id) on delete set null, -- who scored it
  scored_at timestamptz not null default now(), -- when
  primary key (application_id, question_key) -- one score per question
); -- end of the score sheet
alter table public.tutor_application_scores enable row level security; -- turns on access rules
revoke all on public.tutor_application_scores from anon; -- people who are not signed in get nothing
revoke insert, update, delete, truncate on public.tutor_application_scores from authenticated; -- changes only go through the function below
grant select on public.tutor_application_scores to authenticated; -- signed-in people may read, but only the rule below shows any rows
drop policy if exists "full admins see interview scores" on public.tutor_application_scores; -- replaces the rule if run again
create policy "full admins see interview scores" on public.tutor_application_scores -- reading scores
  for select to authenticated using ((select private.is_admin())); -- owner or Operations admin with two-step login (checked once per query, for speed)
drop trigger if exists audit on public.tutor_application_scores; -- replaces the record-keeper if run again
create trigger audit after insert or update or delete on public.tutor_application_scores -- after any change,
  for each row execute function private.audit_change(); -- writes a line in the activity log

-- Saves the whole score sheet for one application: every question given is
-- saved (or updated), and any question left blank is removed.
create or replace function public.tutor_application_scores_save(p_id uuid, p jsonb) -- which application, and a list of {key, score, note}
returns void language plpgsql security definer -- gives nothing back; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
begin
  if not private.is_admin() then -- not the owner or an Operations admin
    raise exception 'Only the owner and Operations admins can score interviews.' using errcode = '42501'; -- refuses
  end if;
  if not exists (select 1 from public.tutor_applications a where a.id = p_id) then -- no such application
    raise exception 'That application was not found.' using errcode = '02000'; -- says so
  end if;
  if jsonb_typeof(p) is distinct from 'array' or jsonb_array_length(p) > 60 -- not a list, or far too long,
     or exists (select 1 from jsonb_array_elements(p) s(x) -- or any entry that is not right:
                where coalesce(s.x ->> 'key', '') !~ '^[a-z0-9_]{2,40}$' -- an odd question key,
                   or coalesce(s.x ->> 'score', '') !~ '^[1-4]$' -- a score that is not 1 to 4,
                   or char_length(coalesce(s.x ->> 'note', '')) > 1000) then -- or a note that is too long
    raise exception 'Please give each score as 1, 2, 3 or 4, with notes under 1,000 characters.' using errcode = '22023'; -- says what is needed
  end if;
  delete from public.tutor_application_scores sc -- removes questions now left blank:
  where sc.application_id = p_id -- for this application,
    and sc.question_key not in (select s.x ->> 'key' from jsonb_array_elements(p) s(x)); -- that are not in the new sheet
  insert into public.tutor_application_scores (application_id, question_key, score, note, scored_by) -- saves each score:
  select p_id, s.x ->> 'key', (s.x ->> 'score')::smallint, nullif(btrim(coalesce(s.x ->> 'note', '')), ''), auth.uid() -- the question, score, note and who scored it
  from jsonb_array_elements(p) s(x) -- from the sheet
  on conflict (application_id, question_key) do update -- already scored: updates it
    set score = excluded.score, note = excluded.note, scored_by = excluded.scored_by, scored_at = now() -- with the new score, note, scorer and time
    where (tutor_application_scores.score, tutor_application_scores.note) is distinct from (excluded.score, excluded.note); -- only if it changed (keeps the activity log short)
  update public.tutor_applications a set reviewed_by = auth.uid(), updated_at = now() where a.id = p_id; -- notes who last changed the application
end;
$$;
revoke execute on function public.tutor_application_scores_save(uuid, jsonb) from public, anon; -- not for people who are not signed in
grant execute on function public.tutor_application_scores_save(uuid, jsonb) to authenticated; -- signed-in people (the function checks for a full admin)

-- ---------------------------------------------------------------------------
-- 4. Approving: a child safety score of 1 blocks it
-- ---------------------------------------------------------------------------
-- The same as before, plus the score sheet rule. Gives back the email so
-- the app can send the staff invite link for each role applied for.
create or replace function public.tutor_application_approve(p_id uuid) -- which application
returns text language plpgsql security definer -- gives back the applicant's email; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
declare
  v_row public.tutor_applications; -- the application
begin
  if not private.is_admin() then -- not the owner or an Operations admin
    raise exception 'Only the owner and Operations admins can review applications.' using errcode = '42501'; -- refuses
  end if;
  select * into v_row from public.tutor_applications a where a.id = p_id for update; -- reads (and holds) the application
  if v_row.id is null then -- no such application
    raise exception 'That application was not found.' using errcode = '02000'; -- says so
  end if;
  if v_row.status = 'approved' then -- already approved
    return v_row.email; -- nothing more to do; gives back the email so the invite can be sent again
  end if;
  if v_row.status in ('declined', 'withdrawn') then -- closed
    raise exception 'This application is closed. The person can apply again if things have changed.' using errcode = '22023'; -- explains
  end if;
  if v_row.interview_on is null then -- no interview recorded
    raise exception 'Record the interview before approving.' using errcode = '22023'; -- says what is missing
  end if;
  if v_row.referee_1_checked_on is null or v_row.referee_2_checked_on is null then -- referees not both checked
    raise exception 'Record both referee checks before approving.' using errcode = '22023'; -- says what is missing
  end if;
  if not v_row.right_to_work then -- said no to right to work
    raise exception 'This person said they do not have the right to work in Australia, so they cannot be employed.' using errcode = '22023'; -- explains
  end if;
  if exists (select 1 from public.tutor_application_scores sc where sc.application_id = p_id and sc.question_key like 'cs\_%' and sc.score = 1) then -- a child safety concern was scored
    raise exception 'This person scored 1 (concern) on a child safety interview question, so they cannot be approved.' using errcode = '22023'; -- explains
  end if;
  update public.tutor_applications a set -- records the approval:
    status = 'approved', -- the status,
    decline_reason = null, decline_note = null, -- clears any earlier decline details,
    decided_at = now(), decided_by = auth.uid(), -- when and who,
    reviewed_by = auth.uid(), updated_at = now() -- and who last changed it
  where a.id = p_id; -- only this application
  return v_row.email; -- gives back their email for the invite
end;
$$;
revoke execute on function public.tutor_application_approve(uuid) from public, anon; -- not for people who are not signed in
grant execute on function public.tutor_application_approve(uuid) to authenticated; -- signed-in people (the function checks for a full admin)
