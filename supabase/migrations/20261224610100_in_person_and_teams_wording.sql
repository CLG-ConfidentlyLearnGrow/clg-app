-- Summary: app wording from Carla's notes of 21 Dec 2026, in the text held in
-- the database (training, handbook and price descriptions):
--   1. "in-person", never "in person" (for example "In person: arrive early"
--      becomes "In-person: arrive early"). "signed-in person" is left alone.
--   2. Microsoft Teams is used only for online session links, so any other
--      use of Teams is taken out: "CLG's channels (the app and CLG's Teams)"
--      becomes "CLG's channels (the app and CLG email)", and two quiz answer
--      choices that suggested messaging through Teams now name a personal
--      text message instead (they are still wrong answers, so the right
--      answer and its position do not change).
-- It covers module names and summaries, lesson titles, text and link words,
-- quiz questions, answer choices and explanations, handbook titles and pages,
-- and price item descriptions, including drafts and any edits made in the app
-- since. Past completion records are left as they were. The Child Safe Policy,
-- the Code of Conduct and the employment contract wording are not changed
-- here (they are being updated separately).
-- Safe to run more than once: a second run finds nothing left to change.

-- A short-lived helper that rewrites one piece of text. It lives in this
-- session's temporary area only and disappears afterwards.
create or replace function pg_temp.clg_wording(t text) -- takes a piece of text
returns text -- and hands back the same text with the new wording
language sql immutable -- a plain calculation with no side effects
as $$
  select replace(replace(replace( -- the three Teams phrases (below), on top of
    regexp_replace(t, '(^|[^A-Za-z0-9_-])([Ii]n) person\M', '\1\2-person', 'g'), -- "in person" becoming "in-person" (not after a hyphen, so "signed-in person" stays)
    'CLG''s channels (the app and CLG''s Teams)', 'CLG''s channels (the app and CLG email)'), -- contact only through the app and CLG email,
    'Post in the family''s Teams channel', 'Send the family a text message from your own phone'), -- a wrong quiz answer that no longer mentions Teams,
    'A Teams message to the family', 'A text message to the family') -- and another wrong quiz answer.
$$;

-- Module names and summaries.
update public.training_modules -- in the training modules,
set title = pg_temp.clg_wording(title), -- rewrites the name
    summary = pg_temp.clg_wording(summary) -- and the summary,
where title is distinct from pg_temp.clg_wording(title) -- only where the name changes
   or summary is distinct from pg_temp.clg_wording(summary); -- or the summary does.

-- Lesson titles, text and link words.
update public.training_lessons -- in the lessons,
set title = pg_temp.clg_wording(title), -- rewrites the heading,
    body = pg_temp.clg_wording(body), -- the text
    link_label = pg_temp.clg_wording(link_label) -- and the words shown for a link,
where title is distinct from pg_temp.clg_wording(title) -- only where the heading changes,
   or body is distinct from pg_temp.clg_wording(body) -- or the text does,
   or link_label is distinct from pg_temp.clg_wording(link_label); -- or the link words do.

-- Quiz questions, answer choices and explanations.
update public.training_questions -- in the quiz questions,
set prompt = pg_temp.clg_wording(prompt), -- rewrites the question,
    options = (select array_agg(pg_temp.clg_wording(o) order by n) from unnest(options) with ordinality as x(o, n)), -- each answer choice, kept in the same order (so the right answer stays right),
    explanation = pg_temp.clg_wording(explanation) -- and the explanation,
where prompt is distinct from pg_temp.clg_wording(prompt) -- only where the question changes,
   or explanation is distinct from pg_temp.clg_wording(explanation) -- or the explanation does,
   or exists (select 1 from unnest(options) o where o is distinct from pg_temp.clg_wording(o)); -- or any answer choice does.

-- Handbook titles and pages.
update public.handbook_pages -- in the handbook,
set title = pg_temp.clg_wording(title), -- rewrites the heading
    body = pg_temp.clg_wording(body) -- and the page text,
where title is distinct from pg_temp.clg_wording(title) -- only where the heading changes
   or body is distinct from pg_temp.clg_wording(body); -- or the text does.

-- Price item descriptions (for example "online or in person").
update public.billing_price_items -- in the price items,
set description = pg_temp.clg_wording(description) -- rewrites the description,
where description is distinct from pg_temp.clg_wording(description); -- only where it changes.

-- Removes the helper now the wording is updated.
drop function pg_temp.clg_wording(text); -- tidies up (it would vanish at the end of the session anyway)
