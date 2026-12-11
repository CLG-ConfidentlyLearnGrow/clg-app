-- Summary: tests the living yearly study plan (Carla, 11 Dec 2026;
-- migration 20261211100100_living_year_plans.sql). Checks: Cara's tutor
-- saves the plan term by term with roadmap goals linked; each save keeps a
-- dated version and tells the family; only Cara's tutor or an admin can
-- save, only for a year close to now, only with the study plans add-on and
-- the study plan training done; the family sees the plan and its versions;
-- other families and tutors do not; nobody changes the tables directly.
-- Reuses access_rules.test.sql people: owner ...a0, tutor T1 ...11 (teaches
-- Cara One), tutor T2 ...12 (teaches Vic Two), parent P1 ...01 (Cara's
-- parent), parent P2 ...02 (Vic's parent). Everything is rolled back.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- Runs the change twice, to check it is safe to run more than once.
\ir ../migrations/20261211100100_living_year_plans.sql
\ir ../migrations/20261211100100_living_year_plans.sql

-- ---------------------------------------------------------------------------
-- Setting up
-- ---------------------------------------------------------------------------
select tests.claims(null); -- acts as the database itself while setting up
-- Keeps Cara's and Vic's student ids as cara and vic.
select id as cara from public.students where full_name = 'Cara One' \gset
select id as vic from public.students where full_name = 'Vic Two' \gset
-- Keeps this year (Adelaide time) as yr.
select extract(year from (now() at time zone 'Australia/Adelaide'))::int as yr \gset
update public.add_ons set mode = 'free' where code = 'study_plans'; -- study plans are free for everyone (as today)
update public.training_modules set needed_for = null where needed_for = 'study_plan'; -- no training needed before study plans to start with
insert into public.roadmap_targets (id, student_id, kind, subject, title, due_on) values -- roadmap items:
  ('70000000-0000-0000-0000-0000000000c1', :'cara', 'assessment', 'General Maths', 'Term 1 fractions test', make_date(:yr, 3, 20)), -- one of Cara's,
  ('70000000-0000-0000-0000-0000000000c2', :'cara', 'goal', 'General Maths', 'Order fractions on my own', null), -- another of Cara's,
  ('70000000-0000-0000-0000-0000000000d1', :'vic', 'assessment', 'General Maths', 'Vic''s test', make_date(:yr, 3, 20)); -- and one of Vic's

-- ---------------------------------------------------------------------------
-- Cara's tutor writes the plan, then changes it
-- ---------------------------------------------------------------------------
select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- signs in as tutor T1
set role authenticated; -- the access rules apply
select public.save_year_plan(:'cara', :yr, 'Build number confidence for Year 6.', -- saves the plan: the overview,
  format('[{"term": 1, "focus": "Fractions and decimals", "targets": ["%s"]}, {"term": 2, "focus": "Measurement"}]', '70000000-0000-0000-0000-0000000000c1')::jsonb) as plan \gset
select tests.eq((select count(*) from public.year_plans where id = :'plan' and version = 1 and updated_by = '00000000-0000-0000-0000-000000000011'), 1::bigint, 'plan saved as version 1'); -- saved
select tests.eq((select count(*) from public.year_plan_terms where plan_id = :'plan'), 2::bigint, 'two terms saved'); -- terms 1 and 2
select tests.eq((select count(*) from public.year_plan_term_targets where plan_id = :'plan' and term = 1), 1::bigint, 'assessment linked to term 1'); -- linked
select tests.fails(format($$select public.save_year_plan(%L, %s, 'Plan', '[{"term": 1, "focus": "x", "targets": ["70000000-0000-0000-0000-0000000000d1"]}]'::jsonb)$$, :'cara', :yr), 'linking another student''s assessment'); -- refused
select tests.fails(format($$select public.save_year_plan(%L, %s, 'Plan', '[]'::jsonb)$$, :'cara', :yr + 3), 'a year far from now'); -- refused
select tests.fails(format($$select public.save_year_plan(%L, %s, '', '[{"term": 1, "focus": ""}]'::jsonb)$$, :'cara', :yr), 'an empty plan'); -- refused
select tests.fails(format($$select public.save_year_plan(%L, %s, 'Plan', '[{"term": 5, "focus": "x"}]'::jsonb)$$, :'cara', :yr), 'a fifth term'); -- refused
select tests.fails(format($$insert into public.year_plans (student_id, plan_year) values (%L, %s)$$, :'cara', :yr + 1), 'writing a plan directly'); -- refused
-- A change: term 2 dropped, term 3 added, a goal linked, with a note.
select public.save_year_plan(:'cara', :yr, 'Build number confidence for Year 6.', -- saves again: the same overview,
  format('[{"term": 1, "focus": "Fractions and decimals", "targets": ["%s", "%s"]}, {"term": 3, "focus": "Problem solving"}]', '70000000-0000-0000-0000-0000000000c1', '70000000-0000-0000-0000-0000000000c2')::jsonb, -- the new terms,
  'Moved measurement to next year'); -- and why
reset role; -- back to the test user
select tests.eq((select count(*) from public.year_plans where id = :'plan' and version = 2), 1::bigint, 'change counted as version 2'); -- version 2
select tests.eq((select count(*) from public.year_plan_terms where plan_id = :'plan' and term in (1, 3)), 2::bigint, 'terms replaced'); -- terms 1 and 3
select tests.eq((select count(*) from public.year_plan_terms where plan_id = :'plan' and term = 2), 0::bigint, 'dropped term removed'); -- term 2 gone
select tests.eq((select count(*) from public.year_plan_versions where plan_id = :'plan'), 2::bigint, 'both versions kept'); -- two versions
select tests.eq((select count(*) from public.year_plan_versions where plan_id = :'plan' and version = 1 and content -> 'terms' -> 1 ->> 'focus' = 'Measurement'), 1::bigint, 'first version still shows the old term 2'); -- kept as it was
select tests.eq((select count(*) from public.year_plan_versions where plan_id = :'plan' and version = 2 and change_note = 'Moved measurement to next year' and jsonb_array_length(content -> 'terms' -> 0 -> 'targets') = 2), 1::bigint, 'second version has the note and both links'); -- with the note
select tests.eq((select count(*) from public.progress_notices where student_id = :'cara' and kind = 'year_plan_changed' and account_id = '00000000-0000-0000-0000-000000000001' and title like 'Yearly plan ready:%'), 1::bigint, 'family told when the plan is ready'); -- first notice
select tests.eq((select count(*) from public.progress_notices where student_id = :'cara' and kind = 'year_plan_changed' and account_id = '00000000-0000-0000-0000-000000000001' and title like 'Yearly plan updated:%' and body like '%Moved measurement%'), 1::bigint, 'family told when it changes, with the note'); -- second notice
select tests.eq((select count(*) from public.progress_notices where student_id = :'cara' and kind = 'year_plan_changed' and account_id = '00000000-0000-0000-0000-000000000011'), 0::bigint, 'tutor not told about their own change'); -- not the tutor

-- ---------------------------------------------------------------------------
-- Who sees and who can change
-- ---------------------------------------------------------------------------
select tests.claims('00000000-0000-0000-0000-000000000001'); -- signs in as parent P1
set role authenticated; -- the access rules apply
select tests.eq((select count(*) from public.year_plans where student_id = :'cara'), 1::bigint, 'family sees the plan'); -- yes
select tests.eq((select count(*) from public.year_plan_terms where plan_id = :'plan'), 2::bigint, 'family sees the terms'); -- yes
select tests.eq((select count(*) from public.year_plan_term_targets where plan_id = :'plan'), 2::bigint, 'family sees the links'); -- yes
select tests.eq((select count(*) from public.year_plan_versions where plan_id = :'plan'), 2::bigint, 'family sees earlier versions'); -- yes
select tests.fails(format($$select public.save_year_plan(%L, %s, 'Parent plan', '[]'::jsonb)$$, :'cara', :yr), 'family changes the plan'); -- refused
reset role; -- back to the test user
select tests.claims('00000000-0000-0000-0000-000000000002'); -- signs in as parent P2
set role authenticated; -- the access rules apply
select tests.eq((select count(*) from public.year_plans) + (select count(*) from public.year_plan_terms) + (select count(*) from public.year_plan_versions), 0::bigint, 'other family sees nothing'); -- none
reset role; -- back to the test user
select tests.claims('00000000-0000-0000-0000-000000000012', 'aal2'); -- signs in as tutor T2
set role authenticated; -- the access rules apply
select tests.eq((select count(*) from public.year_plans where student_id = :'cara'), 0::bigint, 'other tutor sees nothing'); -- none
select tests.fails(format($$select public.save_year_plan(%L, %s, 'Other tutor plan', '[]'::jsonb)$$, :'cara', :yr), 'other tutor changes the plan'); -- refused
reset role; -- back to the test user
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- signs in as the owner
set role authenticated; -- the access rules apply
select public.save_year_plan(:'cara', :yr + 1, 'Next year: Year 7 transition.', '[]'::jsonb); -- an admin can write next year's plan
select tests.eq((select count(*) from public.year_plans where student_id = :'cara'), 2::bigint, 'admin wrote next year''s plan'); -- two plans
reset role; -- back to the test user

-- ---------------------------------------------------------------------------
-- The study plans add-on and the study plan training
-- ---------------------------------------------------------------------------
update public.add_ons set mode = 'off' where code = 'study_plans'; -- study plans switched off
select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- signs in as tutor T1
set role authenticated; -- the access rules apply
select tests.fails(format($$select public.save_year_plan(%L, %s, 'Plan', '[]'::jsonb)$$, :'cara', :yr), 'no study plans add-on'); -- refused
reset role; -- back to the test user
update public.add_ons set mode = 'free' where code = 'study_plans'; -- study plans on again
insert into public.training_modules (id, title, audience, stage, required, holds_matching, counts_toward_certified, minutes, status, position, in_order, needed_for) values -- a module needed before study plans:
  ('70000000-0000-0000-0000-0000000000e1', 'Writing study plans', 'tutor', 'ongoing', true, false, true, 15, 'published', 99, false, 'study_plan'); -- (published)
select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- signs in as tutor T1
set role authenticated; -- the access rules apply
select tests.fails(format($$select public.save_year_plan(%L, %s, 'Plan for the year', '[]'::jsonb)$$, :'cara', :yr), 'study plan training not done'); -- refused
reset role; -- back to the test user

-- Throws away everything this test did.
rollback;
\echo '  living yearly study plans: all checks passed'
