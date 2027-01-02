-- Summary: checks that a new casual tutor's training block is not left
-- behind as busy time once their first session has happened (2 Jan 2027).
-- A session brought forward that happens before the block moves the block
-- to the 2 hours before that session, so the old block time can be booked.
-- A tutor who stops being casual before any session loses the block.
-- Reuses access_rules.test.sql people: tutor T3 (...13) and student Sam
-- Three. Times are fixed Adelaide clock times days away, so the result
-- does not depend on today's date. Everything is rolled back.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- Runs the change again (checks it can run twice).
\ir ../migrations/20270102600100_training_block_after_first_session.sql

-- Acts as the database itself, to set up.
select tests.claims(null);
-- T3 is a casual tutor with no sessions and no available times (so blocks sit straight before sessions).
delete from public.sessions where tutor_id = '00000000-0000-0000-0000-000000000013'; -- clears T3's sessions
delete from public.training_blocks where account_id = '00000000-0000-0000-0000-000000000013'; -- clears any block of T3
delete from public.tutor_availability where tutor_id = '00000000-0000-0000-0000-000000000013'; -- no available times
insert into public.billing_staff_pay (account_id, employment) values ('00000000-0000-0000-0000-000000000013', 'casual') -- T3 is casual
on conflict (account_id) do update set employment = 'casual'; -- (or updates them)
-- Keeps the day 10 days from now (Adelaide) as d10, for the first booked session.
select ((now() at time zone 'Australia/Adelaide')::date + 10) as d10 \gset

-- ---------------------------------------------------------------------------
-- 1. The first session is brought forward and happens before the block.
-- ---------------------------------------------------------------------------
-- T3's first session is booked for 4pm in 10 days.
insert into public.sessions (id, student_id, tutor_id, family_id, subject, level_kind, delivery, starts_at, ends_at, status) -- the first session:
select '47000000-0000-0000-0000-000000000001', st.id, '00000000-0000-0000-0000-000000000013', st.family_id, 'General Maths', 'school', 'online', -- Sam with T3, online,
       (:'d10'::date + time '16:00') at time zone 'Australia/Adelaide', (:'d10'::date + time '17:00') at time zone 'Australia/Adelaide', 'scheduled' -- 4pm to 5pm in 10 days
from public.students st where st.full_name = 'Sam Three'; -- (Sam's family)
select tests.eq((select (starts_at = (:'d10'::date + time '14:00') at time zone 'Australia/Adelaide')::int from public.training_blocks where account_id = '00000000-0000-0000-0000-000000000013'), 1, 'block booked 2pm to 4pm before the first session'); -- checks the block
-- The session is brought forward to 20 minutes ago and has started.
update public.sessions set starts_at = now() - interval '20 minutes', ends_at = now() + interval '40 minutes' where id = '47000000-0000-0000-0000-000000000001'; -- it is happening now
select tests.eq((select (ends_at <= now() and session_id = '47000000-0000-0000-0000-000000000001')::int from public.training_blocks where account_id = '00000000-0000-0000-0000-000000000013'), 1, 'block moved to before the session that happened'); -- no longer in the future
select tests.eq((select (checked_at is not null)::int from public.training_blocks where account_id = '00000000-0000-0000-0000-000000000013'), 1, 'no late alert for the moved block'); -- marked checked
-- A new session at the old block time (2pm to 3pm in 10 days) can now be booked.
insert into public.sessions (id, student_id, tutor_id, family_id, subject, level_kind, delivery, starts_at, ends_at, status) -- a session at the old block time:
select '47000000-0000-0000-0000-000000000002', st.id, '00000000-0000-0000-0000-000000000013', st.family_id, 'General Maths', 'school', 'online', -- Sam with T3, online,
       (:'d10'::date + time '14:00') at time zone 'Australia/Adelaide', (:'d10'::date + time '15:00') at time zone 'Australia/Adelaide', 'scheduled' -- 2pm to 3pm in 10 days
from public.students st where st.full_name = 'Sam Three'; -- (Sam's family)
select tests.eq((select count(*) from public.sessions where id = '47000000-0000-0000-0000-000000000002'), 1::bigint, 'old block time can be booked'); -- not refused
select tests.eq(private.training_block_clash('00000000-0000-0000-0000-000000000013', (:'d10'::date + time '15:00') at time zone 'Australia/Adelaide', (:'d10'::date + time '16:00') at time zone 'Australia/Adelaide')::int, 0, 'old block time is not busy in free times'); -- free-time lists agree

-- ---------------------------------------------------------------------------
-- 2. A block left behind earlier is put right by the update.
-- ---------------------------------------------------------------------------
update public.training_blocks set starts_at = (:'d10'::date + time '12:00') at time zone 'Australia/Adelaide', ends_at = (:'d10'::date + time '14:00') at time zone 'Australia/Adelaide', checked_at = null -- puts the block back in the future, as the old code left it
where account_id = '00000000-0000-0000-0000-000000000013'; -- (T3's block)
\ir ../migrations/20270102600100_training_block_after_first_session.sql
select tests.eq((select (ends_at <= now())::int from public.training_blocks where account_id = '00000000-0000-0000-0000-000000000013'), 1, 'left-behind block put right'); -- moved into the past

-- ---------------------------------------------------------------------------
-- 3. A tutor who stops being casual before any session loses the block.
-- ---------------------------------------------------------------------------
delete from public.sessions where tutor_id = '00000000-0000-0000-0000-000000000013'; -- T3 has no sessions again
delete from public.training_blocks where account_id = '00000000-0000-0000-0000-000000000013'; -- and no block
insert into public.sessions (id, student_id, tutor_id, family_id, subject, level_kind, delivery, starts_at, ends_at, status) -- a new first session:
select '47000000-0000-0000-0000-000000000003', st.id, '00000000-0000-0000-0000-000000000013', st.family_id, 'General Maths', 'school', 'online', -- Sam with T3, online,
       (:'d10'::date + time '16:00') at time zone 'Australia/Adelaide', (:'d10'::date + time '17:00') at time zone 'Australia/Adelaide', 'scheduled' -- 4pm to 5pm in 10 days
from public.students st where st.full_name = 'Sam Three'; -- (Sam's family)
select tests.eq((select count(*) from public.training_blocks where account_id = '00000000-0000-0000-0000-000000000013'), 1::bigint, 'block booked for the new first session'); -- booked
update public.billing_staff_pay set employment = 'part_time' where account_id = '00000000-0000-0000-0000-000000000013'; -- T3 becomes part-time
update public.sessions set starts_at = starts_at + interval '15 minutes', ends_at = ends_at + interval '15 minutes' where id = '47000000-0000-0000-0000-000000000003'; -- the session moves (so the block is looked at again)
select tests.eq((select count(*) from public.training_blocks where account_id = '00000000-0000-0000-0000-000000000013'), 0::bigint, 'block removed once no longer casual'); -- removed

-- Throws away everything this test did.
rollback;
-- Says this file passed.
\echo '  training block after first session: all checks passed'
