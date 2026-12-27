-- Summary: tests the 27 Dec 2026 change that asks job applicants about each
-- state's working with children check by its own name. Checks that:
--   1. an application with checks held and applied for is saved with the list;
--   2. an application with no check chosen is refused;
--   3. an unknown check, an unknown answer, the same check twice or a bad
--      expiry is refused;
--   4. older applications keep an empty list.
-- Everything is rolled back.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- Runs the change again (checks it can run twice).
\ir ../migrations/20261227800300_application_checks_by_state.sql

-- A complete, valid application without its check list, kept for reuse below.
\set app '{"first_name":"Kim","last_name":"Checks","email":"kim.checks@example.com","phone":"0400 000 000","state":"QLD","suburb":"Brisbane","teach_mode":"online","right_to_work":true,"subjects":"Mathematics Years 7 to 10","availability":"Weekdays after 3:30pm","weekly_hours":"6","qualifications":"Bachelor of Education","teacher_registration":"","experience":"Two years tutoring high school students online.","wwcc_status":"held","wwcc_number":"B123","wwcc_state":"QLD","wwcc_expiry":"2029-06-30","rrhan_ec_status":"not_yet","first_aid_status":"not_yet","referees":[{"name":"Pat Manager","relationship":"Supervisor","email":"pat@example.com","phone":""},{"name":"Lee Coach","relationship":"Coach","email":"","phone":"0400 222 222"}],"statement":"I love helping students see that maths makes sense and builds confidence.","helped_example":"A Year 9 student was stuck on fractions, so we used drawings until it clicked.","heard_from":"","cv_path":"","declared_true":true,"declared_suitable":true,"privacy_version":"2026-11-16"}'
-- A scrambled internet address for the spam limits (64 hex characters).
\set ip 'cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc'

set role service_role; -- as the app's server (the only one allowed to save applications)

-- 1. A Queensland blue card held and an SA check applied for: saved with the list.
select public.tutor_application_submit(jsonb_set(:'app'::jsonb, '{child_checks}', '[{"kind":"blue_card_qld","answer":"held","number":"B123","expiry":"2029-06-30"},{"kind":"wwcc_sa","answer":"applying","number":"","expiry":""}]'), :'ip') as app1 \gset
select tests.eq((select jsonb_array_length(child_checks) from public.tutor_applications where id = :'app1')::bigint, 2, 'both checks are saved'); -- Checks: the list is kept.
select tests.eq((select count(*) from public.tutor_applications where id = :'app1' and child_checks @> '[{"kind":"wwcc_sa","answer":"applying"}]'), 1, 'the check applied for is saved as applying'); -- Checks: the answer is kept.

-- 2. No check chosen: refused.
select tests.fails(format($$select public.tutor_application_submit(%L, %L)$$, jsonb_set(:'app'::jsonb, '{email}', '"kim2@example.com"'), :'ip'), 'no check chosen'); -- no list at all
select tests.fails(format($$select public.tutor_application_submit(%L, %L)$$, jsonb_set(jsonb_set(:'app'::jsonb, '{email}', '"kim2@example.com"'), '{child_checks}', '[]'), :'ip'), 'an empty check list'); -- an empty list

-- 3. Wrong answers: refused.
select tests.fails(format($$select public.tutor_application_submit(%L, %L)$$, jsonb_set(jsonb_set(:'app'::jsonb, '{email}', '"kim2@example.com"'), '{child_checks}', '[{"kind":"police_check","answer":"held","number":"","expiry":""}]'), :'ip'), 'a police check is not a state check'); -- an unknown check
select tests.fails(format($$select public.tutor_application_submit(%L, %L)$$, jsonb_set(jsonb_set(:'app'::jsonb, '{email}', '"kim2@example.com"'), '{child_checks}', '[{"kind":"wwcc_sa","answer":"maybe","number":"","expiry":""}]'), :'ip'), 'an unknown answer'); -- an unknown answer
select tests.fails(format($$select public.tutor_application_submit(%L, %L)$$, jsonb_set(jsonb_set(:'app'::jsonb, '{email}', '"kim2@example.com"'), '{child_checks}', '[{"kind":"wwcc_sa","answer":"held","number":"1","expiry":""},{"kind":"wwcc_sa","answer":"applying","number":"","expiry":""}]'), :'ip'), 'the same check twice'); -- a check twice
select tests.fails(format($$select public.tutor_application_submit(%L, %L)$$, jsonb_set(jsonb_set(:'app'::jsonb, '{email}', '"kim2@example.com"'), '{child_checks}', '[{"kind":"wwcc_sa","answer":"held","number":"1","expiry":"soon"}]'), :'ip'), 'an expiry that is not a date'); -- a bad date
reset role; -- back to the test user

-- 4. An older application (saved without a list) keeps an empty list.
update public.tutor_applications set child_checks = default where id = :'app1'; -- puts it back to how older applications are stored
select tests.eq((select jsonb_array_length(child_checks) from public.tutor_applications where id = :'app1')::bigint, 0, 'older applications keep an empty list'); -- Checks: the default.

rollback; -- Undoes everything this test changed.
