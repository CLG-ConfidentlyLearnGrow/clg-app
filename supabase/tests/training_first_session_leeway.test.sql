-- Summary: checks the first session leeway and the adults-only rule (Carla,
-- 1 Jan 2027). A new tutor's first session goes ahead with safety modules
-- unfinished, but a later session starting within 24 hours is cancelled
-- as a CLG cancellation until the modules are done. A tutor whose students
-- are all adults sees the child safety modules as optional, and cannot be
-- matched with a student under 18 until they finish them. Reuses
-- access_rules.test.sql people: owner (...a0), tutor T3 (...13), students
-- Sam Three and Cara One. Everything is rolled back.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- Runs the change again (checks it can run twice).
\ir ../migrations/20270101100100_training_first_session_leeway_adult_students.sql

-- Acts as the database itself, to set up.
select tests.claims(null);
-- T3 is a casual tutor with no sessions, no other students, and no notices yet.
delete from public.sessions where tutor_id = '00000000-0000-0000-0000-000000000013'; -- clears T3's sessions
delete from public.tutor_assignments where tutor_id = '00000000-0000-0000-0000-000000000013' and student_id <> (select id from public.students where full_name = 'Sam Three'); -- keeps only Sam as T3's student
delete from public.tutor_availability where tutor_id = '00000000-0000-0000-0000-000000000013'; -- no available times (so blocks are straight before sessions)
delete from public.session_notices where kind = 'staff_alert'; -- clears older admin alerts, so only new ones are counted
insert into public.billing_staff_pay (account_id, employment) values ('00000000-0000-0000-0000-000000000013', 'casual') -- T3 is casual
on conflict (account_id) do update set employment = 'casual'; -- (or updates them)
-- Two published compulsory safety modules: one for everyone, one only for tutors of children.
insert into public.training_modules (id, title, audience, stage, required, holds_matching, counts_toward_certified, children_only, minutes, status, position, required_since) values -- the modules:
  ('45000000-0000-0000-0000-000000000001', 'Leeway conduct module', 'tutor', 'starting', true, true, false, false, 10, 'published', 994, private.training_today() - 7), -- for every tutor
  ('45000000-0000-0000-0000-000000000002', 'Leeway child module', 'tutor', 'starting', true, true, false, true, 10, 'published', 995, private.training_today() - 7); -- only for tutors of children

-- The child safety modules are marked (the migration ticks the "Child safety:" ones).
select tests.eq((select count(*) from public.training_modules where title like 'Child safety:%' and not children_only), 0::bigint, 'child safety modules marked'); -- checks the tick

-- ---------------------------------------------------------------------------
-- 1. First session leeway.
-- ---------------------------------------------------------------------------
-- T3's first session is booked, then it happens (the block has ended).
insert into public.sessions (id, student_id, tutor_id, family_id, subject, level_kind, delivery, starts_at, ends_at, status) -- the first session:
select '46000000-0000-0000-0000-000000000001', st.id, '00000000-0000-0000-0000-000000000013', st.family_id, 'General Maths', 'school', 'online', now() + interval '3 days', now() + interval '3 days 1 hour', 'scheduled' -- in three days
from public.students st where st.full_name = 'Sam Three'; -- (Sam's family)
update public.sessions set starts_at = now() - interval '20 minutes', ends_at = now() + interval '40 minutes' where id = '46000000-0000-0000-0000-000000000001'; -- it has now started
update public.training_blocks set starts_at = now() - interval '140 minutes', ends_at = now() - interval '20 minutes', checked_at = null where account_id = '00000000-0000-0000-0000-000000000013'; -- its block has ended
-- A second session starts in 12 hours.
insert into public.sessions (id, student_id, tutor_id, family_id, subject, level_kind, delivery, starts_at, ends_at, status) -- the second session:
select '46000000-0000-0000-0000-000000000002', st.id, '00000000-0000-0000-0000-000000000013', st.family_id, 'General Maths', 'school', 'online', now() + interval '12 hours', now() + interval '13 hours', 'scheduled' -- in 12 hours
from public.students st where st.full_name = 'Sam Three'; -- (Sam's family)
-- The check runs with the modules unfinished.
select tests.eq(private.training_block_checks(), 1, 'one tutor told at the first session'); -- runs the check
select tests.eq((select (status::text = 'scheduled')::int from public.sessions where id = '46000000-0000-0000-0000-000000000001'), 1, 'first session goes ahead'); -- the leeway
select tests.eq((select (status::text = 'cancelled' and cancelled_by_role = 'admin')::int from public.sessions where id = '46000000-0000-0000-0000-000000000002'), 1, 'next session within 24 hours cancelled by CLG'); -- held
select tests.eq((select (count(*) > 0)::int from public.session_notices where kind = 'staff_alert' and title = 'Session cancelled: safety training not finished'), 1, 'admins told of the cancellation'); -- admins told
-- T3 finishes both modules: a later session is not cancelled.
insert into public.training_completions (account_id, module_id, module_version, module_title, audience, minutes, paid, counts_toward_certified, completed_on, certificate_no) values -- T3 finishes them:
  ('00000000-0000-0000-0000-000000000013', '45000000-0000-0000-0000-000000000001', 1, 'Leeway conduct module', 'tutor', 10, true, false, private.training_today(), 'CLG-LEEWAY-1'), -- the conduct module
  ('00000000-0000-0000-0000-000000000013', '45000000-0000-0000-0000-000000000002', 1, 'Leeway child module', 'tutor', 10, true, false, private.training_today(), 'CLG-LEEWAY-2'); -- the child module
update public.training_modules set status = 'retired' where holds_matching and id::text not like '45000000-%'; -- only the two test modules count here
insert into public.sessions (id, student_id, tutor_id, family_id, subject, level_kind, delivery, starts_at, ends_at, status) -- a third session:
select '46000000-0000-0000-0000-000000000003', st.id, '00000000-0000-0000-0000-000000000013', st.family_id, 'General Maths', 'school', 'online', now() + interval '20 hours', now() + interval '21 hours', 'scheduled' -- in 20 hours
from public.students st where st.full_name = 'Sam Three'; -- (Sam's family)
select private.training_block_checks(); -- runs the check again
select tests.eq((select (status::text = 'scheduled')::int from public.sessions where id = '46000000-0000-0000-0000-000000000003'), 1, 'not cancelled once the modules are done'); -- goes ahead

-- ---------------------------------------------------------------------------
-- 2. Tutors of adults only.
-- ---------------------------------------------------------------------------
delete from public.training_completions where account_id = '00000000-0000-0000-0000-000000000013' and module_id = '45000000-0000-0000-0000-000000000002'; -- T3 has not done the child module
update public.students set date_of_birth = private.training_today() - interval '30 years' where full_name = 'Sam Three'; -- Sam is an adult
update public.students set date_of_birth = private.training_today() - interval '10 years' where full_name = 'Cara One'; -- Cara is 10
select tests.eq(private.training_adults_only('00000000-0000-0000-0000-000000000013')::int, 1, 'T3 tutors adults only'); -- checks the rule
select tests.eq((select count(*) from private.training_state('00000000-0000-0000-0000-000000000013', '45000000-0000-0000-0000-000000000002') s where s.state = 'optional'), 1::bigint, 'child module optional for a tutor of adults'); -- optional
select tests.eq((select count(*) from private.training_state('00000000-0000-0000-0000-000000000013', '45000000-0000-0000-0000-000000000001') s where s.state = 'done'), 1::bigint, 'conduct module still needed (done here)'); -- still counts
select tests.eq((private.training_safety_left('00000000-0000-0000-0000-000000000013') is null)::int, 1, 'nothing left: the later sessions are not held'); -- optional does not hold sessions
-- Matching T3 with Cara (under 18) is refused until the child module is done.
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- acting as the owner
set role authenticated; -- as a signed-in person
select tests.fails_with($$insert into public.tutor_assignments (tutor_id, student_id, subject) select '00000000-0000-0000-0000-000000000013', id, 'General Maths' from public.students where full_name = 'Cara One'$$, -- tries to match T3 with Cara
  'only tutored adults', 'child match refused until the child safety modules are done'); -- checks the reason
reset role; -- back to the database itself
-- A student who becomes a minor in the list makes the module needed again.
update public.students set date_of_birth = private.training_today() - interval '15 years' where full_name = 'Sam Three'; -- Sam is 15
select tests.eq((select count(*) from private.training_state('00000000-0000-0000-0000-000000000013', '45000000-0000-0000-0000-000000000002') s where s.state <> 'optional'), 1::bigint, 'child module needed with a student under 18'); -- needed again

-- Throws away everything this test did.
rollback;
-- Says this file passed.
\echo '  training first session leeway: all checks passed'
