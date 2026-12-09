-- Summary: checks drafting feedback hours (Carla's notes, 3 Dec 2026;
-- hours confirmed 9 Dec 2026):
--   * a student with no program place and nothing bought has no time;
--   * a Year 12 student with a secured Student Success place has 20 hr, and
--     a Year 9 student 5 hr;
--   * a 5-hour block bought in the add-ons shop is added once paid, and the
--     order is marked delivered with no admin to-do;
--   * the tutor records feedback, it goes on their My pay hours, and it
--     comes off the balance; going past what is left is refused;
--   * a declined My pay entry gives the time back;
--   * only the owner or Finance can add hours; another parent sees nothing;
--     tutors must finish the drafting training first.
-- Reuses the earlier scheduling tests' people: parent Paula (...03) and her
-- son Sam Three, tutor T3 (...13), parent Pete (...04, not Sam's parent)
-- and the owner admin (...a0). Everything is rolled back.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- Runs the change again (and twice), to check it is safe to run more than once.
\ir ../migrations/20261209100100_drafting_hours.sql
\ir ../migrations/20261209100100_drafting_hours.sql

-- A test helper: checks a statement is refused with a message holding certain words.
create or replace function tests.refused_with(p_sql text, p_words text, p_label text) returns void -- takes the statement, the words and a label
language plpgsql as $f$ -- (a few steps)
begin -- start
  execute p_sql; -- runs the statement
  raise exception 'FAILED: % (it was allowed)', p_label; -- it should have been refused
exception when others then -- it was refused (or the line above raised):
  if sqlerrm like 'FAILED:%' or strpos(sqlerrm, p_words) = 0 then -- not refused, or refused for another reason:
    raise exception 'FAILED: % (message: %)', p_label, sqlerrm; -- says what happened
  end if; -- end of the check
end; -- finish
$f$; -- end of the helper

-- ---------------------------------------------------------------------------
-- Setting up
-- ---------------------------------------------------------------------------
select tests.claims(null); -- acts as the database itself while setting up
-- Finds Sam and his family.
select id as sam, family_id as fam from public.students where full_name = 'Sam Three' \gset
-- Today in Adelaide, for the dates below.
select private.billing_today() as today \gset
update public.students set year_level = 'Year 12' where id = :'sam'; -- Sam is in Year 12
delete from public.ssp_enrolments where student_id = :'sam'; -- no program place to start
update public.tutor_assignments set starts_on = date :'today' - 30, ends_on = null where tutor_id = '00000000-0000-0000-0000-000000000013' and student_id = :'sam'; -- T3 teaches Sam now
insert into public.billing_staff_pay (account_id, employment, school_rate_cents) values ('00000000-0000-0000-0000-000000000013', 'casual', 3385) -- T3 has a tutoring pay rate
on conflict (account_id) do update set school_rate_cents = 3385; -- (set here if not already)
insert into public.billing_accounts (family_id, bill_payer_id, plan) values (:'fam', '00000000-0000-0000-0000-000000000003', 'weekly') -- Paula pays
on conflict (family_id) do update set bill_payer_id = excluded.bill_payer_id; -- (set up here if not already)
update public.billing_settings set add_ons_shop_from = date :'today'; -- the shop is open
insert into public.training_modules (id, title, audience, stage, required, holds_matching, counts_toward_certified, minutes, status, position, needed_for) values -- a drafting module T3 has not done:
  ('40000000-0000-0000-0000-000000000001', 'Drafting test module', 'tutor', 'ongoing', false, false, true, 15, 'published', 990, 'drafting'); -- (needed before drafting work)

-- ---------------------------------------------------------------------------
-- The program's hours
-- ---------------------------------------------------------------------------
select tests.eq((select left_minutes from private.drafting_minutes(:'sam', extract(year from date :'today')::int))::bigint, 0::bigint, 'no program place and nothing bought: no time'); -- none
insert into public.ssp_enrolments (student_id, status) values (:'sam', 'secured'); -- Sam's program place is secured
select tests.eq((select program_minutes from private.drafting_minutes(:'sam', extract(year from date :'today')::int))::bigint, 1200::bigint, 'Year 12 in the program: 20 hr'); -- 20 hours
update public.students set year_level = 'Year 9' where id = :'sam'; -- (as if Sam were in Year 9)
select tests.eq((select program_minutes from private.drafting_minutes(:'sam', extract(year from date :'today')::int))::bigint, 300::bigint, 'Year 9 in the program: 5 hr'); -- 5 hours
update public.students set year_level = 'Year 12' where id = :'sam'; -- back to Year 12

-- ---------------------------------------------------------------------------
-- A 5-hour block bought in the shop
-- ---------------------------------------------------------------------------
select tests.claims('00000000-0000-0000-0000-000000000003', 'aal1'); -- signs in as Paula
set role authenticated; -- the access rules apply
-- Paula buys a 5-hour drafting block for Sam.
select public.shop_buy(:'sam', 'drafting_block', 'once') as block \gset
reset role; -- back to the test user
update public.billing_invoices i set status = 'paid' from public.billing_shop_order_invoices oi where oi.invoice_id = i.id and oi.order_id = :'block'; -- pays it
select tests.eq((select extra_minutes from private.drafting_minutes(:'sam', extract(year from date :'today')::int))::bigint, 300::bigint, 'the 5 hours are added once paid'); -- 5 hours added
select tests.eq((select count(*) from public.billing_shop_orders where id = :'block' and status = 'delivered'), 1::bigint, 'the order is marked delivered'); -- delivered
select tests.eq((select count(*) from public.session_notices where title = 'Add-on to deliver'), 0::bigint, 'no admin to-do for drafting hours'); -- no to-do
select tests.claims('00000000-0000-0000-0000-000000000003', 'aal1'); -- signs in as Paula
set role authenticated; -- the access rules apply
select tests.eq((select left_minutes from public.drafting_balance(:'sam'))::bigint, 1500::bigint, 'Paula sees 25 hr left'); -- her view
reset role; -- back to the test user
select tests.claims('00000000-0000-0000-0000-000000000004', 'aal1'); -- signs in as Pete (not Sam's parent)
set role authenticated; -- the access rules apply
select tests.eq((select count(*) from public.drafting_balance(:'sam')), 0::bigint, 'another parent sees no balance'); -- none
select tests.eq((select count(*) from public.billing_drafting_hours where student_id = :'sam'), 0::bigint, 'another parent sees no hours'); -- none
select tests.refused_with(format('select public.drafting_add_hours(%L, 60, %L)', :'sam', 'Goodwill'), 'Only the owner or a Finance admin', 'a parent cannot add hours'); -- refused
reset role; -- back to the test user

-- ---------------------------------------------------------------------------
-- The tutor records feedback
-- ---------------------------------------------------------------------------
select tests.claims('00000000-0000-0000-0000-000000000013', 'aal2'); -- signs in as tutor T3
set role authenticated; -- the access rules apply
select tests.refused_with(format('select public.drafting_log(%L, %L, 60, %L)', :'sam', :'today', 'Essay draft'), 'drafting training', 'a tutor must finish the drafting training first'); -- refused
reset role; -- back to the test user
update public.training_modules set needed_for = null where needed_for = 'drafting'; -- (as if T3 had finished the drafting modules)
select tests.claims('00000000-0000-0000-0000-000000000013', 'aal2'); -- signs in as tutor T3
set role authenticated; -- the access rules apply
-- T3 records 2 hours of feedback on Sam's essay.
select public.drafting_log(:'sam', :'today', 120, 'English essay, second draft') as use1 \gset
select tests.eq((select left_minutes from public.drafting_balance(:'sam'))::bigint, 1380::bigint, 'the 2 hours come off the balance'); -- 23 hours left
select tests.refused_with(format('select public.drafting_log(%L, %L, 30, %L)', :'sam', (date :'today' + 1)::text, 'Essay draft'), 'within the last 60 days', 'a day in the future is refused'); -- refused
select tests.refused_with(format('select public.drafting_log(%L, %L, 20, %L)', :'sam', :'today', 'Essay draft'), '15-minute steps', 'time must be in 15-minute steps'); -- refused
reset role; -- back to the test user
select tests.eq((select count(*) from public.billing_hour_logs l join public.billing_drafting_uses u on u.hour_log_id = l.id
  where u.id = :'use1' and l.account_id = '00000000-0000-0000-0000-000000000013' and l.minutes = 120 and l.status = 'submitted' and l.work_category = 'set_work'), 1::bigint, 'it goes on the tutor''s My pay hours for approval'); -- the pay entry
insert into public.billing_drafting_uses (student_id, tutor_id, work_date, minutes, note) values (:'sam', '00000000-0000-0000-0000-000000000013', date :'today', 720, 'Earlier drafts'), -- uses up most of the rest (in 12-hour entries)
  (:'sam', '00000000-0000-0000-0000-000000000013', date :'today', 600, 'Earlier drafts'); -- (leaving 1 hour)
select tests.claims('00000000-0000-0000-0000-000000000013', 'aal2'); -- signs in as tutor T3
set role authenticated; -- the access rules apply
select tests.refused_with(format('select public.drafting_log(%L, %L, 90, %L)', :'sam', :'today', 'Essay draft'), 'has 1 hr of drafting feedback left', 'going past what is left is refused'); -- refused
reset role; -- back to the test user

-- A declined My pay entry gives the time back.
update public.billing_hour_logs set status = 'declined' where id = (select hour_log_id from public.billing_drafting_uses where id = :'use1'); -- declined
select tests.eq((select left_minutes from private.drafting_minutes(:'sam', extract(year from date :'today')::int))::bigint, 180::bigint, 'a declined entry gives its 2 hours back'); -- 3 hours left

-- The owner adds an hour.
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- signs in as the owner
set role authenticated; -- the access rules apply
select public.drafting_add_hours(:'sam', 60, 'Goodwill for a late session'); -- adds an hour
select tests.eq((select left_minutes from public.drafting_balance(:'sam'))::bigint, 240::bigint, 'the owner adds an hour'); -- 4 hours left
select tests.eq((select count(*) from public.drafting_overview() where student_id = :'sam' and left_minutes = 240), 1::bigint, 'the owner sees Sam on the overview'); -- listed
reset role; -- back to the test user
select tests.claims('00000000-0000-0000-0000-000000000003', 'aal1'); -- signs in as Paula
set role authenticated; -- the access rules apply
select tests.refused_with('select * from public.drafting_overview()', 'Only CLG admins', 'a parent cannot see the overview'); -- refused
reset role; -- back to the test user

-- Throws away everything this test did.
rollback;
\echo '  drafting hours: all checks passed'
