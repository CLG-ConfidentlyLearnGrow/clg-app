-- Changes to the "Register tutoring interest" form (module:
-- tutoring_enquiries). Carla, 30 Dec 2026, after testing the form:
--
-- * Physics is for school students too (the words change in the app only).
-- * Ticking "Something else" needs the other subject typed in.
-- * "What would help most?" becomes a required "Educational goal".
-- * No "Where would you like sessions?" question: the delivery column goes.
-- * "From the start of Term 1" becomes "From the start of next term", which
--   never goes out of date.
-- * "What are you interested in?" choices: Student Success Program, Home
--   Education Program, Tutoring paid per term, Tutoring paid per week.
-- * "How did you hear about CLG?" becomes a list. Choosing "Referral" asks
--   for the name of the person who referred them (only to thank them).
--
-- Needs 20261212400100_tutoring_enquiries.sql to have run first. Running
-- that file again is safe, but run this one again after it, because it
-- replaces the same save function. Safe to run more than once.
-- See docs/features/tutoring-enquiries.md.

-- ---------------------------------------------------------------------------
-- Table changes.
-- ---------------------------------------------------------------------------
alter table public.tutoring_enquiries drop column if exists delivery; -- removes the "where would you like sessions" answer (its check goes with it)
alter table public.tutoring_enquiries add column if not exists referred_by text; -- the name of the person who referred them (referrals only)
alter table public.tutoring_enquiries drop constraint if exists tutoring_enquiries_referred_by_check; -- removes the old rule (so this file can run twice)
alter table public.tutoring_enquiries add constraint tutoring_enquiries_referred_by_check -- the referrer rule:
  check (referred_by is null or (char_length(btrim(referred_by)) between 1 and 100 and heard_from = 'referral')); -- up to 100 characters, and only on a referral

-- "Term 1" becomes "next term" (any saved answers move across first).
alter table public.tutoring_enquiries drop constraint if exists tutoring_enquiries_start_when_check; -- removes the old list of choices
update public.tutoring_enquiries set start_when = 'next_term' where start_when = 'term_1'; -- moves any saved "Term 1" answers across
alter table public.tutoring_enquiries add constraint tutoring_enquiries_start_when_check -- the new list:
  check (start_when in ('asap', 'next_term', 'later', 'not_sure')); -- as soon as possible, next term, later, or not sure

-- The new "interested in" choices. Enquiries sent before today keep their
-- old answer ("not valid" checks only new and changed rows).
alter table public.tutoring_enquiries drop constraint if exists tutoring_enquiries_interested_in_check; -- removes the old list of choices
alter table public.tutoring_enquiries add constraint tutoring_enquiries_interested_in_check -- the new list:
  check (interested_in in ('student_success', 'home_education', 'termly', 'weekly')) not valid; -- Student Success, Home Education, per term, per week

-- "How did you hear" becomes a list. Older free-text answers are kept
-- ("not valid" checks only new and changed rows).
alter table public.tutoring_enquiries drop constraint if exists tutoring_enquiries_heard_from_check; -- removes the old length-only rule
alter table public.tutoring_enquiries add constraint tutoring_enquiries_heard_from_check -- the new list:
  check (heard_from in ('facebook', 'instagram', 'google', 'website', 'referral', 'school', 'flyer', 'other')) not valid; -- each choice on the form (or nothing)

-- ---------------------------------------------------------------------------
-- Sending an enquiry (the app's server only): the same as before, with the
-- new rules for each learner, no delivery answer, and the referrer's name.
-- ---------------------------------------------------------------------------
create or replace function public.tutoring_enquiry_submit(p jsonb, p_ip_hash text) -- the answers and the scrambled address
returns uuid language plpgsql security definer -- gives back the new id; runs with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$
declare
  v_email text := lower(btrim(coalesce(p ->> 'email', ''))); -- their email, tidied
  v_ip text := nullif(btrim(coalesce(p_ip_hash, '')), ''); -- the scrambled address (or nothing)
  v_heard text := nullif(btrim(coalesce(p ->> 'heard_from', '')), ''); -- how they heard (or nothing)
  v_referrer text := nullif(btrim(coalesce(p ->> 'referred_by', '')), ''); -- who referred them (or nothing)
  v_learner jsonb; -- one learner, while checking them
  v_learners jsonb := '[]'::jsonb; -- the tidied list of learners
  v_subjects text[]; -- one learner's subjects
  v_other text; -- one learner's other subject (or nothing)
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
  if v_heard = 'referral' and v_referrer is null then -- a referral with no name
    raise exception 'Please type the name of the person who referred you.' using errcode = '22023'; -- asks for it
  end if; -- end of the referral check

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
    v_other := nullif(btrim(coalesce(v_learner ->> 'other_subjects', '')), ''); -- the other subject typed in (or nothing)
    if 'other' = any (v_subjects) and v_other is null then -- "Something else" ticked with nothing typed
      raise exception 'Please type the other subject for each learner who ticked Something else.' using errcode = '22023'; -- asks for it
    end if; -- end of the other subject check
    if char_length(btrim(coalesce(v_learner ->> 'goals', ''))) = 0 then -- no educational goal
      raise exception 'Please give each learner''s educational goal.' using errcode = '22023'; -- asks for it
    end if; -- end of the goal check
    if char_length(coalesce(v_other, '')) > 200 or char_length(v_learner ->> 'goals') > 1000 then -- an answer is too long
      raise exception 'Please keep each learner''s answers shorter.' using errcode = '22023'; -- says so
    end if; -- end of the length check
    v_learners := v_learners || jsonb_build_array(jsonb_build_object( -- adds the tidied learner to the list:
      'first_name', btrim(v_learner ->> 'first_name'), -- their first name,
      'year_level', v_learner ->> 'year_level', -- their year level,
      'subjects', to_jsonb(v_subjects), -- their subjects,
      'other_subjects', case when 'other' = any (v_subjects) then v_other end, -- the other subject (only when "Something else" is ticked),
      'goals', btrim(v_learner ->> 'goals') -- their educational goal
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
    start_when, interested_in, preferred_times, message, heard_from, referred_by, source, -- when and what, and where they heard,
    declared, marketing_ok, privacy_version, ip_hash -- what they agreed to, and the spam limit address
  ) values ( -- with:
    p ->> 'enquirer', btrim(p ->> 'first_name'), btrim(p ->> 'last_name'), v_email, btrim(p ->> 'phone'), -- who they are,
    p ->> 'state', btrim(p ->> 'suburb'), v_learners, -- where they live and the tidied learners,
    p ->> 'start_when', p ->> 'interested_in', -- when and what,
    nullif(btrim(coalesce(p ->> 'preferred_times', '')), ''), nullif(btrim(coalesce(p ->> 'message', '')), ''), -- times and message (or nothing),
    v_heard, case when v_heard = 'referral' then v_referrer end, -- how they heard, and the referrer's name only for a referral,
    nullif(lower(btrim(coalesce(p ->> 'source', ''))), ''), -- the link's source (or nothing),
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
