-- Summary: tests that a tutor must be signed on before recording a no-show,
-- and how long they then work (Carla, 27 Dec 2026; migration
-- 20261227300500_no_show_needs_sign_on.sql).
-- Reuses Cara One (from access_rules.test.sql), tutor T1 (...11) and the
-- owner admin (...a0). Everything is rolled back.
-- Checks: a tutor not signed on is refused; once signed on it is recorded;
-- an admin can still record one; the minutes to work are the booked time,
-- or up to 2 hours for a casual on a short day when the minimum is on.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- Puts back today's version of the pay rules (billing_pay.test.sql put back older ones).
\ir ../migrations/20261118100300_makeup_cancel_pay_rules.sql
\ir ../migrations/20261121700200_award_penalty_rates.sql
\ir ../migrations/20261124711000_quiet_hours_count_from_5am.sql
\ir ../migrations/20261124711100_pending_change_no_no_show.sql
\ir ../migrations/20261125400100_change_waiting_cancels_session.sql
\ir ../migrations/20261227300100_cancel_move_no_show_rules.sql
-- Runs the change twice (checks it can run more than once).
\ir ../migrations/20261227300500_no_show_needs_sign_on.sql
\ir ../migrations/20261227300500_no_show_needs_sign_on.sql

-- Acts as the database itself, to set up.
select tests.claims(null);
-- Keeps Cara's student id as cara.
select id as cara from public.students where full_name = 'Cara One' \gset
-- Two 1-hour online sessions with tutor T1 that started 20 minutes ago (A and B), far from any other session of T1.
delete from public.sessions where tutor_id = '00000000-0000-0000-0000-000000000011' and starts_at > now() - interval '1 day' and starts_at < now() + interval '1 day'; -- no other T1 sessions nearby (this transaction only)
insert into public.sessions (id, student_id, tutor_id, subject, level_kind, delivery, starts_at, ends_at) values -- Adds the sessions:
  ('00000000-0000-0000-0000-0000000d5a01', :'cara', '00000000-0000-0000-0000-000000000011', 'General Maths', 'school', 'online', now() - interval '20 minutes', now() + interval '40 minutes'), -- A
  ('00000000-0000-0000-0000-0000000d5a02', :'cara', '00000000-0000-0000-0000-000000000011', 'General Maths', 'school', 'online', now() - interval '20 minutes', now() + interval '40 minutes'); -- B

-- A tutor not signed on cannot record a no-show.
select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- Signs in as tutor T1 with two-step sign-in.
set local role authenticated; -- With the access rules on.
select tests.fails_with($$ select public.record_session_outcome('00000000-0000-0000-0000-0000000d5a01', 'no_show') $$, 'Please sign on first', 'no-show needs sign-on'); -- Refused, in plain words.
reset role; -- Back to the test user.

-- Once signed on, it is recorded.
update public.sessions set signed_on_at = starts_at where id = '00000000-0000-0000-0000-0000000d5a01'; -- T1 signed on at the start.
select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- Signs in as tutor T1.
set local role authenticated; -- With the access rules on.
select public.record_session_outcome('00000000-0000-0000-0000-0000000d5a01', 'no_show'); -- Records the no-show.
select tests.eq((select count(*) from public.sessions where id = '00000000-0000-0000-0000-0000000d5a01' and status = 'no_show'), 1::bigint, 'no-show recorded once signed on'); -- Checks it saved.
reset role; -- Back to the test user.

-- An admin can still record one without the tutor signing on.
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- Signs in as the owner.
set local role authenticated; -- With the access rules on.
select public.record_session_outcome('00000000-0000-0000-0000-0000000d5a02', 'no_show'); -- Records the no-show.
select tests.eq((select count(*) from public.sessions where id = '00000000-0000-0000-0000-0000000d5a02' and status = 'no_show'), 1::bigint, 'an admin can still record one'); -- Checks it saved.
reset role; -- Back to the test user.

-- Minutes to work: the booked hour while the minimum is off.
update public.billing_settings set casual_min_enabled = false; -- Minimum off.
insert into public.billing_staff_pay (account_id, employment, school_rate_cents) values ('00000000-0000-0000-0000-000000000011', 'casual', 3400) -- T1 is casual,
  on conflict (account_id) do update set employment = 'casual'; -- (or made casual).
select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- Signs in as tutor T1.
set local role authenticated; -- With the access rules on.
select tests.eq(public.no_show_work_minutes('00000000-0000-0000-0000-0000000d5a01'), 60, 'minimum off: the booked hour'); -- 60 minutes.
reset role; -- Back to the test user.
-- With the minimum on: A and B make 2 hours that day, so still the booked hour.
update public.billing_settings set casual_min_enabled = true, casual_min_minutes = 120; -- Minimum on, 2 hours.
select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- Signs in as tutor T1.
set local role authenticated; -- With the access rules on.
select tests.eq(public.no_show_work_minutes('00000000-0000-0000-0000-0000000d5a01'), 60, 'with another hour that day: the booked hour'); -- 60 minutes.
reset role; -- Back to the test user.
-- Without B, A is the only session that day: up to 2 hours.
delete from public.sessions where id = '00000000-0000-0000-0000-0000000d5a02'; -- Removes B.
select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- Signs in as tutor T1.
set local role authenticated; -- With the access rules on.
select tests.eq(public.no_show_work_minutes('00000000-0000-0000-0000-0000000d5a01'), 120, 'the only session that day: 2 hours'); -- 120 minutes.
reset role; -- Back to the test user.
-- Another tutor cannot ask about T1's session.
select tests.claims('00000000-0000-0000-0000-000000000012', 'aal2'); -- Signs in as tutor T2.
set local role authenticated; -- With the access rules on.
select tests.fails_with($$ select public.no_show_work_minutes('00000000-0000-0000-0000-0000000d5a01') $$, 'Session not found', 'only the tutor or an admin'); -- Refused.
reset role; -- Back to the test user.

-- ---------------------------------------------------------------------------
-- Late cancels: sign on and work for full pay, or 50% (Carla, 27 Dec 2026).
-- ---------------------------------------------------------------------------
-- A session starting in 10 minutes that the family cancelled 1 hour before (C).
insert into public.sessions (id, student_id, tutor_id, subject, level_kind, delivery, starts_at, ends_at, status, cancelled_at, cancelled_by_role, cancelled_by) -- Adds it:
select '00000000-0000-0000-0000-0000000d5a03', :'cara', '00000000-0000-0000-0000-000000000011', 'General Maths', 'school', 'online', now() + interval '10 minutes', now() + interval '70 minutes', 'cancelled', -- C, cancelled,
       now() - interval '50 minutes', 'family', (select account_id from public.account_roles where role = 'parent' limit 1); -- 1 hour before the start, by a parent
select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- Signs in as tutor T1.
set local role authenticated; -- With the access rules on.
select tests.eq((select count(*) from public.my_set_work_sign_ons() i where i = '00000000-0000-0000-0000-0000000d5a03'), 1::bigint, 'a late cancel can be signed on to for set work'); -- Listed.
select public.sign_on('00000000-0000-0000-0000-0000000d5a03'); -- Signs on to do set work.
select tests.eq((select count(*) from public.sessions where id = '00000000-0000-0000-0000-0000000d5a03' and signed_on_at is not null), 1::bigint, 'signed on to the late cancel'); -- Saved.
reset role; -- Back to the test user.
-- A cancel with more notice cannot be signed on to.
update public.sessions set signed_on_at = null, cancelled_at = now() - interval '1 day' where id = '00000000-0000-0000-0000-0000000d5a03'; -- now cancelled a day before
select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- Signs in as tutor T1.
set local role authenticated; -- With the access rules on.
select tests.fails_with($$ select public.sign_on('00000000-0000-0000-0000-0000000d5a03') $$, 'This session is cancelled', 'an early cancel cannot be signed on to'); -- Refused.
reset role; -- Back to the test user.

-- Pay: two past late cancels on 12 Oct 2026 (4pm and 6pm, cancelled 1 hour before), one signed on (D) and one not (E).
delete from public.billing_pay_lines where account_id = '00000000-0000-0000-0000-000000000011' and work_date = '2026-10-12'; -- no old pay lines that day
insert into public.sessions (id, student_id, tutor_id, subject, level_kind, delivery, starts_at, ends_at, status, cancelled_at, cancelled_by_role, cancelled_by, signed_on_at) -- Adds them:
select v.id::uuid, :'cara', '00000000-0000-0000-0000-000000000011', 'General Maths', 'school', 'online', v.st, v.st + interval '1 hour', 'cancelled', -- 1 hour, cancelled,
       v.st - interval '1 hour', 'family', (select account_id from public.account_roles where role = 'parent' limit 1), v.son -- 1 hour before, by a parent, and any sign-on
from (values ('00000000-0000-0000-0000-0000000d5a04', timestamptz '2026-10-12 16:00 Australia/Adelaide', timestamptz '2026-10-12 16:00 Australia/Adelaide'), -- D: signed on
             ('00000000-0000-0000-0000-0000000d5a05', timestamptz '2026-10-12 18:00 Australia/Adelaide', null::timestamptz)) v(id, st, son); -- E: not signed on
update public.billing_settings set casual_min_enabled = false; -- (no top-ups, to keep the sums simple)
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- Signs in as the owner.
set local role authenticated; -- With the access rules on.
select public.billing_build_pay('2026-10-12', '2026-10-12'); -- Works out pay for that day.
reset role; -- Back to the test user.
select tests.eq((select coalesce(sum(minutes), 0) from public.billing_pay_lines where session_id = '00000000-0000-0000-0000-0000000d5a04' and kind = 'session'), 60::bigint, 'late cancel, signed on: full pay'); -- Checks D.
select tests.eq((select coalesce(sum(minutes), 0) from public.billing_pay_lines where session_id = '00000000-0000-0000-0000-0000000d5a05' and kind = 'late_cancel'), 30::bigint, 'late cancel, not signed on: 50%'); -- Checks E.
select tests.eq((select count(*) from public.billing_pay_lines where session_id = '00000000-0000-0000-0000-0000000d5a05' and kind = 'session'), 0::bigint, 'late cancel, not signed on: no full pay'); -- Checks E has no full pay.

-- Undoes everything this file did.
rollback;

-- Prints that every check in this file passed.
\echo '  no-show needs sign-on: all checks passed'
