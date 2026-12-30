-- Summary: checks training is paid for the time really spent (Carla, 29 Dec
-- 2026). Time is added only while a tutor is on a module that is for them,
-- never faster than real time, and not after they have finished it. A
-- finished module keeps the recorded time and the running total is
-- deleted. The person can change the time only with a reason, only once,
-- and only until the end of that day. Pay waits for that check (or the day
-- to end), then uses
-- the changed time, else the recorded time, else the guide time, and marks
-- unusual times "Please check". Guide times still count for certification.
-- Casual staff can only do training on a day they are booked to work.
-- Reuses access_rules.test.sql people: owner (...a0), tutor T1 (...11),
-- tutor T2 (...12). Everything is rolled back.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- Runs the changes again (checks they can run twice).
\ir ../migrations/20261229400100_training_time_spent.sql
\ir ../migrations/20261229400200_billing_training_time_spent.sql
\ir ../migrations/20261230500100_training_work_days_and_same_day_check.sql

-- Acts as the database itself, to set up.
select tests.claims(null);
-- T1 has a tutor rate, so training can be paid.
insert into public.billing_staff_pay (account_id, employment, school_rate_cents) values ('00000000-0000-0000-0000-000000000011', 'casual', 4000) -- T1's details
on conflict (account_id) do update set school_rate_cents = 4000; -- (or update them)
-- Two published compulsory tutor modules with no quiz (guide time 10 minutes each), and one draft.
insert into public.training_modules (id, title, audience, stage, required, holds_matching, counts_toward_certified, minutes, status, position) values -- the modules:
  ('42000000-0000-0000-0000-000000000001', 'Time module A', 'tutor', 'ongoing', true, false, true, 10, 'published', 993), -- module A
  ('42000000-0000-0000-0000-000000000002', 'Time module B', 'tutor', 'ongoing', true, false, true, 10, 'published', 994), -- module B
  ('42000000-0000-0000-0000-000000000003', 'Time draft', 'tutor', 'ongoing', true, false, true, 10, 'draft', 995); -- a draft

-- ---------------------------------------------------------------------------
-- Casual staff can only do training on a day they are booked to work.
-- ---------------------------------------------------------------------------
select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- acting as tutor T1 (a casual, with no work today)
set role authenticated; -- as a signed-in person
select tests.eq((public.training_allowed_today())::int, 0, 'no work booked today: training not allowed'); -- checks the answer
select tests.eq((public.training_tick('42000000-0000-0000-0000-000000000001') is null)::int, 1, 'no time recorded on a day with no work'); -- nothing added
select tests.fails($$select public.training_finish('42000000-0000-0000-0000-000000000001', array[]::int[])$$, 'finishing a module on a day with no work'); -- refused
reset role; -- back to the database itself
-- T1 and T2 have admin work logged for today.
insert into public.billing_hour_logs (account_id, work_date, minutes, note, work_type, source) values -- the hours entries:
  ('00000000-0000-0000-0000-000000000011', private.training_today(), 60, 'Admin work', 'admin', 'staff'), -- T1
  ('00000000-0000-0000-0000-000000000012', private.training_today(), 60, 'Admin work', 'admin', 'staff'); -- T2
select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- acting as tutor T1
set role authenticated; -- as a signed-in person
select tests.eq((public.training_allowed_today())::int, 1, 'work booked today: training allowed'); -- checks the answer
reset role; -- back to the database itself
-- A part-time tutor can do training any day, even with no work booked.
delete from public.billing_hour_logs where account_id = '00000000-0000-0000-0000-000000000012' and work_date = private.training_today(); -- T2 has no work today
insert into public.billing_staff_pay (account_id, employment) values ('00000000-0000-0000-0000-000000000012', 'part_time') -- T2 becomes part-time
on conflict (account_id) do update set employment = 'part_time'; -- (or updates them)
select tests.claims('00000000-0000-0000-0000-000000000012', 'aal2'); -- acting as tutor T2 (part-time, no work today)
set role authenticated; -- as a signed-in person
select tests.eq((public.training_allowed_today())::int, 1, 'part-time staff can do training any day'); -- checks the answer
reset role; -- back to the database itself
update public.billing_staff_pay set employment = 'casual' where account_id = '00000000-0000-0000-0000-000000000012'; -- T2 is casual again
insert into public.billing_hour_logs (account_id, work_date, minutes, note, work_type, source) values ('00000000-0000-0000-0000-000000000012', private.training_today(), 60, 'Admin work', 'admin', 'staff'); -- with admin work today again

-- ---------------------------------------------------------------------------
-- Adding time.
-- ---------------------------------------------------------------------------
select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- acting as tutor T1
set role authenticated; -- as a signed-in person
select tests.eq(public.training_tick('42000000-0000-0000-0000-000000000001'), 1, 'the first minute is added'); -- a new module starts at 1 minute
select tests.eq(public.training_tick('42000000-0000-0000-0000-000000000001'), 1, 'asking again straight away adds almost nothing'); -- never faster than real time
select tests.eq((public.training_tick('42000000-0000-0000-0000-000000000003') is null)::int, 1, 'nothing added on a draft'); -- not for them yet
select tests.fails($$insert into public.training_time (account_id, module_id, seconds) values (auth.uid(), '42000000-0000-0000-0000-000000000002', 9999)$$, 'tutor writes time directly'); -- only the step can add time
reset role; -- back to the database itself
-- 40 minutes pass with T1 away (the page stops asking): one more tick adds at most a minute.
update public.training_time set last_tick_at = now() - interval '40 minutes' where module_id = '42000000-0000-0000-0000-000000000001'; -- pretends the last minute was 40 minutes ago
select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- acting as tutor T1
set role authenticated; -- as a signed-in person
select tests.eq(public.training_tick('42000000-0000-0000-0000-000000000001'), 2, 'time away is not counted (at most a minute is added)'); -- 60 + 60 seconds
reset role; -- back to the database itself
-- Over several visits T1 builds up 14 minutes 10 seconds on module A.
update public.training_time set seconds = 850 where module_id = '42000000-0000-0000-0000-000000000001'; -- 14 min 10 s so far
-- T2 cannot see T1's time; T1 can.
select tests.claims('00000000-0000-0000-0000-000000000012', 'aal2'); -- acting as tutor T2
set role authenticated; -- as a signed-in person
select tests.eq((select count(*) from public.training_time where account_id = '00000000-0000-0000-0000-000000000011'), 0::bigint, 'another tutor cannot see the time'); -- hidden
reset role; -- back to the database itself
select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- acting as tutor T1
set role authenticated; -- as a signed-in person
select tests.eq((select count(*) from public.training_time where account_id = '00000000-0000-0000-0000-000000000011'), 1::bigint, 'the tutor sees their own time'); -- visible

-- ---------------------------------------------------------------------------
-- Finishing keeps the recorded time and deletes the running total.
-- ---------------------------------------------------------------------------
select public.training_finish('42000000-0000-0000-0000-000000000001', array[]::int[]); -- finishes module A (no quiz)
select tests.eq((select recorded_minutes from public.training_completions where module_id = '42000000-0000-0000-0000-000000000001'), 15, 'recorded time rounded up to 15 minutes'); -- 850 seconds is 14.2 minutes
select tests.eq((select count(*) from public.training_time where module_id = '42000000-0000-0000-0000-000000000001'), 0::bigint, 'running total deleted once finished'); -- only what pay needs is kept
select tests.eq((public.training_tick('42000000-0000-0000-0000-000000000001') is null)::int, 1, 'going back over a finished module is not recorded'); -- not paid again

-- ---------------------------------------------------------------------------
-- Checking and changing the time.
-- ---------------------------------------------------------------------------
select tests.fails($$select public.training_confirm_time((select id from public.training_completions where module_id = '42000000-0000-0000-0000-000000000001'), 25, null)$$, 'changing the time without a reason'); -- needs a reason
select tests.fails($$select public.training_confirm_time((select id from public.training_completions where module_id = '42000000-0000-0000-0000-000000000001'), 0, 'Read it offline')$$, 'zero minutes'); -- needs at least 1 minute
select public.training_confirm_time((select id from public.training_completions where module_id = '42000000-0000-0000-0000-000000000001'), 25, 'I read the lessons offline first'); -- changes it, with a reason
select tests.eq((select claimed_minutes from public.training_completions where module_id = '42000000-0000-0000-0000-000000000001'), 25, 'changed time saved'); -- checks it
select tests.fails($$select public.training_confirm_time((select id from public.training_completions where module_id = '42000000-0000-0000-0000-000000000001'), 60, 'Changed my mind again')$$, 'changing it a second time'); -- only once
reset role; -- back to the database itself
-- T2 cannot change T1's time.
select tests.claims('00000000-0000-0000-0000-000000000012', 'aal2'); -- acting as tutor T2
set role authenticated; -- as a signed-in person
select tests.fails($$select public.training_confirm_time((select id from public.training_completions where module_id = '42000000-0000-0000-0000-000000000001' limit 1), 30, 'Not my module at all')$$, 'another tutor changes the time'); -- refused (they cannot even see it)
reset role; -- back to the database itself

-- Module B is finished with nothing recorded, and not checked.
select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- acting as tutor T1
set role authenticated; -- as a signed-in person
select public.training_finish('42000000-0000-0000-0000-000000000002', array[]::int[]); -- finishes module B
reset role; -- back to the database itself
select tests.eq((select recorded_minutes from public.training_completions where module_id = '42000000-0000-0000-0000-000000000002'), 0, 'nothing recorded'); -- checks it

-- ---------------------------------------------------------------------------
-- Pay.
-- ---------------------------------------------------------------------------
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- acting as the owner
set role authenticated; -- as a signed-in person
select tests.eq(public.billing_build_training_hours(current_date - 7, current_date + 1), 1, 'only the checked module is paid now'); -- module B waits for its check
reset role; -- back to the database itself
select tests.eq((select count(*) from public.billing_hour_logs h join public.training_completions c on c.id = h.training_completion_id where c.module_id = '42000000-0000-0000-0000-000000000001' and h.minutes = 25 and h.note like 'Please check: Time module A (recorded 15 min, changed by the person to 25 min: I read the lessons offline first)'), 1::bigint, 'changed time paid, marked to check, with the reason'); -- checks the entry
-- Module B's day ends: it is paid for the guide time, as nothing was recorded.
update public.training_completions set completed_on = private.training_today() - 1 where module_id = '42000000-0000-0000-0000-000000000002'; -- pretends it was finished yesterday
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- acting as the owner
set role authenticated; -- as a signed-in person
select tests.eq(public.billing_build_training_hours(current_date - 7, current_date + 1), 1, 'unchecked module paid once its day has ended'); -- adds module B
reset role; -- back to the database itself
select tests.eq((select count(*) from public.billing_hour_logs h join public.training_completions c on c.id = h.training_completion_id where c.module_id = '42000000-0000-0000-0000-000000000002' and h.minutes = 10 and h.note like 'Time module B (no time recorded%'), 1::bigint, 'nothing recorded: guide time paid'); -- checks the entry
-- The tutor can no longer change module B after its day has ended.
select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- acting as tutor T1
set role authenticated; -- as a signed-in person
select tests.fails($$select public.training_confirm_time((select id from public.training_completions where module_id = '42000000-0000-0000-0000-000000000002'), 20, 'It took me longer')$$, 'changing after the day has ended'); -- refused
reset role; -- back to the database itself

-- A recorded time far longer than the guide time is marked to check.
delete from public.billing_hour_logs where training_completion_id = (select id from public.training_completions where module_id = '42000000-0000-0000-0000-000000000002'); -- removes module B's entry
update public.training_completions set recorded_minutes = 40 where module_id = '42000000-0000-0000-0000-000000000002'; -- pretends 40 minutes were recorded (guide 10)
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- acting as the owner
set role authenticated; -- as a signed-in person
select public.billing_build_training_hours(current_date - 7, current_date + 1); -- adds it again
reset role; -- back to the database itself
select tests.eq((select count(*) from public.billing_hour_logs h join public.training_completions c on c.id = h.training_completion_id where c.module_id = '42000000-0000-0000-0000-000000000002' and h.minutes = 40 and h.note like 'Please check: Time module B (recorded time 40 min; guide time 10 min)'), 1::bigint, 'long recorded time paid and marked to check'); -- checks the entry

-- With 1 extra day allowed in Training setup, yesterday's module could still be checked.
update public.training_settings set time_check_days = 1 where id; -- allows one more day
select tests.eq((private.training_time_check_open(private.training_today() - 1))::int, 1, 'one extra day allowed: still open'); -- checks the setting
update public.training_settings set time_check_days = 0 where id; -- back to the same day only

-- Certification still counts the guide time.
select tests.eq((select sum(minutes) from public.training_completions where module_id in ('42000000-0000-0000-0000-000000000001', '42000000-0000-0000-0000-000000000002')), 20::bigint, 'certification counts the guide times'); -- 10 + 10
-- People signed out cannot use the steps.
select tests.eq((has_function_privilege('anon', 'public.training_tick(uuid)', 'execute') or has_function_privilege('anon', 'public.training_confirm_time(uuid, int, text)', 'execute'))::int, 0, 'signed-out people cannot record time'); -- checks the grants

-- Throws away everything this test did.
rollback;
-- Says this file passed.
\echo '  training time spent: all checks passed'
