-- Summary: checks that no training lesson, quiz answer or handbook page
-- names Lauren once the 2 Jan 2027 update has run (it runs with the other
-- updates before the tests). Runs the update again to check it is safe to
-- run twice. Everything is rolled back.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- Runs the change again (checks it can run twice).
\ir ../migrations/20270102800100_training_handbook_remove_lauren.sql

-- Acts as the database itself.
select tests.claims(null);
-- No lesson, quiz answer or handbook page names her.
select tests.eq((select count(*) from public.training_lessons where body like '%Lauren%'), 0::bigint, 'no lesson names Lauren'); -- lessons
select tests.eq((select count(*) from public.training_questions where options::text like '%Lauren%' or prompt like '%Lauren%' or coalesce(explanation, '') like '%Lauren%'), 0::bigint, 'no quiz question names Lauren'); -- questions
select tests.eq((select count(*) from public.handbook_pages where body like '%Lauren%'), 0::bigint, 'no handbook page names Lauren'); -- handbook
-- The right answers did not move.
select tests.eq((select (options[correct_option] = 'CLG''s admin team, who check and approve it')::int from public.training_questions where prompt = 'Who sees the review before the family?'), 1, 'review answer still right'); -- the review question
select tests.eq((select (options[correct_option] = 'Explain that all contact goes through the CLG App, and let CLG know')::int from public.training_questions where prompt like 'A parent asks for your mobile number%'), 1, 'mobile answer still right'); -- the mobile question

-- Throws away everything this test did.
rollback;
-- Says this file passed.
\echo '  training and handbook without Lauren: all checks passed'
