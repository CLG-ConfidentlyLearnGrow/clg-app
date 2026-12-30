-- Summary: checks the 2-hour training block before a new casual tutor's
-- first student (Carla, 30 Dec 2026). Booking the first session books the
-- block (the 2 hours before it) and tells the tutor; moving the session
-- moves the block; cancelling it removes the block; part-time tutors get
-- none. The block sits inside the tutor's available times when 2 hours fit
-- (else straight before the session, and admins are told), is busy time,
-- and admins are told 30 minutes before the session if safety modules are
-- not finished. A new casual tutor's compulsory modules are not due before the
-- block, and they cannot start training before it. Reuses
-- access_rules.test.sql people: tutor T3 (...13) and student Sam Three.
-- Everything is rolled back.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- Runs the change again (checks it can run twice).
\ir ../migrations/20261231100100_training_first_student_block.sql

-- Acts as the database itself, to set up.
select tests.claims(null);
-- T3 is a casual tutor with no sessions yet.
delete from public.sessions where tutor_id = '00000000-0000-0000-0000-000000000013'; -- clears T3's sessions
insert into public.billing_staff_pay (account_id, employment) values ('00000000-0000-0000-0000-000000000013', 'casual') -- T3 is casual
on conflict (account_id) do update set employment = 'casual'; -- (or updates them)
delete from public.session_notices where account_id = '00000000-0000-0000-0000-000000000013'; -- clears T3's older notices, so only new ones are counted
delete from public.session_notices where kind = 'staff_alert'; -- clears older admin alerts, so only new ones are counted
delete from public.tutor_availability where tutor_id = '00000000-0000-0000-0000-000000000013'; -- T3 has no available times to start with
delete from public.away_dates where tutor_id = '00000000-0000-0000-0000-000000000013'; -- and no time off
-- A published compulsory safety module for tutors.
insert into public.training_modules (id, title, audience, stage, required, holds_matching, counts_toward_certified, minutes, status, position) values -- the module:
  ('43000000-0000-0000-0000-000000000001', 'Block safety module', 'tutor', 'starting', true, true, false, 10, 'published', 996), -- compulsory, holds matching
  ('43000000-0000-0000-0000-000000000002', 'Block course module', 'tutor', 'starting', true, false, true, 10, 'published', 997); -- compulsory, not a safety module
update public.training_modules set required_since = private.training_today() - 7 where id::text like '43000000-%'; -- compulsory since last week (so the test does not depend on the time of day)

-- With no student yet, the module is not due and T3 is not held from matching.
select tests.eq((select count(*) from private.training_state('00000000-0000-0000-0000-000000000013', '43000000-0000-0000-0000-000000000001') s where s.state = 'to_do' and s.due_on is null), 1::bigint, 'no student yet: not due'); -- checks the state

-- T3's first session is booked for 4pm in three days (Adelaide).
insert into public.sessions (id, student_id, tutor_id, family_id, subject, level_kind, delivery, starts_at, ends_at, status) -- the session:
select '44000000-0000-0000-0000-000000000001', st.id, '00000000-0000-0000-0000-000000000013', st.family_id, 'General Maths', 'school', 'online', -- Sam, T3, online,
       ((private.training_today() + 3)::timestamp + time '16:00') at time zone 'Australia/Adelaide', ((private.training_today() + 3)::timestamp + time '17:00') at time zone 'Australia/Adelaide', 'scheduled' -- 4pm to 5pm in three days
from public.students st where st.full_name = 'Sam Three'; -- (Sam's family)
select tests.eq((select count(*) from public.training_blocks b join public.sessions se on se.id = b.session_id where b.account_id = '00000000-0000-0000-0000-000000000013' and b.ends_at = se.starts_at and b.starts_at = se.starts_at - interval '2 hours' and b.outside_hours), 1::bigint, 'no available times: block is the 2 hours straight before the session'); -- checks the block
select tests.eq((select (count(*) > 0)::int from public.session_notices where kind = 'staff_alert' and title like 'Training block outside available times%'), 1, 'admins told the block is outside available times'); -- checks the admin alert
-- The block is busy time: another session cannot be booked into it.
select tests.fails(format($$insert into public.sessions (student_id, tutor_id, family_id, subject, level_kind, delivery, starts_at, ends_at, status) select st.id, %L, st.family_id, 'General Maths', 'school', 'online', %L::timestamptz, %L::timestamptz, 'scheduled' from public.students st where st.full_name = 'Sam Three'$$, -- a session in the block:
  '00000000-0000-0000-0000-000000000013', ((private.training_today() + 3)::timestamp + time '14:30') at time zone 'Australia/Adelaide', ((private.training_today() + 3)::timestamp + time '15:00') at time zone 'Australia/Adelaide'), 'no session booked into the block'); -- is refused
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-000000000013' and title = 'Training block booked'), 1::bigint, 'tutor told about the block'); -- checks the notice
-- The module is now due on the block's day, and not overdue yet.
select tests.eq((select count(*) from private.training_state('00000000-0000-0000-0000-000000000013', '43000000-0000-0000-0000-000000000001') s where s.state = 'to_do' and s.due_on = private.training_today() + 3), 1::bigint, 'due on the day of the block'); -- checks the state
-- T3 cannot start training before the block.
select tests.claims('00000000-0000-0000-0000-000000000013', 'aal2'); -- acting as tutor T3
set role authenticated; -- as a signed-in person
select tests.eq((public.training_allowed_today())::int, 0, 'no training before the block'); -- checks the answer
select tests.eq((select count(*) from public.training_blocks), 1::bigint, 'tutor sees their own block'); -- checks access
reset role; -- back to the database itself
-- Another tutor cannot see T3's block.
select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- acting as tutor T1
set role authenticated; -- as a signed-in person
select tests.eq((select count(*) from public.training_blocks where account_id = '00000000-0000-0000-0000-000000000013'), 0::bigint, 'another tutor cannot see the block'); -- checks access
reset role; -- back to the database itself

-- The session moves a day later: the block moves with it.
update public.sessions set starts_at = starts_at + interval '1 day', ends_at = ends_at + interval '1 day' where id = '44000000-0000-0000-0000-000000000001'; -- moves it
select tests.eq((select count(*) from public.training_blocks b join public.sessions se on se.id = b.session_id where b.account_id = '00000000-0000-0000-0000-000000000013' and b.starts_at = se.starts_at - interval '2 hours'), 1::bigint, 'block moved with the session'); -- checks the block
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-000000000013' and title = 'Training block moved'), 1::bigint, 'tutor told the block moved'); -- checks the notice

-- When the block has started, T3 can do training (the block is pretended to start now).
update public.training_blocks set starts_at = now() - interval '1 minute' where account_id = '00000000-0000-0000-0000-000000000013'; -- the block has started
select tests.claims('00000000-0000-0000-0000-000000000013', 'aal2'); -- acting as tutor T3
set role authenticated; -- as a signed-in person
select tests.eq((public.training_allowed_today())::int, 1, 'training allowed once the block starts'); -- allowed
reset role; -- back to the database itself

-- T3 adds available times 12pm to 3pm that weekday: the block moves inside them (1pm to 3pm).
insert into public.tutor_availability (tutor_id, weekday, starts_at, ends_at, online, in_person) -- the available time:
values ('00000000-0000-0000-0000-000000000013', extract(isodow from private.training_today() + 4)::smallint, '12:00', '15:00', true, false); -- on the session's weekday, online
update public.training_blocks set starts_at = now() + interval '1 day', ends_at = now() + interval '1 day 2 hours' where account_id = '00000000-0000-0000-0000-000000000013'; -- (puts the block back in the future first)
select private.training_place_block('00000000-0000-0000-0000-000000000013'); -- places it again
select tests.eq((select count(*) from public.training_blocks where account_id = '00000000-0000-0000-0000-000000000013' and not outside_hours -- inside their times,
  and starts_at = ((private.training_today() + 4)::timestamp + time '13:00') at time zone 'Australia/Adelaide' -- from 1pm
  and ends_at = ((private.training_today() + 4)::timestamp + time '15:00') at time zone 'Australia/Adelaide'), 1::bigint, 'block fits inside the available times'); -- to 3pm
-- Moving another session into the block is refused with a plain message.
insert into public.sessions (id, student_id, tutor_id, family_id, subject, level_kind, delivery, starts_at, ends_at, status) -- a later session:
select '44000000-0000-0000-0000-000000000002', st.id, '00000000-0000-0000-0000-000000000013', st.family_id, 'General Maths', 'school', 'online', -- Sam, T3, online,
       ((private.training_today() + 4)::timestamp + time '18:00') at time zone 'Australia/Adelaide', ((private.training_today() + 4)::timestamp + time '19:00') at time zone 'Australia/Adelaide', 'scheduled' -- 6pm to 7pm
from public.students st where st.full_name = 'Sam Three'; -- (Sam's family)
select tests.eq((select (private.move_time_problem(se, ((private.training_today() + 4)::timestamp + time '13:00') at time zone 'Australia/Adelaide', interval '0') like '%training block%')::int from public.sessions se where se.id = '44000000-0000-0000-0000-000000000002'), 1, 'moving a session into the block is refused'); -- checks the message
-- Due dates: the safety module is due on the block day; the other module 28 days later.
select tests.eq((select count(*) from private.training_state('00000000-0000-0000-0000-000000000013', '43000000-0000-0000-0000-000000000001') s where s.state = 'to_do' and s.due_on = private.training_today() + 4), 1::bigint, 'safety module due on the block day'); -- checks it
select tests.eq((select count(*) from private.training_state('00000000-0000-0000-0000-000000000013', '43000000-0000-0000-0000-000000000002') s where s.state = 'to_do' and s.due_on = private.training_today() + 4 + 28), 1::bigint, 'other module due 28 days after the block'); -- checks it
-- 30 minutes before the session, with the safety module not done: admins are told once.
update public.training_blocks set starts_at = now() - interval '100 minutes', ends_at = now() + interval '20 minutes', checked_at = null where account_id = '00000000-0000-0000-0000-000000000013'; -- the preparation time has begun
select tests.eq(private.training_block_checks(), 1, 'one tutor with safety training not finished'); -- runs the check
select tests.eq((select (count(*) > 0)::int from public.session_notices where kind = 'staff_alert' and title like 'Safety training not finished%'), 1, 'admins told'); -- checks the admin alert
select tests.eq(private.training_block_checks(), 0, 'told only once'); -- runs it again
-- When the block has ended, the unfinished safety module is overdue.
update public.training_blocks set starts_at = now() - interval '130 minutes', ends_at = now() - interval '10 minutes' where account_id = '00000000-0000-0000-0000-000000000013'; -- the block has ended
select tests.eq((select count(*) from private.training_state('00000000-0000-0000-0000-000000000013', '43000000-0000-0000-0000-000000000001') s where s.state = 'overdue'), 1::bigint, 'safety module overdue after the block'); -- checks it
-- The session is cancelled: the block is removed.
update public.sessions set status = 'cancelled', cancelled_at = now(), cancelled_by_role = 'admin' where id in ('44000000-0000-0000-0000-000000000001', '44000000-0000-0000-0000-000000000002'); -- cancels both
select tests.eq((select count(*) from public.training_blocks where account_id = '00000000-0000-0000-0000-000000000013'), 0::bigint, 'block removed when the sessions are cancelled'); -- checks it

-- A part-time tutor gets no block.
update public.billing_staff_pay set employment = 'part_time' where account_id = '00000000-0000-0000-0000-000000000013'; -- T3 becomes part-time
insert into public.sessions (student_id, tutor_id, family_id, subject, level_kind, delivery, starts_at, ends_at, status) -- another session:
select st.id, '00000000-0000-0000-0000-000000000013', st.family_id, 'General Maths', 'school', 'online', -- Sam, T3, online,
       ((private.training_today() + 5)::timestamp + time '16:00') at time zone 'Australia/Adelaide', ((private.training_today() + 5)::timestamp + time '17:00') at time zone 'Australia/Adelaide', 'scheduled' -- 4pm to 5pm in five days
from public.students st where st.full_name = 'Sam Three'; -- (Sam's family)
select tests.eq((select count(*) from public.training_blocks where account_id = '00000000-0000-0000-0000-000000000013'), 0::bigint, 'part-time tutor: no block'); -- checks it

-- Notices no longer say "set time".
select tests.eq((select count(*) from pg_proc where proname in ('training_assign', 'training_study_plan_check', 'training_term_review_ready') and prosrc like '%set time%'), 0::bigint, 'notices say paid for the time spent'); -- checks the wording

-- Throws away everything this test did.
rollback;
-- Says this file passed.
\echo '  training first student block: all checks passed'
