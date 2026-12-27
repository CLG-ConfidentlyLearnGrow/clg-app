-- Summary: tests that training finished during a paid no-show or late-
-- cancelled session is not paid twice (27 Dec 2026; migration
-- 20261227300310_training_pay_not_twice.sql).
-- Runs after scheduling.test.sql and reuses its people: tutor T3 (...13),
-- Sam Three, and the owner admin (...a0). Everything is rolled back.
-- Checks: a module finished 30 minutes into a no-show is not paid again;
-- one finished 20 minutes in pays only the other 10 minutes; one finished
-- outside any such session is paid in full.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- Runs the change twice (checks it can run more than once).
\ir ../migrations/20261227300310_training_pay_not_twice.sql
\ir ../migrations/20261227300310_training_pay_not_twice.sql

-- Acts as the database itself, to set up.
select tests.claims(null);
-- Starts with no training completions or hours entries for T3.
delete from public.billing_hour_logs where account_id = '00000000-0000-0000-0000-000000000013'; -- no old entries
delete from public.training_completions where account_id = '00000000-0000-0000-0000-000000000013'; -- no old completions
-- T3 has a casual school rate.
insert into public.billing_staff_pay (account_id, employment, school_rate_cents) values ('00000000-0000-0000-0000-000000000013', 'casual', 3400) -- the rate,
  on conflict (account_id) do update set employment = 'casual', school_rate_cents = 3400; -- (or updates it).
-- A 30-minute compulsory tutor module.
insert into public.training_modules (id, title, audience, required, minutes, status) values ('20000000-0000-0000-0000-0000000000c1', 'Questioning skills', 'tutor', true, 30, 'published') -- the module,
  on conflict (id) do nothing; -- (if already there).
-- A 1-hour session on 5 Oct 2026 at 4pm (Adelaide) that Sam did not come to.
insert into public.sessions (student_id, tutor_id, family_id, subject, level_kind, delivery, starts_at, ends_at, status) -- the session:
select st.id, '00000000-0000-0000-0000-000000000013', st.family_id, 'General Maths', 'school', 'online', -- Sam, T3, online,
       timestamptz '2026-10-05 16:00 Australia/Adelaide', timestamptz '2026-10-05 17:00 Australia/Adelaide', 'no_show' -- 4pm to 5pm, no-show
from public.students st where st.full_name = 'Sam Three'; -- (Sam's family)
-- Three completions of the module by T3: 30 minutes in, 20 minutes in, and the next day.
insert into public.training_completions (id, account_id, module_id, module_version, module_title, audience, minutes, paid, counts_toward_certified, completed_at, completed_on, certificate_no) values -- the completions:
  ('30000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-000000000013', '20000000-0000-0000-0000-0000000000c1', 1, 'Questioning skills', 'tutor', 30, true, true, timestamptz '2026-10-05 16:30 Australia/Adelaide', '2026-10-05', 'T-C1'), -- 30 minutes into the no-show
  ('30000000-0000-0000-0000-0000000000c2', '00000000-0000-0000-0000-000000000013', '20000000-0000-0000-0000-0000000000c1', 1, 'Questioning skills', 'tutor', 30, true, true, timestamptz '2026-10-05 16:20 Australia/Adelaide', '2026-10-05', 'T-C2'), -- 20 minutes in
  ('30000000-0000-0000-0000-0000000000c3', '00000000-0000-0000-0000-000000000013', '20000000-0000-0000-0000-0000000000c1', 1, 'Questioning skills', 'tutor', 30, true, true, timestamptz '2026-10-06 10:00 Australia/Adelaide', '2026-10-06', 'T-C3'); -- the next day, no session

-- The owner adds the training hours.
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- Signs in as the owner with two-step sign-in.
set local role authenticated; -- With the access rules on.
select public.billing_build_training_hours('2026-10-01', '2026-10-10'); -- Adds the training hours.
reset role; -- Back to the test user.

select tests.eq((select count(*) from public.billing_hour_logs where training_completion_id = '30000000-0000-0000-0000-0000000000c1'), 0::bigint, 'finished inside a paid no-show: not paid again'); -- Checks: nothing added.
select tests.eq((select minutes from public.billing_hour_logs where training_completion_id = '30000000-0000-0000-0000-0000000000c2'), 10, 'part inside a paid no-show: only the rest is paid'); -- Checks: 10 minutes.
select tests.eq((select count(*) from public.billing_hour_logs where training_completion_id = '30000000-0000-0000-0000-0000000000c2' and note like '%20 min already paid as session time%'), 1::bigint, 'the note says why'); -- Checks the note.
select tests.eq((select minutes from public.billing_hour_logs where training_completion_id = '30000000-0000-0000-0000-0000000000c3'), 30, 'outside any such session: paid in full'); -- Checks: 30 minutes.

-- Undoes everything this file did.
rollback;

-- Prints that every check in this file passed.
\echo '  training not paid twice in a paid no-show: all checks passed'
