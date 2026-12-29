-- Summary: tests that a cancellation saved in quiet hours counts from its
-- real time (Carla, 29 Dec 2026, "Use the real time"; this replaces the
-- 22 Nov 2026 rule that counted it from 5am). Earlier billing tests put
-- back older billing files, so this applies the make-up credit rules, the
-- waiver, the old 5am change and then the new change again first. Reuses
-- Cara One (from access_rules.test.sql) and tutor T1 (...11).
-- Checks: the moment something counts from, family credit for a cancel
-- saved late at night, and that a daytime cancel is unchanged.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Runs the make-up credit rules again (earlier billing tests put back older ones).
\ir ../migrations/20261118100300_makeup_cancel_pay_rules.sql
-- Runs the waiver change again (it holds the newest family credit rules).
\ir ../migrations/20261118410100_late_cancel_waiver.sql
-- Runs the old 5am change again (it holds the notice rules that use the shared moment).
\ir ../migrations/20261124711000_quiet_hours_count_from_5am.sql
-- Runs the change being tested.
\ir ../migrations/20261229300100_quiet_hours_personal_real_time.sql
-- Runs it a second time, to check it is safe to run more than once.
\ir ../migrations/20261229300100_quiet_hours_personal_real_time.sql

begin; -- Starts a change that is undone at the end, so nothing is left behind.
select tests.claims(null); -- Signs out, so no one is signed in.
-- Keeps Cara's student id as cara.
select id as cara from public.students where full_name = 'Cara One' \gset

-- 1. When something counts from: always the real time.
select tests.eq((select count(*) from (select 1 where private.counts_from(timestamp '2027-03-10 23:00' at time zone 'Australia/Adelaide') = timestamp '2027-03-10 23:00' at time zone 'Australia/Adelaide') x), 1, '11pm counts from 11pm'); -- Checks: late at night is not moved.
select tests.eq((select count(*) from (select 1 where private.counts_from(timestamp '2027-03-11 01:30' at time zone 'Australia/Adelaide') = timestamp '2027-03-11 01:30' at time zone 'Australia/Adelaide') x), 1, '1:30am counts from 1:30am'); -- Checks: early morning is not moved.
select tests.eq((select count(*) from (select 1 where private.counts_from(timestamp '2027-03-11 14:00' at time zone 'Australia/Adelaide') = timestamp '2027-03-11 14:00' at time zone 'Australia/Adelaide') x), 1, '2pm is unchanged'); -- Checks: daytime is not moved.
select tests.eq((select count(*) from (select 1 where private.counts_from(null) is null) x), 1, 'no time stays no time'); -- Checks: a missing time stays missing.

-- 2. Family credit for a cancel saved late at night uses the real notice.
-- A 6am session cancelled at 11pm the night before: 7 hr real notice: half credit (Carla's example).
select tests.eq(private.billing_cancel_credit_percent(timestamp '2027-03-11 06:00' at time zone 'Australia/Adelaide', timestamp '2027-03-10 23:00' at time zone 'Australia/Adelaide', 'family', 'cancelled'), 50, '6am session cancelled at 11pm: 7 hr notice, half credit'); -- Checks: real notice.
-- A 6:30am session cancelled at 1am: 5.5 hr real notice: half credit.
select tests.eq(private.billing_cancel_credit_percent(timestamp '2027-03-11 06:30' at time zone 'Australia/Adelaide', timestamp '2027-03-11 01:00' at time zone 'Australia/Adelaide', 'family', 'cancelled'), 50, '6:30am session cancelled at 1am: 5.5 hr notice, half credit'); -- Checks: real notice.
-- A 6:30am session cancelled at 5am: 1.5 hr real notice: no credit.
select tests.eq(private.billing_cancel_credit_percent(timestamp '2027-03-11 06:30' at time zone 'Australia/Adelaide', timestamp '2027-03-11 05:00' at time zone 'Australia/Adelaide', 'family', 'cancelled'), 0, '6:30am session cancelled at 5am: under 2 hr, no credit'); -- Checks: under 2 hours.
-- A 4pm session cancelled the day before at 7pm: 21 hr: half credit, as before.
select tests.eq(private.billing_cancel_credit_percent(timestamp '2027-03-11 16:00' at time zone 'Australia/Adelaide', timestamp '2027-03-10 19:00' at time zone 'Australia/Adelaide', 'family', 'cancelled'), 50, 'a daytime cancel is measured as before'); -- Checks: daytime unchanged.
-- CLG or the tutor cancelling still gives full credit, whatever the time.
select tests.eq(private.billing_cancel_credit_percent(timestamp '2027-03-11 06:30' at time zone 'Australia/Adelaide', timestamp '2027-03-11 06:00' at time zone 'Australia/Adelaide', 'tutor', 'cancelled'), 100, 'a tutor cancel still gives the family full credit'); -- Checks: tutor cancel.

-- 3. The session-level credit (with make-up times) uses the same moment.
insert into public.sessions (id, student_id, tutor_id, family_id, subject, level_kind, delivery, starts_at, ends_at, status, cancelled_at, cancelled_by_role) -- Adds a cancelled session:
select '00000000-0000-0000-0000-0000000e5a01', s.id, '00000000-0000-0000-0000-000000000011', s.family_id, 'General Maths', 'school', 'online', -- for Cara with T1,
       timestamp '2027-03-11 06:30' at time zone 'Australia/Adelaide', timestamp '2027-03-11 07:30' at time zone 'Australia/Adelaide', -- 6:30 to 7:30am,
       'cancelled', timestamp '2027-03-11 01:00' at time zone 'Australia/Adelaide', 'family' -- cancelled by the family at 1am
from public.students s where s.id = :'cara'; -- (using Cara's family)
select tests.eq(private.billing_session_credit_percent('00000000-0000-0000-0000-0000000e5a01'), 50, 'session credit: cancelled at 1am for 6:30am is 5.5 hr notice, half credit'); -- Checks: half credit.

-- 4. Every rule that measures notice now uses the moment it counts from.
select tests.eq((select count(*) from pg_proc where prosrc like '%private.counts_from(%' and proname in ('billing_cancel_credit_percent', 'billing_session_credit_percent', 'billing_build_pay', 'billing_log_my_hours', 'my_no_show_sessions')), 5, 'all five notice rules count from the end of quiet hours'); -- Checks: all five changed.

rollback; -- Undoes everything this test added.
\echo '  quiet_hours_cancel_real_time: all checks passed'
