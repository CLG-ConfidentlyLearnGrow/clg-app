-- Summary: tests the casual 2-hour minimum for each attendance (proposed
-- 27 Dec 2026; migration 20261227300400_casual_minimum_per_attendance.sql).
-- Runs after scheduling.test.sql and reuses its people: tutor T3 (...13), Sam Three, and the owner
-- admin (...a0). Everything runs inside one transaction that is rolled back.
-- Checks:
--   * two sessions far apart on one day are two attendances, each topped up;
--   * a gap of exactly 60 minutes keeps them as one attendance;
--   * admin hours (no clock time) count towards the day's first attendance;
--   * a day of admin hours alone is one attendance;
--   * the owner's gap setting is used;
--   * nothing is added while the minimum is switched off.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- Puts back today's version of the pay rules (billing_pay.test.sql put back older ones), then this change twice.
\ir ../migrations/20261118100300_makeup_cancel_pay_rules.sql
\ir ../migrations/20261121700200_award_penalty_rates.sql
\ir ../migrations/20261124711000_quiet_hours_count_from_5am.sql
\ir ../migrations/20261124711100_pending_change_no_no_show.sql
\ir ../migrations/20261125400100_change_waiting_cancels_session.sql
\ir ../migrations/20261227300100_cancel_move_no_show_rules.sql
\ir ../migrations/20261227300400_casual_minimum_per_attendance.sql
\ir ../migrations/20261227300400_casual_minimum_per_attendance.sql

-- Acts as the database itself, to set up.
select tests.claims(null);
-- Keeps Sam's student id as sam.
select id as sam from public.students where full_name = 'Sam Three' \gset
-- Clears T3's sessions and pay lines in the test week (inside this transaction only).
delete from public.billing_pay_lines where account_id = '00000000-0000-0000-0000-000000000013'; -- no old pay lines
delete from public.sessions where tutor_id = '00000000-0000-0000-0000-000000000013' and starts_at >= '2026-10-04' and starts_at < '2026-10-11'; -- no old sessions that week
-- Gives tutor T3 a casual school and admin rate.
insert into public.billing_staff_pay (account_id, employment, school_rate_cents, admin_rate_cents) values ('00000000-0000-0000-0000-000000000013', 'casual', 3400, 3400) -- the rates,
  on conflict (account_id) do update set employment = 'casual', school_rate_cents = 3400, admin_rate_cents = 3400; -- (or updates the ones there).
update public.billing_settings set casual_min_enabled = true, casual_min_minutes = 120, casual_min_gap_minutes = 60; -- Switches the minimum on, 2 hr, 60-minute gap.

-- A finished 1-hour online session for T3 and Sam at a day and time (Adelaide); gives back its id.
create function tests.done_session(p_day date, p_start time) returns uuid language sql as $$ -- (takes the day and start)
  insert into public.sessions (student_id, tutor_id, family_id, subject, level_kind, delivery, starts_at, ends_at, status, worked_from, worked_to) -- its details:
  select st.id, '00000000-0000-0000-0000-000000000013', st.family_id, 'General Maths', 'school', 'online', -- Sam, T3, online,
         (p_day + p_start) at time zone 'Australia/Adelaide', (p_day + p_start + interval '1 hour') at time zone 'Australia/Adelaide', 'completed', -- 1 hour, finished,
         (p_day + p_start) at time zone 'Australia/Adelaide', (p_day + p_start + interval '1 hour') at time zone 'Australia/Adelaide' -- with the times worked confirmed
  from public.students st where st.full_name = 'Sam Three' -- (Sam's family)
  returning id -- and hands back its id
$$; -- (end of the helper)

-- Mon 5 Oct: 9am and 6pm (a long gap): two attendances.
select tests.done_session('2026-10-05', '09:00');
select tests.done_session('2026-10-05', '18:00');
-- Tue 6 Oct: 9am and 11am (a gap of exactly 60 minutes): one attendance of 2 hours.
select tests.done_session('2026-10-06', '09:00');
select tests.done_session('2026-10-06', '11:00');
-- Wed 7 Oct: 9am, plus 30 minutes of admin hours.
select tests.done_session('2026-10-07', '09:00');
-- Thu 8 Oct: only 1 hour of admin hours.

-- Adds the admin hours and works out pay, as the owner.
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- Signs in as the owner admin with two-step sign-in.
set local role authenticated; -- Acts as a signed-in user, so the access rules apply.
select public.billing_add_admin_time('00000000-0000-0000-0000-000000000013', '2026-10-07', 30, 'Lesson resources'); -- 30 minutes on Wednesday,
select public.billing_add_admin_time('00000000-0000-0000-0000-000000000013', '2026-10-08', 60, 'Lesson resources'); -- 1 hour on Thursday.
select public.billing_build_pay('2026-10-05', '2026-10-09'); -- Works out pay for those days.
reset role; -- Goes back to the all-powerful test user (access rules off).

-- A shortcut: T3's top-up minutes on one day, and how many top-up lines.
create function tests.topup(p_day date) returns bigint language sql as $$ -- (takes the day)
  select coalesce(sum(minutes), 0)::bigint from public.billing_pay_lines where account_id = '00000000-0000-0000-0000-000000000013' and kind = 'min_topup' and work_date = p_day -- adds up the top-ups
$$; -- (end of the helper)
create function tests.topups(p_day date) returns bigint language sql as $$ -- (takes the day)
  select count(*) from public.billing_pay_lines where account_id = '00000000-0000-0000-0000-000000000013' and kind = 'min_topup' and work_date = p_day -- counts the top-up lines
$$; -- (end of the helper)

select tests.eq(tests.topups('2026-10-05'), 2::bigint, 'two attendances far apart: two top-ups'); -- Checks: Monday has two top-up lines,
select tests.eq(tests.topup('2026-10-05'), 120::bigint, 'each topped up to 2 hr'); -- of 1 hour each.
select tests.eq(tests.topup('2026-10-06'), 0::bigint, 'a 60-minute gap is one attendance'); -- Checks: Tuesday needs no top-up.
select tests.eq(tests.topup('2026-10-07'), 30::bigint, 'admin hours count towards the first attendance'); -- Checks: Wednesday 60 + 30, topped up 30.
select tests.eq(tests.topup('2026-10-08'), 60::bigint, 'a day of admin hours alone is one attendance'); -- Checks: Thursday 60, topped up 60.
select tests.eq((select count(*) from public.billing_pay_lines where account_id = '00000000-0000-0000-0000-000000000013' and kind = 'min_topup' and work_date = '2026-10-05' and note like '%(6:00pm to 7:00pm)'), 1::bigint, 'the note gives the attendance times'); -- Checks: the evening note shows its times.

-- With a 30-minute gap setting, Tuesday becomes two attendances.
update public.billing_settings set casual_min_gap_minutes = 30; -- Shortens the longest gap.
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- Signs in as the owner admin.
set local role authenticated; -- With the access rules on.
select public.billing_build_pay('2026-10-05', '2026-10-09'); -- Works out pay again.
reset role; -- Back to the test user.
select tests.eq(tests.topup('2026-10-06'), 120::bigint, 'the gap setting is used'); -- Checks: two top-ups of 1 hour.

-- Switched off: no top-ups.
update public.billing_settings set casual_min_enabled = false; -- Switches the minimum off.
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- Signs in as the owner admin.
set local role authenticated; -- With the access rules on.
select public.billing_build_pay('2026-10-05', '2026-10-09'); -- Works out pay again.
reset role; -- Back to the test user.
select tests.eq((select count(*) from public.billing_pay_lines where account_id = '00000000-0000-0000-0000-000000000013' and kind = 'min_topup'), 0::bigint, 'no top-ups while switched off'); -- Checks: none.

-- Undoes everything this file did.
rollback;

-- Prints that every check in this file passed.
\echo '  casual 2 hr minimum for each attendance: all checks passed'
