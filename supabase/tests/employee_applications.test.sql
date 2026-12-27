-- Summary: tests the combined job application for tutoring, admin work or
-- both, and the interview score sheet (Carla, 27 Dec 2026). Checks that:
--   1. an admin-only application is saved without tutor answers;
--   2. an application for both roles saves both sets of answers;
--   3. missing role answers, an unknown role, a bad year range or an
--      unanswered family question are refused;
--   4. only the owner and Operations admins can save or read scores;
--   5. a child safety score of 1 blocks approval, and a better score lets
--      it go ahead.
-- Reuses access_rules.test.sql people: operations admin (...b0), support
-- admin is not used, tutor T1 (...11). Everything is rolled back.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- Runs the change again (checks it can run twice).
\ir ../migrations/20261227800400_employee_applications.sql

-- The shared answers every application needs, kept for reuse below.
\set base '{"employment_type":"part_time","family_conflict":false,"first_name":"Alex","last_name":"Admin","email":"alex.admin@example.com","phone":"0400 000 000","state":"SA","suburb":"Unley","right_to_work":true,"availability":"Weekdays 9am to 3pm","weekly_hours":"20","start_date":"2027-01-18","qualifications":"Certificate IV in Business Administration","wwcc_status":"applied","wwcc_state":"SA","child_checks":[{"kind":"wwcc_sa","answer":"applying","number":"","expiry":""}],"rrhan_ec_status":"not_yet","first_aid_status":"current","referees":[{"name":"Pat Manager","relationship":"Office manager","email":"pat@example.com","phone":""},{"name":"Lee Boss","relationship":"Team leader","email":"","phone":"0400 222 222"}],"statement":"I enjoy keeping an office running smoothly and helping families get what they need.","declared_true":true,"declared_suitable":true,"privacy_version":"2026-11-16"}'
-- The admin answers.
\set admin '{"roles":["admin"],"admin_areas":["family_support","scheduling"],"work_setting":"both","admin_experience":"Three years as a school front office officer.","software_skills":"Xero, Excel, Outlook","upset_customer_example":"A parent was upset about a bill; I listened, checked it, and fixed the mistake.","confidential_example":"I handled student records and only shared them with staff who needed them."}'
-- The tutor answers.
\set tutor '{"teach_mode":"online","teaching_subjects":[{"subject":"English","from_level":"Year 3","to_level":"Year 6"}],"experience":"Tutored primary students in reading for two years.","helped_example":"A Year 4 student struggled with reading aloud, so we practised short passages until she felt confident."}'
-- A scrambled internet address for the spam limits (64 hex characters).
\set ip 'dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd'

set role service_role; -- as the app's server (the only one allowed to save applications)

-- 1. Admin only: saved, with no tutor answers.
select public.tutor_application_submit(:'base'::jsonb || :'admin'::jsonb, :'ip') as admin_app \gset
select tests.eq((select count(*) from public.tutor_applications where id = :'admin_app' and roles = '{admin}' and teach_mode is null and subjects is null and work_setting = 'both' and admin_areas = '{family_support,scheduling}' and employment_type = 'part_time'), 1, 'an admin-only application is saved without tutor answers'); -- Checks: admin only.

-- 2. Both roles: both sets of answers are saved, with a readable subject list.
select public.tutor_application_submit(jsonb_set(:'base'::jsonb || :'admin'::jsonb || :'tutor'::jsonb, '{roles}', '["tutor","admin"]') || '{"email":"both@example.com"}', :'ip') as both_app \gset
select tests.eq((select count(*) from public.tutor_applications where id = :'both_app' and roles = '{admin,tutor}' and subjects = 'English (Year 3 to Year 6)' and admin_experience is not null and has_transport is null), 1, 'both roles save both sets of answers'); -- Checks: both, and no transport question for online tutoring.

-- 3. Wrong or missing answers: refused.
select tests.fails(format($$select public.tutor_application_submit(%L, %L)$$, :'base'::jsonb || '{"roles":["admin"],"email":"x1@example.com"}', :'ip'), 'admin answers missing'); -- admin with no admin answers
select tests.fails(format($$select public.tutor_application_submit(%L, %L)$$, :'base'::jsonb || :'admin'::jsonb || '{"roles":["tutor"],"email":"x2@example.com"}', :'ip'), 'tutor answers missing'); -- tutor with no tutor answers
select tests.fails(format($$select public.tutor_application_submit(%L, %L)$$, :'base'::jsonb || :'admin'::jsonb || '{"roles":["director"],"email":"x3@example.com"}', :'ip'), 'an unknown role'); -- an unknown role
select tests.fails(format($$select public.tutor_application_submit(%L, %L)$$, :'base'::jsonb || :'tutor'::jsonb || '{"roles":["tutor"],"email":"x4@example.com","teaching_subjects":[{"subject":"English","from_level":"Year 9","to_level":"Year 3"}]}', :'ip'), 'a year range the wrong way round'); -- a bad range
select tests.fails(format($$select public.tutor_application_submit(%L, %L)$$, (:'base'::jsonb - 'family_conflict') || :'admin'::jsonb || '{"email":"x5@example.com"}', :'ip'), 'the family question not answered'); -- no family answer
select tests.fails(format($$select public.tutor_application_submit(%L, %L)$$, :'base'::jsonb || :'tutor'::jsonb || '{"roles":["tutor"],"email":"x6@example.com","teach_mode":"in_person"}', :'ip'), 'in-person tutor with no transport answer'); -- no transport answer
reset role; -- back to the test user

-- 4. Only full admins score interviews.
select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- acting as tutor T1
set role authenticated; -- as a signed-in person
select tests.fails(format($$select public.tutor_application_scores_save(%L, '[{"key":"cs_secret","score":4,"note":""}]')$$, :'admin_app'), 'a tutor scores an interview'); -- refused
reset role; -- back to the test user
select tests.claims('00000000-0000-0000-0000-0000000000b0', 'aal2'); -- acting as the operations admin
set role authenticated; -- as a signed-in person
select tests.fails(format($$select public.tutor_application_scores_save(%L, '[{"key":"cs_secret","score":5,"note":""}]')$$, :'admin_app'), 'a score of 5'); -- out of range
select public.tutor_application_scores_save(:'admin_app', '[{"key":"motivation","score":3,"note":"Keen"},{"key":"cs_secret","score":1,"note":"Would keep the secret"}]'); -- scores two questions, one a concern
select tests.eq((select count(*) from public.tutor_application_scores where application_id = :'admin_app'), 2, 'an operations admin sees the scores'); -- Checks: saved and readable.

-- 5. A child safety score of 1 blocks approval.
select public.tutor_application_save(:'admin_app', '{"status":"shortlisted","interview_on":"2027-01-05","referee_1_checked_on":"2027-01-06","referee_2_checked_on":"2027-01-07"}'); -- interview and referees recorded
select tests.fails(format($$select public.tutor_application_approve(%L)$$, :'admin_app'), 'approve with a child safety concern'); -- refused
select public.tutor_application_scores_save(:'admin_app', '[{"key":"motivation","score":3,"note":"Keen"},{"key":"cs_secret","score":3,"note":"On reflection, would tell the Child Safety Officer"}]'); -- the score is corrected
select tests.eq((select length(public.tutor_application_approve(:'admin_app'))), length('alex.admin@example.com'), 'approve once no child safety concern remains'); -- approved
select public.tutor_application_scores_save(:'admin_app', '[{"key":"motivation","score":3,"note":"Keen"}]'); -- a sheet without one question
select tests.eq((select count(*) from public.tutor_application_scores where application_id = :'admin_app'), 1, 'a question left blank is removed'); -- Checks: the sheet is replaced.
reset role; -- back to the test user
select tests.claims('00000000-0000-0000-0000-0000000000b0', 'aal1'); -- the operations admin without two-step login
set role authenticated; -- as a signed-in person
select tests.eq((select count(*) from public.tutor_application_scores), 0, 'scores need two-step login'); -- Checks: hidden.
reset role; -- back to the test user

rollback; -- Undoes everything this test changed.
