-- Summary: tests the casual 2-hour daily minimum that the tutor helps to
-- meet (29 Dec 2026; migration 20261229800100_casual_daily_minimum_warnings.sql).
-- Runs after scheduling.test.sql and billing_pay.test.sql and reuses their
-- people: tutor T3 (...13), Sam Three, tutor T1 (...11) and the owner admin
-- (...a0). Everything is rolled back.
-- Checks:
--   * the top-up counts summary time and logged tutor work, not only lessons;
--   * a day with only logged work (no lesson or admin) is not topped up;
--   * a short day warns the tutor and the owner once, and not again;
--   * work logged but not yet approved counts, so no warning is sent;
--   * paid training not yet an hours entry counts too;
--   * a tutor cannot run the check;
--   * the casual contract draft says 2 hours each day, and the published
--     version is left as it is.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin; -- (nothing is kept)
-- Runs the change twice (checks it can run more than once).
\ir ../migrations/20261229800100_casual_daily_minimum_warnings.sql
\ir ../migrations/20261229800100_casual_daily_minimum_warnings.sql

-- Acts as the database itself, to set up.
select tests.claims(null); -- signs out, so the test user acts as the database
-- Turns the casual top-up on, at 2 hours, with 15 minutes of summary time per session.
update public.billing_settings set casual_min_enabled = true, casual_min_minutes = 120; -- top-up on, 2 hours
-- Starts with no pay, hours or warnings for T3.
delete from public.billing_pay_lines where account_id = '00000000-0000-0000-0000-000000000013'; -- no old pay lines
delete from public.billing_hour_logs where account_id = '00000000-0000-0000-0000-000000000013'; -- no old hours entries
delete from public.billing_short_day_warnings where account_id = '00000000-0000-0000-0000-000000000013'; -- no old warnings
delete from public.session_notices where kind = 'staff_alert' and title ilike '%less than 2 hours recorded%'; -- no old warning notices
-- T3 is a casual tutor with a school rate.
insert into public.billing_staff_pay (account_id, employment, school_rate_cents) values ('00000000-0000-0000-0000-000000000013', 'casual', 3400) -- the rate,
  on conflict (account_id) do update set employment = 'casual', school_rate_cents = 3400; -- (or updates it).

-- A test helper that adds a completed 1-hour school session for T3 with Sam, signed on and off, at 4pm (Adelaide) on a day.
create function tests.done_session(p_day date) returns uuid language sql as $$ -- takes the day, gives back the session's id
  insert into public.sessions (student_id, tutor_id, family_id, subject, level_kind, delivery, starts_at, ends_at, status, signed_on_at, worked_from, worked_to) -- the session:
  select st.id, '00000000-0000-0000-0000-000000000013', st.family_id, 'General Maths', 'school', 'online', -- Sam, T3, online,
         (p_day + time '16:00') at time zone 'Australia/Adelaide', (p_day + time '17:00') at time zone 'Australia/Adelaide', 'completed', -- 4pm to 5pm, went ahead,
         (p_day + time '16:00') at time zone 'Australia/Adelaide', (p_day + time '16:00') at time zone 'Australia/Adelaide', (p_day + time '17:00') at time zone 'Australia/Adelaide' -- signed on, and worked the hour
  from public.students st where st.full_name = 'Sam Three' -- (Sam's family)
  returning id -- the new session's id
$$; -- end of the helper

-- A test helper that adds up T3's paid minutes of one kind on one day.
create function tests.t3_pay(p_kind text, p_day date) returns bigint language sql as $$ -- takes the kind and day
  select coalesce(sum(minutes), 0) from public.billing_pay_lines -- adds up the minutes
  where kind = p_kind and work_date = p_day and account_id = '00000000-0000-0000-0000-000000000013' -- of that kind, on that day, for T3
$$; -- end of the helper

-- Monday 12 Oct 2026: a 1-hour lesson (plus 15 minutes summary time).
select tests.done_session('2026-10-12'); -- the lesson
-- Tuesday 13 Oct: a 1-hour lesson and 45 minutes of approved preparation.
select tests.done_session('2026-10-13'); -- the lesson
select private.billing_add_pay_line('00000000-0000-0000-0000-000000000013', '2026-10-13', 'tutoring_work', 'school', null, 45, 'Lesson preparation'); -- the approved preparation
-- Wednesday 14 Oct: only 30 minutes of approved preparation, no lesson.
select private.billing_add_pay_line('00000000-0000-0000-0000-000000000013', '2026-10-14', 'tutoring_work', 'school', null, 30, 'Lesson preparation'); -- the preparation only
-- Thursday 15 Oct: a 1-hour lesson, and 45 minutes of preparation logged but not approved yet.
select tests.done_session('2026-10-15'); -- the lesson
insert into public.billing_hour_logs (account_id, work_date, minutes, note, work_type, work_category, achieved) -- the logged hours, waiting for approval:
values ('00000000-0000-0000-0000-000000000013', '2026-10-15', 45, 'Planned next two lessons', 'tutoring', 'preparation', 'Two lesson plans'); -- 45 minutes of preparation

-- Friday 16 Oct: a 1-hour lesson, and a 45-minute paid training module finished that day that is not an hours entry yet (its time is still waiting to be checked).
select tests.done_session('2026-10-16'); -- the lesson
insert into public.training_modules (id, title, audience, required, minutes, status) values ('20000000-0000-0000-0000-0000000000d1', 'Daily minimum test module', 'tutor', true, 45, 'published') -- a 45-minute module,
  on conflict (id) do nothing; -- (if already there)
insert into public.training_completions (id, account_id, module_id, module_version, module_title, audience, minutes, paid, counts_toward_certified, completed_at, completed_on, certificate_no) values -- T3 finished it:
  ('30000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-000000000013', '20000000-0000-0000-0000-0000000000d1', 1, 'Daily minimum test module', 'tutor', 45, true, true, timestamptz '2026-10-16 10:00 Australia/Adelaide', '2026-10-16', 'T-D1'); -- on Friday morning, paid

-- The owner works out pay the way the morning job does: summary time first, then session pay.
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- Signs in as the owner with two-step sign-in.
set local role authenticated; -- With the access rules on.
select public.billing_build_summary_pay('2026-10-12', '2026-10-16'); -- adds the summary time
select public.billing_build_pay('2026-10-12', '2026-10-16'); -- works out session pay and top-ups
reset role; -- Back to the test user.

select tests.eq(tests.t3_pay('summary', '2026-10-12'), 15::bigint, 'Mon: 15 minutes summary time'); -- Checks the summary time.
select tests.eq(tests.t3_pay('min_topup', '2026-10-12'), 45::bigint, 'Mon: top-up counts the summary time (60 + 15 + 45 = 2 hr)'); -- Checks the top-up is 45, not 60.
select tests.eq(tests.t3_pay('min_topup', '2026-10-13'), 0::bigint, 'Tue: lesson, summary and preparation fill the 2 hours'); -- Checks no top-up.
select tests.eq(tests.t3_pay('min_topup', '2026-10-14'), 0::bigint, 'Wed: preparation alone is not a working day'); -- Checks no top-up.

-- A tutor cannot run the check.
select tests.claims('00000000-0000-0000-0000-000000000013', 'aal2'); -- Signs in as T3.
set local role authenticated; -- With the access rules on.
select tests.fails($$select public.billing_warn_short_casual_days('2026-10-15')$$, 'a tutor runs the 2 hr check'); -- Checks this is refused.
reset role; -- Back to the test user.

-- The owner runs the check for the week up to Thursday.
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- Signs in as the owner.
set local role authenticated; -- With the access rules on.
select tests.eq(public.billing_warn_short_casual_days('2026-10-16'), 1, 'one short day warned about (Monday)'); -- Checks: only Monday is short.
select tests.eq(public.billing_warn_short_casual_days('2026-10-16'), 0, 'not warned twice'); -- Checks: running again warns nobody.
reset role; -- Back to the test user.

select tests.eq((select worked_minutes from public.billing_short_day_warnings where account_id = '00000000-0000-0000-0000-000000000013' and work_date = '2026-10-12'), 75, 'Monday: 1 hr 15 min recorded'); -- Checks the minutes noted.
select tests.eq((select count(*) from public.billing_short_day_warnings where account_id = '00000000-0000-0000-0000-000000000013' and work_date = '2026-10-15'), 0::bigint, 'Thursday: logged hours waiting for approval count'); -- Checks Thursday was not warned.
select tests.eq((select count(*) from public.billing_short_day_warnings where account_id = '00000000-0000-0000-0000-000000000013' and work_date = '2026-10-16'), 0::bigint, 'Friday: training still waiting to become an hours entry counts'); -- Checks Friday was not warned.
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-000000000013' and title = 'Less than 2 hours recorded for Monday 12 October' and body like '%1 hr 15 min of paid work recorded%' and body like '%Log hours%'), 1::bigint, 'the tutor is told what to do'); -- Checks the tutor's notice.
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-0000000000a0' and title like '%less than 2 hours recorded for Monday 12 October' and body like '%tops it up%'), 1::bigint, 'the owner is told, with the top-up on'); -- Checks the owner's alert.
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-000000000011' and title like '%2 hours recorded%'), 0::bigint, 'another tutor is not told'); -- Checks T1 got nothing.

-- The casual contract: the draft has the daily wording; a published version keeps its own.
select tests.eq((select count(*) from public.employment_contract_templates where contract_type = 'tutor_casual' and status = 'draft' and body like '%**2.3 At least 2 hours each day you work.**%' and body like '%CLG always pays at least the minimum the awards require%' and body not like '%ends the attendance%'), 1::bigint, 'casual contract draft says 2 hours each day'); -- Checks the draft.
select tests.eq((select count(*) from public.employment_contract_templates where contract_type = 'tutor_casual' and status = 'published' and body like '%At least 2 hours each day you work%'), 0::bigint, 'a published contract is never edited'); -- Checks the published version.

-- Undoes everything this file did.
rollback; -- (puts everything back)

-- Prints that every check in this file passed.
\echo '  casual 2 hr daily minimum and warnings: all checks passed'
