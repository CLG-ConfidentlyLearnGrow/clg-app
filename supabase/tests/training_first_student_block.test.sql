-- Summary: checks the 2-hour training block before a new casual tutor's
-- first student (Carla, 30 Dec 2026). Booking the first session books the
-- block (the 2 hours before it) and tells the tutor; moving the session
-- moves the block; cancelling it removes the block; part-time tutors get
-- none. A new casual tutor's compulsory modules are not due before the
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
-- A published compulsory safety module for tutors.
insert into public.training_modules (id, title, audience, stage, required, holds_matching, counts_toward_certified, minutes, status, position) values -- the module:
  ('43000000-0000-0000-0000-000000000001', 'Block safety module', 'tutor', 'starting', true, true, false, 10, 'published', 996); -- compulsory, holds matching

-- With no student yet, the module is not due and T3 is not held from matching.
select tests.eq((select count(*) from private.training_state('00000000-0000-0000-0000-000000000013', '43000000-0000-0000-0000-000000000001') s where s.state = 'to_do' and s.due_on is null), 1::bigint, 'no student yet: not due'); -- checks the state

-- T3's first session is booked for 4pm in three days (Adelaide).
insert into public.sessions (id, student_id, tutor_id, family_id, subject, level_kind, delivery, starts_at, ends_at, status) -- the session:
select '44000000-0000-0000-0000-000000000001', st.id, '00000000-0000-0000-0000-000000000013', st.family_id, 'General Maths', 'school', 'online', -- Sam, T3, online,
       ((private.training_today() + 3)::timestamp + time '16:00') at time zone 'Australia/Adelaide', ((private.training_today() + 3)::timestamp + time '17:00') at time zone 'Australia/Adelaide', 'scheduled' -- 4pm to 5pm in three days
from public.students st where st.full_name = 'Sam Three'; -- (Sam's family)
select tests.eq((select count(*) from public.training_blocks b join public.sessions se on se.id = b.session_id where b.account_id = '00000000-0000-0000-0000-000000000013' and b.ends_at = se.starts_at and b.starts_at = se.starts_at - interval '2 hours'), 1::bigint, 'block booked for the 2 hours before the first session'); -- checks the block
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

-- The session is cancelled: the block is removed.
update public.sessions set status = 'cancelled', cancelled_at = now(), cancelled_by_role = 'admin' where id = '44000000-0000-0000-0000-000000000001'; -- cancels it
select tests.eq((select count(*) from public.training_blocks where account_id = '00000000-0000-0000-0000-000000000013'), 0::bigint, 'block removed when the session is cancelled'); -- checks it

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
