-- Summary: checks the add-ons shop (Carla's notes, 3 Dec 2026; plan
-- approved 4 Dec 2026 with ongoing add-ons paid on their own):
--   * nothing can be bought while the shop is switched off;
--   * only the person who pays can buy (not another parent or a tutor), and
--     only they and CLG's admins can see the orders;
--   * a one-off add-on makes one invoice, and once paid it goes to CLG's
--     admins to deliver, who mark it delivered;
--   * an ongoing add-on paid weekly gives access once paid, renews with a
--     new invoice before the paid week ends (with a notice), and ends after
--     14 days unpaid;
--   * per term: bought part way through a term it costs the weeks left at
--     the weekly price (never more than a term) and runs to the day before
--     next term;
--   * cancelling stops it at the end of the paid period, and cancelling an
--     unpaid order cancels its invoice;
--   * an add-on that is free for everyone (study plans today) is not sold.
-- Reuses the earlier scheduling tests' people: parent Paula (...03) and her
-- son Sam Three, tutor T3 (...13), parent Pete (...04, not Sam's parent)
-- and the owner admin (...a0). Everything is rolled back.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- Runs the change again (and twice), to check it is safe to run more than once.
\ir ../migrations/20261204400100_add_ons_shop.sql
\ir ../migrations/20261204400100_add_ons_shop.sql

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
insert into public.billing_accounts (family_id, bill_payer_id, plan) values (:'fam', '00000000-0000-0000-0000-000000000003', 'weekly') -- Paula pays, weekly
on conflict (family_id) do update set bill_payer_id = excluded.bill_payer_id; -- (set up here if not already)
update public.billing_settings set add_ons_shop_from = null; -- starts switched off
delete from public.billing_school_periods where state = (select state from public.students where id = :'sam'); -- clears Sam's state's term dates, so the test sets its own:
insert into public.billing_school_periods (state, name, kind, starts_on, ends_on) -- a term that started 2 weeks ago and ends in 6 weeks, then the next term
select s.state, v.name, 'term', v.starts_on, v.ends_on from public.students s, (values -- (for Sam's state)
  ('This term', date :'today' - 14, date :'today' + 41), -- this term (6 weeks left, counting today)
  ('Next term', date :'today' + 56, date :'today' + 125)) v(name, starts_on, ends_on) -- next term, after 2 weeks of holidays
where s.id = :'sam'; -- (Sam's record)

-- ---------------------------------------------------------------------------
-- Switched off, and who can buy
-- ---------------------------------------------------------------------------
select tests.claims('00000000-0000-0000-0000-000000000003', 'aal1'); -- signs in as Paula
set role authenticated; -- the access rules apply
select tests.refused_with(format('select public.shop_buy(%L, %L, %L)', :'sam', 'holiday_pack', 'once'), 'not open yet', 'nothing can be bought while the shop is off'); -- refused
select tests.eq((select (public.shop_offer() ->> 'open')::boolean)::int::bigint, 0::bigint, 'the page is told the shop is closed'); -- closed
reset role; -- back to the test user
update public.billing_settings set add_ons_shop_from = date :'today'; -- opens the shop today
select tests.claims('00000000-0000-0000-0000-000000000004', 'aal1'); -- signs in as Pete (not Sam's parent)
set role authenticated; -- the access rules apply
select tests.refused_with(format('select public.shop_buy(%L, %L, %L)', :'sam', 'holiday_pack', 'once'), 'Only the person who pays', 'another parent cannot buy'); -- refused
reset role; -- back to the test user
select tests.claims('00000000-0000-0000-0000-000000000013', 'aal1'); -- signs in as tutor T3
set role authenticated; -- the access rules apply
select tests.refused_with(format('select public.shop_buy(%L, %L, %L)', :'sam', 'holiday_pack', 'once'), 'Only the person who pays', 'a tutor cannot buy'); -- refused
select tests.eq((select count(*) from public.billing_shop_items), 13::bigint, 'anyone signed in sees the add-ons list'); -- the list is open
reset role; -- back to the test user

-- ---------------------------------------------------------------------------
-- A one-off add-on
-- ---------------------------------------------------------------------------
select tests.claims('00000000-0000-0000-0000-000000000003', 'aal1'); -- signs in as Paula
set role authenticated; -- the access rules apply
select tests.eq((select (public.shop_offer() ->> 'open')::boolean)::int::bigint, 1::bigint, 'the page is told the shop is open'); -- open
select tests.eq((select count(*) from jsonb_array_elements(public.shop_offer() -> 'items') e where e ->> 'code' = 'study_plan'), 0::bigint, 'an add-on free for everyone is not offered'); -- study plans left out
select tests.eq((select count(*) from jsonb_array_elements(public.shop_offer() -> 'items') e where e ->> 'code' = 'question_sheets' and (e ->> 'term')::int = 9000), 1::bigint, 'the offer shows each price'); -- prices
-- Paula buys one holiday pack for Sam.
select public.shop_buy(:'sam', 'holiday_pack', 'once') as pack \gset
select tests.refused_with(format('select public.shop_buy(%L, %L, %L)', :'sam', 'materials', 'week'), 'name the subject', 'materials needs a subject'); -- refused
select tests.refused_with(format('select public.shop_buy(%L, %L, %L)', :'sam', 'question_sheets', 'once'), 'how often to pay', 'an ongoing add-on needs weekly, per term or yearly'); -- refused
select tests.refused_with(format('select public.shop_buy(%L, %L, %L)', :'sam', 'study_plan', 'week'), 'not for sale', 'an add-on free for everyone is not sold'); -- refused (study plans are free today)
select tests.eq((select count(*) from public.billing_shop_orders where id = :'pack' and status = 'waiting'), 1::bigint, 'Paula sees her order, waiting to be paid'); -- her own order
reset role; -- back to the test user
-- Finds the holiday pack's invoice.
select i.id as pack_inv from public.billing_shop_order_invoices oi join public.billing_invoices i on i.id = oi.invoice_id where oi.order_id = :'pack' \gset
select tests.eq((select count(*) from public.billing_invoices where id = :'pack_inv' and kind = 'add_on' and status = 'open' and total_cents = 3500 and due_on = date :'today'), 1::bigint, 'one invoice for $35, due today'); -- the invoice
update public.billing_invoices set status = 'paid' where id = :'pack_inv'; -- now it is paid
select tests.eq((select count(*) from public.billing_shop_orders where id = :'pack' and status = 'to_deliver'), 1::bigint, 'once paid, CLG needs to deliver it'); -- to deliver
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-0000000000a0' and title = 'Add-on to deliver'), 1::bigint, 'the owner is told to deliver it'); -- the admin to-do
select tests.claims('00000000-0000-0000-0000-000000000003', 'aal1'); -- signs in as Paula
set role authenticated; -- the access rules apply
select tests.refused_with(format('select public.shop_mark_delivered(%L)', :'pack'), 'Only CLG admins', 'a parent cannot mark it delivered'); -- refused
reset role; -- back to the test user
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- signs in as the owner
set role authenticated; -- the access rules apply
select public.shop_mark_delivered(:'pack', 'Emailed the pack'); -- marks it delivered
select tests.eq((select count(*) from public.billing_shop_orders where id = :'pack' and status = 'delivered' and delivered_by is not null), 1::bigint, 'the owner marks it delivered'); -- delivered
reset role; -- back to the test user

-- ---------------------------------------------------------------------------
-- An ongoing add-on, paid weekly
-- ---------------------------------------------------------------------------
select tests.claims('00000000-0000-0000-0000-000000000003', 'aal1'); -- signs in as Paula
set role authenticated; -- the access rules apply
-- Paula buys weekly question sheets, paid each week.
select public.shop_buy(:'sam', 'question_sheets', 'week') as sheets \gset
select tests.refused_with(format('select public.shop_buy(%L, %L, %L)', :'sam', 'question_sheets', 'year'), 'already has this add-on', 'the same add-on cannot be bought twice'); -- refused
reset role; -- back to the test user
select tests.eq(private.has_add_on('question_sheets', :'sam')::int::bigint, 0::bigint, 'no access before it is paid'); -- not yet
update public.billing_invoices i set status = 'paid' from public.billing_shop_order_invoices oi where oi.invoice_id = i.id and oi.order_id = :'sheets'; -- pays the first week
select tests.eq((select count(*) from public.billing_shop_orders where id = :'sheets' and status = 'active' and paid_until = date :'today' + 6), 1::bigint, 'once paid it is running, paid for 7 days'); -- running
select tests.eq(private.has_add_on('question_sheets', :'sam')::int::bigint, 1::bigint, 'access is added once paid'); -- access
select tests.eq((select count(*) from public.add_on_members where add_on = 'question_sheets' and student_id = :'sam' and ends_on = date :'today' + 6), 1::bigint, 'access runs to the end of the paid week'); -- until the paid day

-- Renewal 2 days before the paid week ends.
select tests.claims(null); -- acts as the database itself (the daily run)
select public.billing_run_shop(date :'today' + 3); -- 3 days before: not yet
select tests.eq((select count(*) from public.billing_shop_order_invoices where order_id = :'sheets'), 1::bigint, 'no renewal more than 2 days early'); -- still one
select public.billing_run_shop(date :'today' + 5); -- 1 day before the paid week ends
select tests.eq((select count(*) from public.billing_shop_order_invoices oi join public.billing_invoices i on i.id = oi.invoice_id
  where oi.order_id = :'sheets' and oi.period_start = date :'today' + 7 and i.due_on = date :'today' + 7 and i.total_cents = 1000), 1::bigint, 'the next week is invoiced, due when it starts'); -- the renewal
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-000000000003' and title = 'Add-on renewing'), 1::bigint, 'Paula is told it is renewing'); -- the notice
select public.billing_run_shop(date :'today' + 5); -- runs again the same day
select tests.eq((select count(*) from public.billing_shop_order_invoices where order_id = :'sheets'), 2::bigint, 'running again makes no second renewal'); -- still two

-- Unpaid for 14 days: it ends.
select public.billing_run_shop(date :'today' + 22); -- 15 days after the renewal was due
select tests.eq((select count(*) from public.billing_shop_orders where id = :'sheets' and status = 'ended'), 1::bigint, 'unpaid for 14 days, it ends'); -- ended
select tests.eq((select count(*) from public.billing_shop_order_invoices oi join public.billing_invoices i on i.id = oi.invoice_id where oi.order_id = :'sheets' and i.status = 'void'), 1::bigint, 'and the unpaid invoice is cancelled'); -- void
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-000000000003' and title = 'Add-on ended'), 1::bigint, 'Paula is told it ended'); -- the notice

-- ---------------------------------------------------------------------------
-- Per term, bought part way through a term, then cancelled
-- ---------------------------------------------------------------------------
select tests.claims('00000000-0000-0000-0000-000000000003', 'aal1'); -- signs in as Paula
set role authenticated; -- the access rules apply
-- Paula buys things to do at home, paid per term.
select public.shop_buy(:'sam', 'home_activities', 'term') as home \gset
reset role; -- back to the test user
select tests.eq((select count(*) from public.billing_shop_order_invoices oi join public.billing_invoices i on i.id = oi.invoice_id
  where oi.order_id = :'home' and i.total_cents = 6000 and oi.period_end = date :'today' + 55), 1::bigint, 'part way through a term: 6 weeks at $10, to the day before next term'); -- the first part term
update public.billing_invoices i set status = 'paid' from public.billing_shop_order_invoices oi where oi.invoice_id = i.id and oi.order_id = :'home'; -- pays it
select tests.claims('00000000-0000-0000-0000-000000000003', 'aal1'); -- signs in as Paula
set role authenticated; -- the access rules apply
select public.shop_cancel(:'home'); -- cancels it
select tests.eq((select count(*) from public.billing_shop_orders where id = :'home' and status = 'cancelling'), 1::bigint, 'cancelled: it stops at the end of the paid term'); -- stopping
reset role; -- back to the test user
select tests.claims(null); -- acts as the database itself (the daily run)
select tests.eq(private.has_add_on('home_activities', :'sam')::int::bigint, 1::bigint, 'access stays until the paid term ends'); -- still has it
select public.billing_run_shop(date :'today' + 50); -- near the end of the paid term
select tests.eq((select count(*) from public.billing_shop_order_invoices where order_id = :'home'), 1::bigint, 'a cancelled add-on does not renew'); -- no renewal
select public.billing_run_shop(date :'today' + 56); -- the day after the paid term
select tests.eq((select count(*) from public.billing_shop_orders where id = :'home' and status = 'ended'), 1::bigint, 'it ends once the paid term is over'); -- ended

-- Cancelling before paying cancels the invoice.
select tests.claims('00000000-0000-0000-0000-000000000003', 'aal1'); -- signs in as Paula
set role authenticated; -- the access rules apply
-- Paula buys a practice exam.
select public.shop_buy(:'sam', 'practice_exam', 'once') as exam \gset
select public.shop_cancel(:'exam'); -- cancels it before paying
reset role; -- back to the test user
select tests.eq((select count(*) from public.billing_shop_orders o join public.billing_shop_order_invoices oi on oi.order_id = o.id join public.billing_invoices i on i.id = oi.invoice_id
  where o.id = :'exam' and o.status = 'ended' and i.status = 'void'), 1::bigint, 'cancelling before paying ends it and cancels the invoice'); -- ended and void

-- ---------------------------------------------------------------------------
-- Who can see orders, and who runs the daily step
-- ---------------------------------------------------------------------------
select tests.claims('00000000-0000-0000-0000-000000000004', 'aal1'); -- signs in as Pete
set role authenticated; -- the access rules apply
select tests.eq((select count(*) from public.billing_shop_orders where family_id = :'fam'), 0::bigint, 'another parent sees none of the orders'); -- none
select tests.refused_with('select public.billing_run_shop()', 'Only the owner or a Finance admin', 'a parent cannot run the daily step'); -- refused
reset role; -- back to the test user
select tests.claims('00000000-0000-0000-0000-000000000013', 'aal1'); -- signs in as tutor T3
set role authenticated; -- the access rules apply
select tests.eq((select count(*) from public.billing_shop_orders where family_id = :'fam'), 0::bigint, 'the tutor sees none of the orders'); -- none
reset role; -- back to the test user
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- signs in as the owner
set role authenticated; -- the access rules apply
select tests.eq((select count(*) from public.billing_shop_orders where family_id = :'fam'), 4::bigint, 'the owner sees all the orders'); -- all four
reset role; -- back to the test user

-- Throws away everything this test did.
rollback;
\echo '  add-ons shop: all checks passed'
