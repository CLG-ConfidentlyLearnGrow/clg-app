-- Summary: checks the wording change from Carla's notes of 21 Dec 2026 in
-- the database's training, handbook and price text: "in-person" (never "in
-- person"), and Teams named only for online session links (no family Teams
-- channel or Teams message). It also checks the change keeps the right quiz
-- answers right and leaves "signed-in person" alone. Everything is rolled back.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;

-- Runs the change first, because earlier test files run some older update files again.
\ir ../migrations/20261224610100_in_person_and_teams_wording.sql

-- A test helper: says whether a piece of text breaks the new wording rules.
create or replace function tests.has_old_wording(p_text text) returns boolean -- takes the text, answers yes or no
language sql immutable as $f$ -- (a single question to the database)
  select coalesce(p_text, '') ~ '(^|[^A-Za-z0-9_-])[Ii]n person\M' -- "in person" without its hyphen,
      or coalesce(p_text, '') ~* 'Teams (channel|team|message)' -- or a Teams channel, team or message,
      or coalesce(p_text, '') like '%CLG''s Teams%'; -- or "CLG's Teams" as a way to contact families.
$f$;

-- 1. No training, handbook or price text has the old wording after the change.
select tests.eq((select count(*) from public.training_modules where tests.has_old_wording(title) or tests.has_old_wording(summary)), 0, 'training modules use the new wording'); -- Checks: module names and summaries.
select tests.eq((select count(*) from public.training_lessons where tests.has_old_wording(title) or tests.has_old_wording(body) or tests.has_old_wording(link_label)), 0, 'training lessons use the new wording'); -- Checks: lessons.
select tests.eq((select count(*) from public.training_questions where tests.has_old_wording(prompt) or tests.has_old_wording(explanation) or exists (select 1 from unnest(options) o where tests.has_old_wording(o))), 0, 'quiz questions use the new wording'); -- Checks: questions and answer choices.
select tests.eq((select count(*) from public.handbook_pages where tests.has_old_wording(title) or tests.has_old_wording(body)), 0, 'handbook pages use the new wording'); -- Checks: the handbook.
select tests.eq((select count(*) from public.billing_price_items where tests.has_old_wording(description)), 0, 'price descriptions use the new wording'); -- Checks: price descriptions.

-- 2. The right quiz answers stay right (the changed choices were wrong answers).
select tests.eq((select count(*) from public.training_questions where prompt = 'After reporting, how do you tell CLG?' and options[correct_option] <> 'The red Child safety button at the top of every page in the app'), 0, 'child safety answer still right'); -- Checks: no copy of this question has a different right answer.
select tests.eq((select count(*) from public.training_questions where prompt = 'After reporting, how do you tell CLG?' and 'Send the family a text message from your own phone' = any(options)), (select count(*) from public.training_questions where prompt = 'After reporting, how do you tell CLG?'), 'Teams channel choice replaced'); -- Checks: the old Teams channel choice now names a text message.
select tests.eq((select count(*) from public.training_questions where prompt = 'Where do you tell CLG you will be away?' and options[correct_option] <> 'Sessions, then Away dates'), 0, 'away dates answer still right'); -- Checks: no copy of this question has a different right answer.

-- 3. A handbook page with both kinds of wording is changed, and "signed-in person" is kept.
insert into public.handbook_pages (id, title, urgent, audience, status, position, body) -- Adds a draft test page:
values ('7b000000-0000-4000-8000-0000000000ff', 'Test page', false, 'tutor', 'draft', 999, -- (a draft for tutors),
        'In person: arrive early. Meet in person. The signed-in person sees it. Use CLG''s channels (the app and CLG''s Teams).'); -- with the old wording and "signed-in person".
\ir ../migrations/20261224610100_in_person_and_teams_wording.sql
select tests.eq((select count(*) from public.handbook_pages where id = '7b000000-0000-4000-8000-0000000000ff' -- Checks the page now reads:
  and body = 'In-person: arrive early. Meet in-person. The signed-in person sees it. Use CLG''s channels (the app and CLG email).'), 1, 'test page rewritten, signed-in person kept'); -- (the new wording, "signed-in person" unchanged).

-- Undoes everything above.
rollback;
-- Says the file passed.
\echo '  wording in-person and Teams: all checks passed'
