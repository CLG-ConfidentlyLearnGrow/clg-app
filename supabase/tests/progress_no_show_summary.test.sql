-- Summary: tests that a no-show becomes the session summary for that session
-- and earns no summary pay (Carla, 30 Dec 2026; migration
-- 20261230800100_no_show_session_summary.sql).
-- Reuses people from access_rules.test.sql: owner ...a0, tutor T1 ...11
-- (teaches Cara One), tutor T2 ...12 and parent P1 ...01 (Cara's parent).
-- Everything is rolled back.
-- Checks: recording a no-show writes an "Absent" summary marked as a
-- no-show; the family can see it and gets no notice; the session is not
-- listed as needing a summary; the plan from last time moves to the next
-- session; the no-show summary cannot be changed to say the student came,
-- and no plan can be written on it; no summary pay for a no-show; the
-- progress measures do not count it; and an admin correcting the session to
-- "Done", or deleting the session, removes it.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- Runs the change twice (checks it can run more than once).
\ir ../migrations/20261230800100_no_show_session_summary.sql
\ir ../migrations/20261230800100_no_show_session_summary.sql

-- Acts as the database itself, to set up.
select tests.claims(null);
-- Keeps Cara's student id as cara.
select id as cara from public.students where full_name = 'Cara One' \gset
-- Clears T1's sessions near now, so only this file's sessions are there (this transaction only).
delete from public.sessions where tutor_id = '00000000-0000-0000-0000-000000000011' and starts_at > now() - interval '8 days' and starts_at < now() + interval '8 days';
-- Three sessions with Cara and T1: last week's (L), one that started 30 minutes ago (A, T1 signed on), and next week's (N).
insert into public.sessions (id, student_id, tutor_id, subject, level_kind, delivery, starts_at, ends_at, status, signed_on_at) values -- Adds them:
  ('00000000-0000-0000-0000-0000000f5a01', :'cara', '00000000-0000-0000-0000-000000000011', 'General Maths', 'school', 'online', now() - interval '7 days 30 minutes', now() - interval '7 days' + interval '30 minutes', 'completed', now() - interval '7 days 30 minutes'), -- L, went ahead
  ('00000000-0000-0000-0000-0000000f5a02', :'cara', '00000000-0000-0000-0000-000000000011', 'General Maths', 'school', 'online', now() - interval '30 minutes', now() + interval '30 minutes', 'scheduled', now() - interval '30 minutes'), -- A, signed on
  ('00000000-0000-0000-0000-0000000f5a03', :'cara', '00000000-0000-0000-0000-000000000011', 'General Maths', 'school', 'online', now() + interval '7 days', now() + interval '7 days 1 hour', 'scheduled', null); -- N, next week
-- Last week's summary and its plan, which is for session A.
insert into public.session_notes (id, student_id, tutor_id, session_date, minutes, attendance, went_well, next_step, session_id) values -- the summary:
  ('00000000-0000-0000-0000-0000000f5b01', :'cara', '00000000-0000-0000-0000-000000000011', (now() at time zone 'Australia/Adelaide')::date - 7, 60, 'attended', 'Good work on fractions.', 'Order three fractions.', '00000000-0000-0000-0000-0000000f5a01'); -- for L
insert into public.session_plans (note_id, student_id, tutor_id, next_session_id, focus, activities) values -- the plan:
  ('00000000-0000-0000-0000-0000000f5b01', :'cara', '00000000-0000-0000-0000-000000000011', '00000000-0000-0000-0000-0000000f5a02', 'Order fractions', 'Fraction wall'); -- for A

-- T1 records A as a no-show.
select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- Signs in as tutor T1 with two-step sign-in.
set local role authenticated; -- With the access rules on.
select public.record_session_outcome('00000000-0000-0000-0000-0000000f5a02', 'no_show'); -- Records the no-show.
reset role; -- Back to the test user.

-- The no-show is now A's summary: absent, marked as a no-show, no minutes.
select tests.eq((select count(*) from public.session_notes where session_id = '00000000-0000-0000-0000-0000000f5a02' and no_show and attendance = 'absent' and minutes is null and tutor_id = '00000000-0000-0000-0000-000000000011'), 1::bigint, 'the no-show is the session summary'); -- One summary, as expected.
-- Keeps its id as ns.
select id as ns from public.session_notes where session_id = '00000000-0000-0000-0000-0000000f5a02' \gset
-- The family gets no notice for it.
select tests.eq((select count(*) from public.progress_notices where note_id = :'ns'), 0::bigint, 'no family notice for a no-show summary'); -- None sent.
-- The plan from last week moved on to next week's session N.
select tests.eq((select count(*) from public.session_plans where note_id = '00000000-0000-0000-0000-0000000f5b01' and next_session_id = '00000000-0000-0000-0000-0000000f5a03'), 1::bigint, 'the plan carries over to the next session'); -- Now for N.

-- Cara's parent can see the no-show summary; another tutor cannot.
select tests.claims('00000000-0000-0000-0000-000000000001', 'aal1'); -- Signs in as parent P1.
set local role authenticated; -- With the access rules on.
select tests.eq((select count(*) from public.session_notes where id = :'ns' and no_show), 1::bigint, 'the family sees the no-show summary'); -- Seen.
reset role; -- Back to the test user.
select tests.claims('00000000-0000-0000-0000-000000000012', 'aal2'); -- Signs in as tutor T2.
set local role authenticated; -- With the access rules on.
select tests.eq((select count(*) from public.session_notes where id = :'ns'), 0::bigint, 'another tutor does not see it'); -- Not seen.
reset role; -- Back to the test user.

-- T1 is not asked for a summary for A, cannot change it to say Cara came, and cannot add a plan to it.
select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- Signs in as tutor T1.
set local role authenticated; -- With the access rules on.
select tests.eq((select count(*) from public.list_notes_due() d where d.session_id = '00000000-0000-0000-0000-0000000f5a02'), 0::bigint, 'a no-show is not listed as needing a summary'); -- Not listed.
select tests.fails_with(format($$ update public.session_notes set attendance = 'attended' where id = %L $$, :'ns'), 'recorded as a no-show', 'the no-show summary cannot say the student came'); -- Refused.
select tests.fails_with(format($$ select public.save_session_plan(%L, 'New focus', 'New activities') $$, :'ns'), 'carries over to the next one', 'no plan on a no-show summary'); -- Refused.
reset role; -- Back to the test user.

-- Summary pay: on 5 Oct 2026, a completed session earns 15 minutes and a no-show earns none.
delete from public.billing_pay_lines where account_id = '00000000-0000-0000-0000-000000000011' and work_date = '2026-10-05'; -- no old pay lines that day
insert into public.billing_staff_pay (account_id, employment, school_rate_cents) values ('00000000-0000-0000-0000-000000000011', 'casual', 4000) -- T1 has a rate,
  on conflict (account_id) do update set school_rate_cents = 4000; -- (or gets one).
insert into public.sessions (id, student_id, tutor_id, subject, level_kind, delivery, starts_at, ends_at, status, signed_on_at, worked_from, worked_to) -- Adds two sessions that day:
select v.id::uuid, :'cara', '00000000-0000-0000-0000-000000000011', 'General Maths', 'school', 'online', v.st, v.st + interval '1 hour', 'scheduled', v.st, v.st, v.st + interval '1 hour' -- an hour each, signed on and worked
from (values ('00000000-0000-0000-0000-0000000f5a04', timestamptz '2026-10-05 16:00 Australia/Adelaide'), -- D: will be done
             ('00000000-0000-0000-0000-0000000f5a05', timestamptz '2026-10-05 18:00 Australia/Adelaide')) v(id, st); -- S: will be a no-show
update public.sessions set status = 'completed' where id = '00000000-0000-0000-0000-0000000f5a04'; -- D went ahead
update public.sessions set status = 'no_show' where id = '00000000-0000-0000-0000-0000000f5a05'; -- S was a no-show
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- Signs in as the owner.
set local role authenticated; -- With the access rules on.
select public.billing_build_summary_pay('2026-10-05', '2026-10-05'); -- Works out summary pay for that day.
reset role; -- Back to the test user.
select tests.eq((select count(*) from public.billing_pay_lines where session_id = '00000000-0000-0000-0000-0000000f5a04' and kind = 'summary'), 1::bigint, 'a session that went ahead earns summary pay'); -- D has its line.
select tests.eq((select count(*) from public.billing_pay_lines where session_id = '00000000-0000-0000-0000-0000000f5a05' and kind = 'summary'), 0::bigint, 'a no-show earns no summary pay'); -- S has none.
select tests.eq((select count(*) from public.session_notes where session_id = '00000000-0000-0000-0000-0000000f5a05' and no_show), 1::bigint, 'any no-show gets its summary'); -- S has its no-show summary.
-- Deleting a no-show session removes its no-show summary too.
select id as sns from public.session_notes where session_id = '00000000-0000-0000-0000-0000000f5a05' \gset
delete from public.sessions where id = '00000000-0000-0000-0000-0000000f5a05'; -- Deletes S.
select tests.eq((select count(*) from public.session_notes where id = :'sns'), 0::bigint, 'deleting the session removes its no-show summary'); -- Gone.

-- The progress measures do not count no-show summaries as written by the tutor.
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- Signs in as the owner.
set local role authenticated; -- With the access rules on.
select tests.eq((select coalesce(sum(m.notes), 0) from public.progress_measures('2026-10-05', '2026-10-05') m where m.tutor_id = '00000000-0000-0000-0000-000000000011'), 0::bigint, 'no-show summaries are not counted as written'); -- None counted.
-- An admin corrects A to "Done": the no-show summary goes, so a real one is asked for.
select public.record_session_outcome('00000000-0000-0000-0000-0000000f5a02', 'completed'); -- Corrects A.
reset role; -- Back to the test user.
select tests.eq((select count(*) from public.session_notes where session_id = '00000000-0000-0000-0000-0000000f5a02'), 0::bigint, 'correcting to Done removes the no-show summary'); -- Gone.

-- The draft tutor contracts say the 15 minutes are not paid for a no-show.
select tests.eq((select count(*) from public.employment_contract_templates where status = 'draft' and body not like '%15 minutes in 2.2 are not paid for a no-show%' and (body like '%record a no-show in the CLG App.%' or body like '%(the family loses the time they missed).%')), 0::bigint, 'draft contracts updated'); -- None left with the old wording.

-- Undoes everything this file did.
rollback;
