-- "What are you interested in?" on the Register tutoring interest form
-- (module: tutoring_enquiries). Carla, 30 Dec 2026: "have the programs
-- listed first then 'Tutoring' at the end. I do not need to know the method
-- of payment when they are only putting in interest."
--
-- The choices become Student Success Program, Home Education Program and
-- Tutoring. Enquiries already saved as "Tutoring, paid per term" or
-- "Tutoring, paid per week" become "Tutoring", so they still show properly.
--
-- Needs 20261230400100_interest_form_changes.sql to have run first.
-- Safe to run more than once. See docs/features/tutoring-enquiries.md.

alter table public.tutoring_enquiries drop constraint if exists tutoring_enquiries_interested_in_check; -- removes the old list of choices
update public.tutoring_enquiries set interested_in = 'tutoring' where interested_in in ('termly', 'weekly'); -- moves saved "paid per term" and "paid per week" answers to plain "Tutoring"
alter table public.tutoring_enquiries add constraint tutoring_enquiries_interested_in_check -- the new list:
  check (interested_in in ('student_success', 'home_education', 'tutoring')) not valid; -- the two programs, then tutoring ("not valid" keeps any older answer saved before 30 Dec 2026)
