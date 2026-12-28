-- Summary: tests applications from people who live outside Australia
-- (Carla, 28 Dec 2026). Checks that:
--   1. someone overseas can apply with a country and no state, and with no
--      working with children check yet;
--   2. someone in Australia still needs a state and at least one check;
--   3. an application cannot have both a state and a country, or neither;
--   4. someone overseas who says they have no right to work in Australia
--      still cannot be approved.
-- Everything is rolled back.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- Runs the change again (checks it can run twice).
\ir ../migrations/20261228800100_applications_from_overseas.sql

-- An admin-only application from someone in London, with no check yet.
\set os '{"roles":["admin"],"admin_areas":["finance"],"work_setting":"remote","admin_experience":"Two years in a school office.","software_skills":"Excel","upset_customer_example":"A parent was upset about a late refund; I apologised, checked it and sent it that day.","confidential_example":"I kept student files in a locked system and only shared them with staff who needed them.","employment_type":"casual","family_conflict":false,"first_name":"Sam","last_name":"Overseas","email":"sam.os@example.com","phone":"+44 20 7946 0000","state":"","country":"United Kingdom","suburb":"London","right_to_work":false,"availability":"Weekday evenings UK time","qualifications":"Bachelor of Arts","child_checks":[],"rrhan_ec_status":"not_yet","first_aid_status":"not_yet","referees":[{"name":"Pat Manager","relationship":"Office manager","email":"pat@example.com","phone":""},{"name":"Lee Boss","relationship":"Team leader","email":"","phone":"+44 20 7946 0001"}],"statement":"I would like to help an Australian tutoring business support its families from abroad.","declared_true":true,"declared_suitable":true,"privacy_version":"2026-12-27"}'
-- A scrambled internet address for the spam limits (64 hex characters).
\set ip 'eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee'

set role service_role; -- as the app's server (the only one allowed to save applications)

-- 1. Overseas: saved with the country, no state and no check.
select public.tutor_application_submit(:'os'::jsonb, :'ip') as os_app \gset
select tests.eq((select count(*) from public.tutor_applications where id = :'os_app' and state is null and country = 'United Kingdom' and wwcc_status = 'not_yet' and child_checks = '[]'::jsonb), 1, 'an overseas application is saved with its country'); -- Checks: saved.

-- 2. In Australia: a state and a check are still needed.
select tests.fails(format($$select public.tutor_application_submit(%L, %L)$$, :'os'::jsonb || '{"country":"","state":"SA","email":"x2@example.com"}', :'ip'), 'in Australia with no check'); -- no check: refused
select tests.fails(format($$select public.tutor_application_submit(%L, %L)$$, :'os'::jsonb || '{"country":"","state":"","email":"x3@example.com"}', :'ip'), 'no state and no country'); -- neither: refused
reset role; -- back to the test user

-- 3. The table refuses both a state and a country.
select tests.fails(format($$update public.tutor_applications set state = 'SA' where id = %L$$, :'os_app'), 'both a state and a country'); -- refused

-- 4. No right to work in Australia: still cannot be approved.
select tests.claims('00000000-0000-0000-0000-0000000000b0', 'aal2'); -- acting as the operations admin
set role authenticated; -- as a signed-in person
select public.tutor_application_save(:'os_app', '{"status":"shortlisted","interview_on":"2027-01-05","referee_1_checked_on":"2027-01-06","referee_2_checked_on":"2027-01-07"}'); -- interview and referees recorded
select tests.fails(format($$select public.tutor_application_approve(%L)$$, :'os_app'), 'approve with no right to work'); -- refused
reset role; -- back to the test user

rollback; -- Undoes everything this test changed.
