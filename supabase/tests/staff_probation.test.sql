-- Summary: tests for staff probation tracking (Carla, 20 Nov 2026; always
-- 3 months from 27 Dec 2026):
--   1. the daily run sets up probation records for new tutors and admin
--      staff (never the owner);
--   2. a tutor is NOT due early, however many sessions they complete; the
--      sessions still show as progress;
--   3. admin staff are NOT due early, however many hours they work;
--   4. anyone is due at 3 months, and the owner is reminded once;
--   5. the owner records passed, extended or ended, and an extension
--      reminds again on the new date;
--   6. only the owner can see or change probation records.
-- Reuses access_rules.test.sql people: owner Olive (...a0), operations admin
-- Sam (...b0), tutors T1 (...11) and T2 (...12), and Cara One (a learner).
-- Everything is rolled back.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- Runs the latest probation update again: it must be safe to run twice.
\ir ../migrations/20261227800100_probation_three_months_only.sql

-- Keeps today and Cara's student id.
select private.billing_today() as today, (select id from public.students where full_name = 'Cara One') as cara \gset

-- ---------------------------------------------------------------------------
-- 1. Setting up records
-- ---------------------------------------------------------------------------
-- T1 started 40 days ago, Sam (admin) 20 days ago, T2 a year ago, and the owner 10 days ago.
insert into public.billing_staff_pay (account_id, employment, school_rate_cents, admin_rate_cents, started_on) values -- pay details:
  ('00000000-0000-0000-0000-000000000011', 'casual', 3500, null, :'today'::date - 40), -- T1
  ('00000000-0000-0000-0000-0000000000b0', 'casual', null, 3500, :'today'::date - 20), -- Sam
  ('00000000-0000-0000-0000-000000000012', 'casual', 3500, null, :'today'::date - 365), -- T2
  ('00000000-0000-0000-0000-0000000000a0', 'casual', null, 3500, :'today'::date - 10) -- the owner
on conflict (account_id) do update set employment = excluded.employment, school_rate_cents = excluded.school_rate_cents, admin_rate_cents = excluded.admin_rate_cents, started_on = excluded.started_on; -- or update them if they already exist
delete from public.staff_probations; -- starts with no records
select tests.claims(null); -- clears who is signed in (acts as the daily run)
select tests.eq(public.staff_probation_daily(), 0, 'nobody is due on the first run'); -- runs the daily step
select tests.eq((select count(*) from public.staff_probations where account_id = '00000000-0000-0000-0000-000000000011' and kind = 'tutor'), 1::bigint, 'a new tutor gets a record'); -- T1
select tests.eq((select count(*) from public.staff_probations where account_id = '00000000-0000-0000-0000-0000000000b0' and kind = 'admin'), 1::bigint, 'new admin staff get a record'); -- Sam
select tests.eq((select count(*) from information_schema.columns where table_schema = 'public' and table_name = 'staff_probations' and column_name = 'target'), 0::bigint, 'records no longer hold a sessions or hours target'); -- the early-finish number is gone
select tests.eq((select count(*) from public.staff_probations where account_id = '00000000-0000-0000-0000-000000000012'), 0::bigint, 'someone who started a year ago is not set up'); -- T2
select tests.eq((select count(*) from public.staff_probations where account_id = '00000000-0000-0000-0000-0000000000a0'), 0::bigint, 'the owner is never set up'); -- the owner
select public.staff_probation_daily() as again \gset
-- (runs again: no duplicates)
select tests.eq((select count(*) from public.staff_probations), 2::bigint, 'running again adds no duplicates'); -- still two

-- ---------------------------------------------------------------------------
-- 2. A tutor with many sessions is not due early
-- ---------------------------------------------------------------------------
-- 35 completed sessions, one a day from 36 days ago, plus one cancelled.
insert into public.sessions (student_id, tutor_id, subject, level_kind, delivery, starts_at, ends_at, status) -- the sessions:
select :'cara', '00000000-0000-0000-0000-000000000011', 'General Maths', 'school', 'online', -- T1 with Cara, online,
       ((:'today'::date - 36 + g) + time '10:00') at time zone 'Australia/Adelaide', -- 10am each day,
       ((:'today'::date - 36 + g) + time '11:00') at time zone 'Australia/Adelaide', -- to 11am,
       'completed' -- completed
from generate_series(1, 35) g; -- 35 days in a row
insert into public.sessions (student_id, tutor_id, subject, level_kind, delivery, starts_at, ends_at, status, cancelled_at) -- a cancelled session (does not count):
values (:'cara', '00000000-0000-0000-0000-000000000011', 'General Maths', 'school', 'online', ((:'today'::date - 5) + time '15:00') at time zone 'Australia/Adelaide', ((:'today'::date - 5) + time '16:00') at time zone 'Australia/Adelaide', 'cancelled', now()); -- 5 days ago
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- signs in as the owner
set role authenticated; -- as a signed-in person, so the access rules apply
select tests.eq((select done from public.staff_probation_list() where account_id = '00000000-0000-0000-0000-000000000011')::bigint, 35, 'counts completed sessions only'); -- 35 so far
select tests.eq((select (state = 'on_track')::int from public.staff_probation_list() where account_id = '00000000-0000-0000-0000-000000000011'), 1, 'not due after 35 sessions in 40 days'); -- not early
select tests.eq((select (due_on = (:'today'::date - 40 + interval '3 months')::date)::int from public.staff_probation_list() where account_id = '00000000-0000-0000-0000-000000000011'), 1, 'due exactly 3 months after starting'); -- the 3-month date
select tests.eq(public.staff_probation_due_count(), 0, 'nobody due for the side menu'); -- the menu number
reset role; -- back to the test runner
select tests.claims(null); -- acts as the daily run
select tests.eq(public.staff_probation_daily(), 0, 'no early reminder for sessions'); -- nothing sent

-- ---------------------------------------------------------------------------
-- 3. Admin staff with many hours are not due early
-- ---------------------------------------------------------------------------
-- 50 approved hours, plus 1 hour still waiting for approval (not counted).
insert into public.billing_hour_logs (account_id, work_date, minutes, note, status) values -- Sam's hours:
  ('00000000-0000-0000-0000-0000000000b0', :'today'::date - 15, 600, 'Office work', 'approved'), -- 10 hours
  ('00000000-0000-0000-0000-0000000000b0', :'today'::date - 12, 600, 'Office work', 'approved'), -- 10 hours
  ('00000000-0000-0000-0000-0000000000b0', :'today'::date - 10, 600, 'Office work', 'approved'), -- 10 hours
  ('00000000-0000-0000-0000-0000000000b0', :'today'::date - 8, 600, 'Office work', 'approved'), -- 10 hours
  ('00000000-0000-0000-0000-0000000000b0', :'today'::date - 6, 600, 'Office work', 'approved'), -- 10 hours
  ('00000000-0000-0000-0000-0000000000b0', :'today'::date - 2, 60, 'Office work', 'submitted'); -- 1 hour, not approved yet
select tests.eq(public.staff_probation_daily(), 0, 'not due after 50 approved hours'); -- nothing sent
select tests.eq((select private.staff_probation_progress(p.id) from public.staff_probations p where p.account_id = '00000000-0000-0000-0000-0000000000b0')::bigint, 50, 'counts approved hours only'); -- 50 so far

-- ---------------------------------------------------------------------------
-- 4. Due at 3 months
-- ---------------------------------------------------------------------------
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- signs in as the owner
set role authenticated; -- as a signed-in person
select public.staff_probation_start('00000000-0000-0000-0000-000000000012', 'tutor', (:'today'::date - interval '3 months')::date, 'Started before the app') as t2 \gset
-- (sets up T2's probation, started exactly 3 months ago)
select tests.eq((select (state = 'due')::int from public.staff_probation_list() where id = :'t2'), 1, 'due at 3 months with no sessions'); -- due by time
select tests.fails($$select public.staff_probation_start('00000000-0000-0000-0000-000000000012', 'tutor')$$, 'only one record per role'); -- no duplicate
select tests.fails($$select public.staff_probation_start('00000000-0000-0000-0000-000000000012', 'admin')$$, 'not an admin'); -- T2 is not staff admin
reset role; -- back to the test runner
select tests.claims(null); -- acts as the daily run
select tests.eq(public.staff_probation_daily(), 1, 'the 3-month reminder is sent'); -- reminder
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-0000000000a0' and title like 'Probation review due: %' and body like '%reached 3 months on%'), 1::bigint, 'the reminder says 3 months'); -- the notice
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-0000000000b0' and title like 'Probation review due%'), 0::bigint, 'operations admins are not told'); -- not Sam
select tests.eq(public.staff_probation_daily(), 0, 'running again sends nothing'); -- once only

-- ---------------------------------------------------------------------------
-- 5. Recording the review
-- ---------------------------------------------------------------------------
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- signs in as the owner
set role authenticated; -- as a signed-in person
select tests.fails(format($$select public.staff_probation_decide(%L, 'extended', %L)$$, :'t2', :'today'), 'an extension needs a future date'); -- today is refused
select public.staff_probation_decide(:'t2', 'extended', :'today'::date + 7, 'Needs more sessions first'); -- extends T2 by a week
select tests.eq((select (state = 'due_soon')::int from public.staff_probation_list() where id = :'t2'), 1, 'an extension is due soon, not now'); -- due soon
select tests.eq((select (note = 'Needs more sessions first')::int from public.staff_probation_list() where id = :'t2'), 1, 'the note is kept'); -- the note
select public.staff_probation_decide(id, 'passed') from public.staff_probations where account_id = '00000000-0000-0000-0000-000000000011'; -- T1 passes
select tests.eq((select (state = 'passed' and decided_at is not null)::int from public.staff_probation_list() where account_id = '00000000-0000-0000-0000-000000000011'), 1, 'marked passed'); -- passed
select tests.eq(public.staff_probation_due_count(), 0, 'nobody else is due'); -- the menu number (T2 extended, T1 passed, Sam not at 3 months)
reset role; -- back to the test runner
-- The extension date arrives: the owner is reminded again.
-- Pretends the week has passed by moving T2's dates one week earlier, so
-- the extended date (a week from today) becomes today. Moving every date
-- together keeps the earlier reminder's date different from the extended
-- date on any day the tests run (on some days, such as 31 December, the
-- 3-month date and "yesterday" are the same day).
update public.staff_probations -- T2's probation record:
set started_on = started_on - 7, -- started a week earlier,
    reminded_on = reminded_on - 7, -- was first reminded a week earlier,
    extended_to = extended_to - 7 -- and the extended date is now today
where id = :'t2'; -- (only T2's record)
select tests.claims(null); -- acts as the daily run
select tests.eq(public.staff_probation_daily(), 1, 'reminded again on the extended date'); -- reminder
select tests.eq((select count(*) from public.session_notices where body like '%extended probation ends on%'), 1::bigint, 'the reminder mentions the extension'); -- the notice
select tests.eq((select count(*) from public.session_notices where title like 'Probation review due: Tess Tutor%'), 0::bigint, 'nobody who passed is reminded'); -- T1 not again

-- ---------------------------------------------------------------------------
-- 6. Only the owner
-- ---------------------------------------------------------------------------
select tests.claims('00000000-0000-0000-0000-0000000000b0', 'aal2'); -- signs in as Sam (operations)
set role authenticated; -- as a signed-in person
select tests.eq((select count(*) from public.staff_probation_list()), 0::bigint, 'operations admins see no probations'); -- nothing
select tests.eq((select count(*) from public.staff_probations), 0::bigint, 'operations admins cannot read the table'); -- nothing
select tests.eq(public.staff_probation_due_count(), 0, 'operations admins get no menu number'); -- zero
select tests.fails(format($$select public.staff_probation_decide(%L, 'passed')$$, :'t2'), 'operations admins cannot decide'); -- refused
select tests.fails($$select public.staff_probation_daily()$$, 'operations admins cannot run reminders'); -- refused
select tests.fails($$update public.staff_probations set status = 'passed'$$, 'nobody writes the table directly'); -- refused
reset role; -- back to the test runner
select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- signs in as tutor T1
set role authenticated; -- as a signed-in person
select tests.eq((select count(*) from public.staff_probations), 0::bigint, 'a tutor cannot read their own record'); -- nothing
select tests.fails($$select public.staff_probation_start('00000000-0000-0000-0000-000000000011', 'tutor')$$, 'a tutor cannot set up a probation'); -- refused
reset role; -- back to the test runner
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal1'); -- the owner without two-step login
set role authenticated; -- as a signed-in person
select tests.eq((select count(*) from public.staff_probation_list()), 0::bigint, 'the owner needs two-step login'); -- nothing
reset role; -- back to the test runner

-- Undoes everything above.
rollback;
