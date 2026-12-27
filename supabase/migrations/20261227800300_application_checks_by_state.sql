-- Summary: the job application asks about each state's working with
-- children check by its own name (Carla, 27 Dec 2026). Each state's check
-- has a different name (for example the Queensland blue card and the
-- Northern Territory Ochre Card), so the form lists all eight. For each one,
-- the applicant says "I have this" (with its number and expiry) or "I have
-- applied or am applying for this". They must choose at least one.
-- Module: tutor applications.
--
-- What this file does:
--   1. Adds child_checks to tutor_applications: the list of checks, as the
--      applicant answered. Older applications keep an empty list and their
--      single answer, which still shows as before.
--   2. Updates tutor_application_submit to check and save that list. The
--      older single answer (wwcc_status and its details) is still filled in
--      by the app, from the first check held, as a short summary.
--
-- Changes only this module's own table. Safe to run more than once.
-- Run after 20261227800200_contract_introductory_three_months.sql.

-- ---------------------------------------------------------------------------
-- 1. The list of checks
-- ---------------------------------------------------------------------------
alter table public.tutor_applications add column if not exists child_checks jsonb not null default '[]'::jsonb; -- each state's check the applicant holds or is applying for (empty on older applications)
alter table public.tutor_applications drop constraint if exists tutor_applications_child_checks_list; -- replaces the rule if run again
alter table public.tutor_applications add constraint tutor_applications_child_checks_list check (jsonb_typeof(child_checks) = 'array' and jsonb_array_length(child_checks) <= 8); -- always a list, at most one per state

-- ---------------------------------------------------------------------------
-- 2. Sending an application (the app's server only)
-- ---------------------------------------------------------------------------
-- The same as before, plus the check list (see the summary above).
create or replace function public.tutor_application_submit(p jsonb, p_ip_hash text) -- the answers and the scrambled address
returns uuid language plpgsql security definer -- gives back the new id; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
declare
  v_email text := lower(btrim(coalesce(p ->> 'email', ''))); -- their email, tidied
  v_cv text := nullif(btrim(coalesce(p ->> 'cv_path', '')), ''); -- their CV's path (or nothing)
  v_ip text := nullif(btrim(coalesce(p_ip_hash, '')), ''); -- the scrambled address (or nothing)
  v_ref jsonb; -- one referee, while checking them
  v_checks jsonb := coalesce(p -> 'child_checks', '[]'::jsonb); -- each state's working with children check they hold or are applying for
  v_id uuid; -- the new application's id
begin
  if jsonb_typeof(p) is distinct from 'object' then -- the answers aren't a bundle
    raise exception 'Your application didn''t come through. Please try again.' using errcode = '22023'; -- plain message
  end if;
  if v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then -- the email doesn't look right
    raise exception 'Please enter a valid email address.' using errcode = '22023'; -- says so
  end if;
  if coalesce((p ->> 'declared_true')::boolean, false) is false or coalesce((p ->> 'declared_suitable')::boolean, false) is false then -- a declaration wasn't ticked
    raise exception 'Please tick both declarations to send your application.' using errcode = '22023'; -- asks for them
  end if;
  if jsonb_typeof(p -> 'referees') is distinct from 'array' or jsonb_array_length(p -> 'referees') <> 2 then -- not exactly two referees
    raise exception 'Please give two referees.' using errcode = '22023'; -- asks for two
  end if;
  for v_ref in select value from jsonb_array_elements(p -> 'referees') loop -- for each referee
    if char_length(btrim(coalesce(v_ref ->> 'name', ''))) < 2 -- no name,
       or char_length(btrim(coalesce(v_ref ->> 'relationship', ''))) < 2 -- or no "how they know you",
       or (char_length(btrim(coalesce(v_ref ->> 'email', ''))) < 5 and char_length(btrim(coalesce(v_ref ->> 'phone', ''))) < 6) then -- or no way to contact them
      raise exception 'Please give each referee''s name, how they know you, and an email or phone number.' using errcode = '22023'; -- says what's needed
    end if;
  end loop; -- end of the referees
  if jsonb_typeof(v_checks) is distinct from 'array' or jsonb_array_length(v_checks) = 0 then -- no check chosen (Carla, 27 Dec 2026: one must be held or applied for)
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

  -- Spam and mistake limits.
  if exists (select 1 from public.tutor_applications a where a.email = v_email and a.status in ('new', 'shortlisted')) then -- they already have an open application
    raise exception 'You already have an application with CLG. We''ll be in touch soon. To add something, reply to our email.' using errcode = '23505'; -- says so kindly
  end if;
  if v_ip is not null and (select count(*) from public.tutor_applications a where a.ip_hash = v_ip and a.created_at > now() - interval '1 day') >= 3 then -- 3 or more today from the same place
    raise exception 'Too many applications have come from your connection today. Please try again tomorrow.' using errcode = '23514'; -- says why
  end if;
  if (select count(*) from public.tutor_applications a where a.created_at > now() - interval '1 day') >= 100 then -- 100 or more today in total (a flood)
    raise exception 'We''re receiving a lot of applications right now. Please try again tomorrow.' using errcode = '23514'; -- says why
  end if;
  if v_cv is not null and not exists (select 1 from storage.objects o where o.bucket_id = 'tutor-applications' and o.name = v_cv) then -- the CV isn't in the file store
    raise exception 'Your CV didn''t upload. Please try again.' using errcode = '23514'; -- asks to try again
  end if;

  insert into public.tutor_applications ( -- saves the application
    first_name, last_name, email, phone, state, suburb, teach_mode, right_to_work, -- about them,
    subjects, availability, weekly_hours, qualifications, teacher_registration, experience, -- what they teach and their background,
    wwcc_status, wwcc_number, wwcc_state, wwcc_expiry, child_checks, rrhan_ec_status, first_aid_status, -- their checks,
    referees, statement, helped_example, heard_from, cv_path, -- referees, their words and CV,
    declared_true, declared_suitable, privacy_version, ip_hash -- what they agreed to, and the spam limit address
  ) values ( -- with:
    btrim(p ->> 'first_name'), btrim(p ->> 'last_name'), v_email, btrim(p ->> 'phone'), -- name, email and phone,
    p ->> 'state', btrim(p ->> 'suburb'), p ->> 'teach_mode', (p ->> 'right_to_work')::boolean, -- state, suburb, how they teach, right to work,
    btrim(p ->> 'subjects'), btrim(p ->> 'availability'), nullif(p ->> 'weekly_hours', '')::integer, -- subjects, availability, hours a week,
    btrim(p ->> 'qualifications'), nullif(btrim(coalesce(p ->> 'teacher_registration', '')), ''), btrim(p ->> 'experience'), -- qualifications, registration, experience,
    p ->> 'wwcc_status', nullif(btrim(coalesce(p ->> 'wwcc_number', '')), ''), nullif(p ->> 'wwcc_state', ''), nullif(p ->> 'wwcc_expiry', '')::date, -- the short check summary,
    v_checks, -- each state's check,
    p ->> 'rrhan_ec_status', p ->> 'first_aid_status', -- RRHAN-EC and first aid,
    p -> 'referees', btrim(p ->> 'statement'), btrim(p ->> 'helped_example'), nullif(btrim(coalesce(p ->> 'heard_from', '')), ''), v_cv, -- referees, statement, example, how they heard, CV,
    true, true, coalesce(p ->> 'privacy_version', 'unknown'), v_ip -- both declarations, the notice version, and the scrambled address
  ) returning id into v_id; -- keeps the new id (the table's own checks refuse anything out of range)
  return v_id; -- gives back the new id
end;
$$;
revoke execute on function public.tutor_application_submit(jsonb, text) from public, anon, authenticated; -- not callable with the public key, so the app's spam checks can't be skipped
grant execute on function public.tutor_application_submit(jsonb, text) to service_role; -- only the app's server
