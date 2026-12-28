-- Summary: lets people who live outside Australia apply for a job with CLG
-- (Carla, 28 Dec 2026: "The app has an issue for international
-- applications. Please fix this"). Module: tutor applications.
--
-- Before this, the form required an Australian state and at least one
-- Australian working with children check, so someone overseas got stuck.
-- What this file does:
--   1. Adds a country column. An application has either an Australian
--      state (country empty) or a country (state empty), never both.
--   2. Replaces tutor_application_submit so an applicant can choose
--      "Outside Australia" and type their country, and so they may send the
--      application before holding or applying for a working with children
--      check (South Australia only lets overseas applicants apply once they
--      name an Australian employer). Everything else is unchanged.
-- Approval is unchanged: someone who says they do not have the right to
-- work in Australia still cannot be approved, and every new staff member
-- still needs a verified check before working with students.
--
-- Changes only this module's own table. Safe to run more than once.
-- Run after 20261227800400_employee_applications.sql.

-- ---------------------------------------------------------------------------
-- 1. The country column
-- ---------------------------------------------------------------------------
alter table public.tutor_applications add column if not exists country text; -- the country they live in, when outside Australia (empty for people in Australia)
alter table public.tutor_applications alter column state drop not null; -- the state may now be empty (for people living overseas)
alter table public.tutor_applications drop constraint if exists tutor_applications_where_they_live; -- replaces the rule if run again
alter table public.tutor_applications add constraint tutor_applications_where_they_live check ( -- where they live is one of:
  (state is not null and country is null) -- an Australian state,
  or (state is null and char_length(btrim(country)) between 2 and 100) -- or a country outside Australia.
); -- end of the rule (older applications all have a state, so they pass)

-- ---------------------------------------------------------------------------
-- 2. Sending an application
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
  v_overseas boolean := nullif(btrim(coalesce(p ->> 'country', '')), '') is not null; -- whether they live outside Australia (they gave a country instead of a state)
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

  -- Where they live: an Australian state, or (living overseas) a country.
  if v_overseas then -- lives outside Australia:
    if char_length(btrim(p ->> 'country')) not between 2 and 100 then -- a country name that is too short or too long
      raise exception 'Please enter the country you live in.' using errcode = '22023'; -- asks for it
    end if;
  elsif coalesce(p ->> 'state', '') not in ('SA', 'NSW', 'VIC', 'QLD', 'WA', 'TAS', 'ACT', 'NT') then -- in Australia, but no state chosen
    raise exception 'Please choose the state you live in, or Outside Australia.' using errcode = '22023'; -- asks for it
  end if;

  -- Each state's working with children check: at least one held or applied
  -- for. Someone living overseas may have none yet (most can only apply
  -- once an Australian employer offers them a role).
  if jsonb_typeof(v_checks) is distinct from 'array' or (jsonb_array_length(v_checks) = 0 and not v_overseas) then -- no check chosen (and they live in Australia)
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
    roles, first_name, last_name, preferred_name, email, phone, state, country, suburb, right_to_work, -- the roles and about them,
    employment_type, availability, weekly_hours, start_date, qualifications, -- work wanted, availability and qualifications,
    teach_mode, subjects, teaching_subjects, teacher_registration, experience, police_check_status, has_transport, helped_example, -- tutor answers,
    admin_areas, work_setting, admin_experience, software_skills, upset_customer_example, confidential_example, -- admin answers,
    wwcc_status, wwcc_number, wwcc_state, wwcc_expiry, child_checks, rrhan_ec_status, first_aid_status, -- their checks,
    family_conflict, family_conflict_note, adjustments, -- conflicts and interview adjustments,
    referees, statement, heard_from, cv_path, -- referees, their words and CV,
    declared_true, declared_suitable, privacy_version, ip_hash -- what they agreed to, and the spam limit address
  ) values ( -- with:
    v_roles, btrim(p ->> 'first_name'), btrim(p ->> 'last_name'), nullif(btrim(coalesce(p ->> 'preferred_name', '')), ''), -- roles and names,
    v_email, btrim(p ->> 'phone'), case when v_overseas then null else p ->> 'state' end, case when v_overseas then btrim(p ->> 'country') end, btrim(p ->> 'suburb'), (p ->> 'right_to_work')::boolean, -- email, phone, state (in Australia) or country (overseas), suburb or city, right to work,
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
    coalesce(nullif(p ->> 'wwcc_status', ''), 'not_yet'), nullif(btrim(coalesce(p ->> 'wwcc_number', '')), ''), nullif(p ->> 'wwcc_state', ''), nullif(p ->> 'wwcc_expiry', '')::date, -- the short check summary,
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
