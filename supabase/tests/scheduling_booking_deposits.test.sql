-- Summary: checks the booking deposit (Carla's notes and pricing document,
-- 3 Dec 2026):
--   * nothing happens while it is switched off (no start date);
--   * a student who was already with CLG before the start date pays none;
--   * a new student on a weekly plan gets one deposit invoice for 2 weeks
--     of sessions, the person who pays is told, and running again makes no
--     second one;
--   * only the person who pays and Finance can see it (never the tutor or
--     another parent);
--   * an overdue deposit puts the family on hold like a session invoice;
--   * once paid it is held, and it stays held while more than 2 weeks of
--     sessions are left;
--   * with 2 weeks or less left it becomes credit for the last sessions;
--   * a family that stops with less than 2 weeks' notice loses it, and the
--     owner is told;
--   * if CLG stops the sessions, it all comes back as credit;
--   * an unpaid deposit for a student whose sessions all stopped is
--     cancelled, invoice and all.
-- Reuses the earlier scheduling tests' people: parent Paula (...03) and her
-- son Sam Three, tutor T3 (...13), parent P4 (...04, not Sam's parent) and
-- the owner admin (...a0). Everything is rolled back.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- Earlier tests run older billing files again, which put back an older
-- overdue payment check; running the 3 Dec update restores today's version.
\ir ../migrations/20261203500100_move_sessions_payment_timing.sql
-- Runs the change again (and twice), to check it is safe to run more than once.
\ir ../migrations/20261204100100_booking_deposits.sql
\ir ../migrations/20261204100100_booking_deposits.sql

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
select id as sam, family_id as fam from public.students where full_name = 'Sam Three' \gset
select id as bk from public.bookings where student_id = :'sam' and status = 'confirmed' order by confirmed_at desc limit 1 \gset
select id as old_bk from public.bookings where student_id = :'sam' and status = 'ended' order by ended_at desc limit 1 \gset
update public.bookings set status = 'declined' where student_id = :'sam' and status = 'requested'; -- no bookings waiting for an answer
insert into public.billing_accounts (family_id, bill_payer_id, plan) values (:'fam', '00000000-0000-0000-0000-000000000003', 'weekly') -- Paula pays, weekly
on conflict (family_id) do update set bill_payer_id = excluded.bill_payer_id, plan = 'weekly', paused = false; -- (set up here if not already)
update public.billing_settings set booking_deposit_from = null, booking_deposit_weeks = 2; -- starts switched off
-- Sam's weekly session price (1 hour at the family's school rate), for the checks below.
select round(r.hourly_cents * private.billing_minutes(60) / 60.0)::int as week from private.billing_rate(:'fam', 'school') r \gset

-- ---------------------------------------------------------------------------
-- Switched off: nothing happens
-- ---------------------------------------------------------------------------
select public.billing_run_booking_deposits(); -- runs the daily step
select tests.eq((select count(*) from public.billing_booking_deposits where student_id = :'sam'), 0::bigint, 'no deposit while it is switched off'); -- none

-- ---------------------------------------------------------------------------
-- Switched on: a student already with CLG before the start date pays none
-- ---------------------------------------------------------------------------
update public.billing_settings set booking_deposit_from = private.billing_today(); -- switched on from today
update public.bookings set confirmed_at = now() - interval '30 days' where id = :'old_bk'; -- Sam had a booking running before the start date
select public.billing_run_booking_deposits(); -- runs the daily step
select tests.eq((select count(*) from public.billing_booking_deposits where student_id = :'sam'), 0::bigint, 'a student already with CLG pays no deposit'); -- none

-- ---------------------------------------------------------------------------
-- A new student: one deposit invoice for 2 weeks of sessions
-- ---------------------------------------------------------------------------
update public.bookings set confirmed_at = now() where id = :'old_bk'; -- now Sam is new (no booking before the start date)
select public.billing_run_booking_deposits(); -- runs the daily step
select tests.eq((select count(*) from public.billing_booking_deposits where student_id = :'sam' and status = 'invoiced'
  and amount_cents = 2 * :week and weeks = 2 and booking_id = :'bk'), 1::bigint, 'a new student gets a deposit for 2 weeks of sessions'); -- one, the right amount
select invoice_id as inv from public.billing_booking_deposits where student_id = :'sam' \gset
select tests.eq((select count(*) from public.billing_invoices where id = :'inv' and kind = 'deposit' and status = 'open'
  and total_cents = 2 * :week and gst_cents = 0 and due_on <= private.billing_today() + 3), 1::bigint, 'the deposit invoice is open, GST-free and due within 3 days'); -- the invoice
select tests.eq((select count(*) from public.billing_invoice_lines where invoice_id = :'inv' and description like 'Booking deposit for Sam:%'), 1::bigint, 'the invoice line says what it is'); -- its line
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-000000000003' and kind = 'booking_deposit'
  and title = 'Booking deposit' and body like '%last 2 weeks%' and body not like '%''t %'), 1::bigint, 'the person who pays is told how it works'); -- Paula's notice
select public.billing_run_booking_deposits(); -- runs the daily step again
select tests.eq((select count(*) from public.billing_booking_deposits where student_id = :'sam'), 1::bigint, 'running again makes no second deposit'); -- still one

-- ---------------------------------------------------------------------------
-- Who can see it
-- ---------------------------------------------------------------------------
select tests.claims('00000000-0000-0000-0000-000000000003', 'aal2'); -- signs in as Paula (she pays)
set role authenticated; -- the access rules apply
select tests.eq((select count(*) from public.billing_booking_deposits where student_id = :'sam'), 1::bigint, 'the person who pays sees the deposit'); -- she sees it
reset role; -- back to the test user
select tests.claims('00000000-0000-0000-0000-000000000013', 'aal2'); -- signs in as tutor T3
set role authenticated; -- the access rules apply
select tests.eq((select count(*) from public.billing_booking_deposits), 0::bigint, 'the tutor never sees a deposit'); -- no money details
reset role; -- back to the test user
select tests.claims('00000000-0000-0000-0000-000000000004', 'aal2'); -- signs in as parent P4 (another family)
set role authenticated; -- the access rules apply
select tests.eq((select count(*) from public.billing_booking_deposits), 0::bigint, 'another parent never sees a deposit'); -- nothing
select tests.refused_with('select public.billing_run_booking_deposits()', 'Only the owner or a Finance admin', 'a parent cannot run deposits'); -- refused
reset role; -- back to the test user
select tests.claims(null); -- the database itself again

-- ---------------------------------------------------------------------------
-- An overdue deposit puts the family on hold
-- ---------------------------------------------------------------------------
update public.billing_invoices set due_on = private.billing_today() - 1 where id = :'inv'; -- the deposit is overdue
select tests.eq(private.billing_should_pause(:'fam', private.billing_today())::int::bigint, 1::bigint, 'an overdue deposit puts the family on hold'); -- on hold
update public.billing_invoices set status = 'paid' where id = :'inv'; -- now it is paid
select tests.eq(private.billing_should_pause(:'fam', private.billing_today())::int::bigint, 0::bigint, 'a paid deposit does not'); -- not on hold

-- ---------------------------------------------------------------------------
-- Paid: held while more than 2 weeks of sessions are left
-- ---------------------------------------------------------------------------
select public.billing_run_booking_deposits(); -- runs the daily step
select tests.eq((select count(*) from public.billing_booking_deposits where student_id = :'sam' and status = 'held' and held_at is not null), 1::bigint, 'a paid deposit is held'); -- held
select max((starts_at at time zone 'Australia/Adelaide')::date) as last_day from public.sessions where student_id = :'sam' and status = 'scheduled' \gset
select public.billing_run_booking_deposits((:'last_day'::date - 15)); -- runs on the day with 15 days left
select tests.eq((select count(*) from public.billing_booking_deposits where student_id = :'sam' and status = 'held'), 1::bigint, 'still held with more than 2 weeks left'); -- still held

-- ---------------------------------------------------------------------------
-- 2 weeks or less left: it becomes credit for the last sessions
-- ---------------------------------------------------------------------------
select public.billing_run_booking_deposits((:'last_day'::date - 14)); -- runs on the day with 14 days left
select tests.eq((select count(*) from public.billing_booking_deposits d join public.billing_credits c on c.id = d.credit_id
  where d.student_id = :'sam' and d.status = 'used' and c.kind = 'booking_deposit' and c.amount_cents = 2 * :week and c.family_id = :'fam'), 1::bigint, 'it becomes credit for the last 2 weeks'); -- used as credit
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-000000000003' and kind = 'booking_deposit'
  and title = 'Your booking deposit is now credit'), 1::bigint, 'the person who pays is told it is now credit'); -- Paula's notice
select tests.eq((select count(*) from public.session_notices where kind = 'staff_alert' and title = 'Booking deposit credit to check'), 0::bigint, 'no refund check while sessions are still to be invoiced'); -- nothing for Finance

-- ---------------------------------------------------------------------------
-- The family stops with under 2 weeks' notice: CLG keeps it
-- ---------------------------------------------------------------------------
insert into public.billing_booking_deposits (family_id, student_id, booking_id, weeks, amount_cents, status, held_at, created_at) -- a second held deposit, paid yesterday
values (:'fam', :'sam', :'bk', 2, 2 * :week, 'held', now() - interval '1 day', now() - interval '1 day'); -- (as if Sam had booked again)
select id as dep2 from public.billing_booking_deposits where student_id = :'sam' and status = 'held' \gset
insert into public.sessions (booking_id, student_id, tutor_id, family_id, subject, level_kind, delivery, starts_at, ends_at) -- a session in 3 days
select :'bk', :'sam', '00000000-0000-0000-0000-000000000013', :'fam', 'General Maths', 'school', 'online', -- for Sam's booking, with T3, online,
       date_trunc('hour', now()) + interval '3 days 7 minutes', date_trunc('hour', now()) + interval '3 days 67 minutes'; -- in 3 days, for an hour
select tests.claims('00000000-0000-0000-0000-000000000003', 'aal2'); -- signs in as Paula
set role authenticated; -- the access rules apply
select public.cancel_booking(:'bk', 'We are stopping lessons'); -- she stops the booking straight away
reset role; -- back to the test user
select tests.claims(null); -- the database itself again
select public.billing_run_booking_deposits(); -- runs the daily step
select tests.eq((select count(*) from public.billing_booking_deposits where id = :'dep2' and status = 'kept' and credit_id is null), 1::bigint, 'stopping with under 2 weeks'' notice: CLG keeps it'); -- kept
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-000000000003' and kind = 'booking_deposit'
  and title = 'Booking deposit kept' and body not like '%''t %'), 1::bigint, 'the person who pays is told why'); -- Paula's notice
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-0000000000a0' and kind = 'staff_alert'
  and title = 'Booking deposit kept'), 1::bigint, 'the owner is told'); -- the owner's notice

-- ---------------------------------------------------------------------------
-- CLG stops the sessions: it all comes back as credit
-- ---------------------------------------------------------------------------
update public.sessions set cancelled_by_role = 'admin' where booking_id = :'bk' and status = 'cancelled'; -- as if CLG had stopped them
update public.billing_booking_deposits set status = 'held', closed_at = null, note = null where id = :'dep2'; -- the deposit is held again
select public.billing_run_booking_deposits(); -- runs the daily step
select tests.eq((select count(*) from public.billing_booking_deposits d join public.billing_credits c on c.id = d.credit_id
  where d.id = :'dep2' and d.status = 'returned' and c.amount_cents = 2 * :week), 1::bigint, 'when CLG stops the sessions, it all comes back as credit'); -- returned
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-0000000000a0' and kind = 'staff_alert'
  and title = 'Booking deposit credit to check'), 1::bigint, 'with no sessions left to use it on, the owner is asked to refund it'); -- the owner's notice

-- ---------------------------------------------------------------------------
-- An unpaid deposit for a student whose sessions all stopped is cancelled
-- ---------------------------------------------------------------------------
select private.billing_program_invoice(:'fam', :'sam', 'deposit', 'booking_deposit', 'Booking deposit for Sam', 2 * :week, null, -- an unpaid deposit invoice
  private.billing_today() + 3, private.billing_today() + 3) as inv3 \gset
insert into public.billing_booking_deposits (family_id, student_id, weeks, amount_cents, invoice_id) values (:'fam', :'sam', 2, 2 * :week, :'inv3'); -- waiting to be paid
select public.billing_run_booking_deposits(); -- runs the daily step
select tests.eq((select count(*) from public.billing_booking_deposits where invoice_id = :'inv3' and status = 'void'), 1::bigint, 'the deposit is cancelled when the sessions stopped first'); -- cancelled
select tests.eq((select count(*) from public.billing_invoices where id = :'inv3' and status = 'void'), 1::bigint, 'and so is its invoice'); -- invoice cancelled

-- Throws away everything this test did.
rollback;
\echo '  booking deposits: all checks passed'
