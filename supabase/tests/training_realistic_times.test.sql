-- Summary: checks the realistic training times (Carla, 3 Dec 2026). After
-- every database change has run, no module is left on the old 15 minutes
-- unless its content really takes 15 minutes, modules with a practice task
-- get more time than plain ones, and every time is a step of 5 minutes. It
-- also checks the worked-out time for a made-up module, that a time an admin
-- set by hand is kept when the change runs again, that people signed out
-- cannot use the step, and that a tutor only gets an answer for modules they
-- can see. Reuses access_rules.test.sql people: tutor T1 (...11).
-- Everything is rolled back.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;

-- Acts as the database itself, to set up.
select tests.claims(null);

-- ---------------------------------------------------------------------------
-- The starter modules have their realistic times.
-- ---------------------------------------------------------------------------
-- Every module's time matches what its content works out to (none left on the old 15 by mistake).
select tests.eq((select count(*) from public.training_modules m where m.id::text like '7a000000-%' and m.minutes <> public.training_suggested_minutes(m.id)), 0::bigint, 'every starter module has its worked-out time'); -- counts any that differ
-- Every time is a step of 5 minutes and at least 5.
select tests.eq((select count(*) from public.training_modules m where m.minutes % 5 <> 0 or m.minutes < 5), 0::bigint, 'every time is a step of 5 minutes'); -- counts any odd ones
-- A module with a practice task (12, the session summary) takes longer than a short one without (6, safe online sessions).
select tests.eq(((select minutes from public.training_modules where id = '7a000000-0000-4000-8000-000000000012') > (select minutes from public.training_modules where id = '7a000000-0000-4000-8000-000000000006'))::int, 1, 'a practice task adds time'); -- compares the two

-- ---------------------------------------------------------------------------
-- The worked-out time for a made-up module.
-- ---------------------------------------------------------------------------
-- A published tutor module: 280 words of lessons (2 minutes), 3 questions (3 minutes), no task, plus 2 minutes = 7, rounded up to 10.
insert into public.training_modules (id, title, audience, stage, required, holds_matching, counts_toward_certified, minutes, status, position) values -- the module:
  ('41000000-0000-0000-0000-000000000001', 'Time test', 'tutor', 'ongoing', true, false, true, 15, 'published', 991); -- on the old 15 minutes
insert into public.training_lessons (module_id, position, title, body) values -- its lesson:
  ('41000000-0000-0000-0000-000000000001', 1, 'Two words', repeat('word ', 278)); -- 2 heading words plus 278 body words = 280
insert into public.training_questions (module_id, position, prompt, options, correct_option) values -- its three questions:
  ('41000000-0000-0000-0000-000000000001', 1, 'One?', array['Yes', 'No'], 1), -- question 1
  ('41000000-0000-0000-0000-000000000001', 2, 'Two?', array['Yes', 'No'], 1), -- question 2
  ('41000000-0000-0000-0000-000000000001', 3, 'Three?', array['Yes', 'No'], 1); -- question 3
select tests.eq(public.training_suggested_minutes('41000000-0000-0000-0000-000000000001'), 10, 'lessons and quiz: 7 minutes rounds up to 10'); -- checks the sum

-- A practice task adds 15 minutes plus reading it: 7 + 15 + a little = 22, rounded up to 25.
update public.training_modules set practice_task = 'Write a short summary for a made-up student.' where id = '41000000-0000-0000-0000-000000000001'; -- adds a task
select tests.eq(public.training_suggested_minutes('41000000-0000-0000-0000-000000000001'), 25, 'a practice task adds 15 minutes'); -- checks the sum

-- A link on the lesson adds 5 minutes: 27, rounded up to 30.
update public.training_lessons set link_url = 'https://example.com/video', link_label = 'Watch' where module_id = '41000000-0000-0000-0000-000000000001'; -- adds a link
select tests.eq(public.training_suggested_minutes('41000000-0000-0000-0000-000000000001'), 30, 'a link adds 5 minutes'); -- checks the sum

-- An empty module still takes at least 5 minutes.
insert into public.training_modules (id, title, audience, stage, required, holds_matching, counts_toward_certified, minutes, status, position) values -- an empty module:
  ('41000000-0000-0000-0000-000000000002', 'Empty test', 'tutor', 'ongoing', false, false, true, 20, 'draft', 992); -- set by hand to 20
select tests.eq(public.training_suggested_minutes('41000000-0000-0000-0000-000000000002'), 5, 'an empty module is at least 5 minutes'); -- checks the floor

-- ---------------------------------------------------------------------------
-- Running the change again: old 15-minute times change, hand-set times stay.
-- ---------------------------------------------------------------------------
\ir ../migrations/20261203400100_training_realistic_times.sql
-- The made-up module was on 15, so it gets its worked-out 30.
select tests.eq((select minutes from public.training_modules where id = '41000000-0000-0000-0000-000000000001'), 30, 'an old 15-minute time is changed'); -- checks it
-- The empty module was set by hand to 20, so it stays.
select tests.eq((select minutes from public.training_modules where id = '41000000-0000-0000-0000-000000000002'), 20, 'a hand-set time is kept'); -- checks it

-- ---------------------------------------------------------------------------
-- Who can use the step.
-- ---------------------------------------------------------------------------
-- People signed out cannot use it.
select tests.eq((has_function_privilege('anon', 'public.training_suggested_minutes(uuid)', 'execute'))::int, 0, 'signed-out people cannot use it'); -- checks the grant
-- A tutor gets an answer for a published tutor module.
select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- acting as tutor T1
set role authenticated; -- as a signed-in person
select tests.eq(public.training_suggested_minutes('41000000-0000-0000-0000-000000000001'), 30, 'a tutor gets the time for a module they can see'); -- checks it
-- A tutor gets nothing for a draft module they cannot see.
select tests.eq((public.training_suggested_minutes('41000000-0000-0000-0000-000000000002') is null)::int, 1, 'a tutor gets nothing for a draft'); -- checks it
reset role; -- back to the database itself

-- Throws away everything this test did.
rollback;
-- Says this file passed.
\echo '  training realistic times: all checks passed'
