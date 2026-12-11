-- Summary: the family chooses a Term 4 review or a yearly review (Carla,
-- 10 Dec 2026; migration 20261210100100_yearly_review_choice.sql). Checks:
--   * an offer for a term ending in November or December carries the yearly
--     review price, and an earlier term's offer does not;
--   * the offer notice tells the family a yearly review is available;
--   * the family can choose a yearly review only when it is offered, and
--     only once;
--   * a yearly review is charged at the yearly price, makes an end-of-year
--     report for the tutor, and the tutor's notice says so;
--   * a term review is charged at the term price and is not an end-of-year
--     report;
--   * tutors are paid 2 hours for an approved yearly review and 1 hour for
--     a term review.
-- Reuses access_rules.test.sql people: owner ...a0, tutor T1 ...11 (teaches
-- Cara One), parent P1 ...01 (Cara's parent). Everything is rolled back.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- An earlier test runs an older version of the upload guard again, so the
-- newer one (school reports from parents) is put back first.
\ir ../migrations/20261029500500_progress_assessment_files.sql
-- Puts back the first version of the end-of-year column (worked out from
-- the term's end date), as Carla's database has it, so the change below
-- must replace it.
alter table public.term_reviews drop column if exists end_of_year; -- removes the column
alter table public.term_reviews add column end_of_year boolean generated always as (extract(month from term_ends_on) >= 11) stored; -- adds the first version back
-- Runs the change twice, to check it is safe to run more than once.
\ir ../migrations/20261210100100_yearly_review_choice.sql
\ir ../migrations/20261210100100_yearly_review_choice.sql

-- ---------------------------------------------------------------------------
-- Setting up
-- ---------------------------------------------------------------------------
select tests.claims(null); -- acts as the database itself while setting up
-- Keeps Cara's student id as cara and her family as fam.
select id as cara, family_id as fam from public.students where full_name = 'Cara One' \gset
-- Keeps next year as yr (so the offers are still open).
select extract(year from now() at time zone 'Australia/Adelaide')::int + 1 as yr \gset
-- Keeps today's date in Adelaide as today.
select (now() at time zone 'Australia/Adelaide')::date as today \gset
insert into public.billing_accounts (family_id, bill_payer_id, plan) -- gives the family weekly billing,
  values (:'fam', '00000000-0000-0000-0000-000000000001', 'weekly') on conflict (family_id) do nothing; -- paid by parent P1, if they had none
update public.billing_price_items set amount_cents = 22000, active = true where code = 'addon_year_review'; -- the yearly review price is $220 and in use
insert into public.term_review_offers (id, student_id, period_kind, period_label, period_starts_on, period_ends_on, price_cents, gst_applies) values -- two offers for Cara:
  ('60000000-0000-0000-0000-0000000000f4', :'cara', 'term', 'Term 4 ' || :yr, make_date(:yr, 10, 13), make_date(:yr, 12, 12), 12000, false), -- Term 4 (ends in December), $120
  ('60000000-0000-0000-0000-0000000000f3', :'cara', 'term', 'Term 3 ' || :yr, make_date(:yr, 7, 21), make_date(:yr, 9, 26), 12000, false); -- Term 3 (ends in September), $120
insert into public.billing_staff_pay (account_id, employment, school_rate_cents, tertiary_rate_cents) values ('00000000-0000-0000-0000-000000000011', 'casual', 4000, 4000) -- T1 earns $40/hr
on conflict (account_id) do update set school_rate_cents = 4000, tertiary_rate_cents = 4000; -- (or is updated to it)
delete from public.training_modules where needed_for = 'term_review'; -- no training needed before term reviews in this test

-- ---------------------------------------------------------------------------
-- Which offers include a yearly review
-- ---------------------------------------------------------------------------
select tests.eq((select count(*) from pg_catalog.pg_attribute where attrelid = 'public.term_reviews'::regclass and attname = 'end_of_year' and attgenerated = ''), 1::bigint, 'end-of-year column is now a plain yes or no'); -- the automatic version was replaced
select tests.eq((select count(*) from public.term_review_offers where id = '60000000-0000-0000-0000-0000000000f4' and year_price_cents = 22000), 1::bigint, 'Term 4 offer includes the yearly review price'); -- yes
select tests.eq((select count(*) from public.term_review_offers where id = '60000000-0000-0000-0000-0000000000f3' and year_price_cents is null), 1::bigint, 'Term 3 offer does not'); -- no

-- The offer notice says a yearly review is available.
insert into public.progress_notices (account_id, student_id, offer_id, kind, title, body, deliver_at) -- an offer notice, as the daily job sends it:
  values ('00000000-0000-0000-0000-000000000001', :'cara', '60000000-0000-0000-0000-0000000000f4', 'review_offer', 'Term review for Cara?', 'Would you like a written review?', now()); -- to parent P1
select tests.eq((select count(*) from public.progress_notices where offer_id = '60000000-0000-0000-0000-0000000000f4' and kind = 'review_offer' -- the notice
  and title = 'Term 4 or yearly review for Cara?' and body like '%yearly review%$220.00%'), 1::bigint, 'offer notice names the yearly review and its price'); -- says so, with the price

-- ---------------------------------------------------------------------------
-- The parent chooses
-- ---------------------------------------------------------------------------
select tests.claims('00000000-0000-0000-0000-000000000001'); -- signs in as parent P1
set role authenticated; -- the access rules apply
select tests.fails($$select public.answer_review_offer('60000000-0000-0000-0000-0000000000f3', 'year')$$, 'yearly review when not offered'); -- refused
select tests.fails($$select public.answer_review_offer('60000000-0000-0000-0000-0000000000f4', 'maybe')$$, 'an odd choice'); -- refused
select tests.fails($$select public.answer_review_offer('60000000-0000-0000-0000-0000000000f4', 'year', true)$$, 'parent gives themselves a free yearly review'); -- refused
select public.answer_review_offer('60000000-0000-0000-0000-0000000000f4', 'year'); -- chooses a yearly review for Term 4
select tests.fails($$select public.answer_review_offer('60000000-0000-0000-0000-0000000000f4', 'term')$$, 'changing a booked review'); -- refused once booked
select public.answer_review_offer('60000000-0000-0000-0000-0000000000f3', 'term'); -- chooses a term review for Term 3
reset role; -- back to the test user

-- A yearly review: the yearly price and an end-of-year report.
select tests.eq((select count(*) from public.term_review_offers where id = '60000000-0000-0000-0000-0000000000f4' and answer = 'yes' and chosen = 'year'), 1::bigint, 'yearly choice recorded'); -- recorded
select tests.eq((select count(*) from public.billing_invoice_lines l -- the invoice line
  join public.term_review_offers o on o.invoice_id = l.invoice_id -- for the Term 4 offer
  join public.billing_price_items p on p.id = l.price_item_id -- with its price item
  where o.id = '60000000-0000-0000-0000-0000000000f4' and l.amount_cents = 22000 and p.code = 'addon_year_review' and l.description like 'Yearly review%'), 1::bigint, 'yearly review charged at the yearly price'); -- $220, yearly item
select tests.eq((select count(*) from public.term_reviews where offer_id = '60000000-0000-0000-0000-0000000000f4' and end_of_year), 1::bigint, 'yearly choice makes an end-of-year report'); -- yes
select tests.eq((select count(*) from public.progress_notices n join public.term_reviews r on r.id = n.review_id -- the tutor's notice
  where r.offer_id = '60000000-0000-0000-0000-0000000000f4' and n.kind = 'review_due' and n.title like 'End-of-year report to write%' and n.body like 'This is a yearly review%'), 1::bigint, 'tutor told it is a yearly review'); -- says so

-- A term review: the term price, and not an end-of-year report.
select tests.eq((select count(*) from public.billing_invoice_lines l -- the invoice line
  join public.term_review_offers o on o.invoice_id = l.invoice_id -- for the Term 3 offer
  join public.billing_price_items p on p.id = l.price_item_id -- with its price item
  where o.id = '60000000-0000-0000-0000-0000000000f3' and l.amount_cents = 12000 and p.code = 'term_review' and l.description like 'Term review%'), 1::bigint, 'term review charged at the term price'); -- $120, term item
select tests.eq((select count(*) from public.term_reviews where offer_id = '60000000-0000-0000-0000-0000000000f3' and not end_of_year), 1::bigint, 'term choice is not an end-of-year report'); -- no

-- ---------------------------------------------------------------------------
-- Tutor pay: 2 hours for a yearly review, 1 hour for a term review
-- ---------------------------------------------------------------------------
update public.term_reviews set status = 'approved', approved_at = now(), summary = 'A good year.', next_focus = 'Algebra.', recommendation = 'continue' -- CLG approves both reviews (once written)
  where offer_id in ('60000000-0000-0000-0000-0000000000f4', '60000000-0000-0000-0000-0000000000f3'); -- (the two above)
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- signs in as the owner
set role authenticated; -- the access rules apply
select public.billing_build_term_review_pay(:'today'::date - 1, :'today'::date + 1); -- works out term review pay
reset role; -- back to the test user
select tests.eq((select count(*) from public.billing_pay_lines l join public.term_reviews r on r.id = l.term_review_id -- the yearly review's pay line
  where r.offer_id = '60000000-0000-0000-0000-0000000000f4' and l.minutes = 120 and l.amount_cents = 8000 and l.note like '%yearly review%'), 1::bigint, 'yearly review paid 2 hours'); -- 2 hr at $40
select tests.eq((select count(*) from public.billing_pay_lines l join public.term_reviews r on r.id = l.term_review_id -- the term review's pay line
  where r.offer_id = '60000000-0000-0000-0000-0000000000f3' and l.minutes = 60 and l.amount_cents = 4000 and l.note like '%term review%'), 1::bigint, 'term review paid 1 hour'); -- 1 hr at $40

-- ---------------------------------------------------------------------------
-- Work and reports: a school learning plan comes from the family
-- ---------------------------------------------------------------------------
select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- signs in as tutor T1
set role authenticated; -- the access rules apply
insert into storage.objects (bucket_id, name) values ('learning-evidence', :'cara' || '/school-plan-tutor.pdf'); -- uploads a file into Cara's folder
select tests.fails(format($$insert into public.learning_evidence (student_id, kind, title, file_path, file_type, uploaded_by_role) values (%L, 'school_plan', 'School plan', %L, 'application/pdf', 'tutor')$$, :'cara', :'cara' || '/school-plan-tutor.pdf'), 'tutor adds a school learning plan'); -- refused
reset role; -- back to the test user
select tests.claims('00000000-0000-0000-0000-000000000001'); -- signs in as parent P1
set role authenticated; -- the access rules apply
insert into storage.objects (bucket_id, name) values ('learning-evidence', :'cara' || '/school-plan.pdf'); -- uploads a file into Cara's folder
insert into public.learning_evidence (student_id, kind, title, file_path, file_type, uploaded_by_role) -- records it as a school learning plan:
  values (:'cara', 'school_plan', 'One plan from school', :'cara' || '/school-plan.pdf', 'application/pdf', 'parent'); -- (its name, path and type)
reset role; -- back to the test user
select tests.eq((select count(*) from public.learning_evidence where student_id = :'cara' and kind = 'school_plan' and uploaded_by_role = 'parent'), 1::bigint, 'parent adds a school learning plan'); -- saved

-- Throws away everything this test did.
rollback;
\echo '  yearly review choice: all checks passed'
