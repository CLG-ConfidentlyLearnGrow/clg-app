-- Summary: tests set work for tutors and the "less than 2 hours of set work"
-- warning (Carla, 27 Dec 2026; migration 20261227300300_set_work_shortage.sql).
-- Checks: only full admins set or cancel work; a tutor sees only their own
-- and marks it done with a note; families see nothing; the ready minutes
-- count training still to do plus open set work; and the warning lists
-- tutors under 2 hours only.
-- Reuses access_rules.test.sql people: operations admin (...b0), tutor T1
-- (...11), tutor T2 (...12) and parent P1 (...01). Everything is rolled back.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- Runs the change twice (checks it can run more than once).
\ir ../migrations/20261227300300_set_work_shortage.sql
\ir ../migrations/20261227300300_set_work_shortage.sql

-- Acts as the database itself, to set up.
select tests.claims(null);
-- Starts with no modules, completions, assignments or set work, so only the ones below count.
delete from public.training_assignments; -- removes assignments
delete from public.training_completions; -- removes completions
delete from public.training_modules; -- removes modules
delete from public.tutor_set_work; -- removes set work
-- Makes sure both tutors are active.
update public.tutor_profiles set active = true where account_id in ('00000000-0000-0000-0000-000000000011', '00000000-0000-0000-0000-000000000012'); -- both active
-- One compulsory tutor module of 90 minutes, and one optional one of 60 minutes.
insert into public.training_modules (id, title, audience, stage, required, holds_matching, counts_toward_certified, minutes, status, position) values -- the modules:
  ('30000000-0000-0000-0000-0000000000a1', 'Compulsory module', 'tutor', 'ongoing', true, false, true, 90, 'published', 1), -- compulsory, 90 minutes
  ('30000000-0000-0000-0000-0000000000a2', 'Optional module', 'tutor', 'ongoing', false, false, true, 60, 'published', 2); -- optional, 60 minutes

-- ---------------------------------------------------------------------------
-- Ready minutes: compulsory training counts, optional does not (until assigned).
-- ---------------------------------------------------------------------------
select tests.eq((select training_minutes from private.set_work_ready_minutes('00000000-0000-0000-0000-000000000011')), 90, 'compulsory training to do counts'); -- 90, not 150
select tests.eq((select set_work_minutes from private.set_work_ready_minutes('00000000-0000-0000-0000-000000000011')), 0, 'no set work yet'); -- nothing set

-- ---------------------------------------------------------------------------
-- Setting work: only full admins.
-- ---------------------------------------------------------------------------
select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- acting as tutor T1
set local role authenticated; -- with the access rules on
select tests.fails_with($$ select public.set_work_add('00000000-0000-0000-0000-000000000011', 'Make flash cards', '', 30) $$, 'Only CLG owner or operations admins can set work', 'a tutor cannot set work'); -- refused
reset role; -- back to the test user

select tests.claims('00000000-0000-0000-0000-0000000000b0', 'aal2'); -- acting as the operations admin
set local role authenticated; -- with the access rules on
select tests.fails_with($$ select public.set_work_add('00000000-0000-0000-0000-000000000001', 'Make flash cards', '', 30) $$, 'Set work is for tutors', 'only tutors get set work'); -- a parent is refused
select tests.fails_with($$ select public.set_work_add('00000000-0000-0000-0000-000000000011', 'Make flash cards', '', 30, current_date - 1) $$, 'The due date has already passed', 'no past due dates'); -- a past date is refused
select public.set_work_add('00000000-0000-0000-0000-000000000011', 'Make flash cards', 'Ten cards on fractions.', 30) as w1 \gset
select public.set_work_add('00000000-0000-0000-0000-000000000012', 'Tidy the resource folder', '', 45) as w2 \gset
select tests.eq((select count(*) from public.tutor_set_work), 2::bigint, 'the admin sees all set work'); -- both pieces
reset role; -- back to the test user

-- ---------------------------------------------------------------------------
-- The tutor sees only their own, and marks it done with a note.
-- ---------------------------------------------------------------------------
select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- acting as tutor T1
set local role authenticated; -- with the access rules on
select tests.eq((select count(*) from public.tutor_set_work), 1::bigint, 'a tutor sees only their own set work'); -- just theirs
select tests.fails_with(format($$ select public.set_work_done(%L, '') $$, :'w1'), 'Please say briefly what you did', 'a note is needed'); -- refused without a note
select tests.fails_with(format($$ select public.set_work_done(%L, 'Did it') $$, :'w2'), 'not found', 'a tutor cannot finish someone else''s set work'); -- T2's is refused
select tests.fails_with($$ update public.tutor_set_work set status = 'done' $$, 'permission denied', 'nobody writes the table directly'); -- refused
reset role; -- back to the test user

select tests.claims(null); -- acts as the database itself
select tests.eq((select set_work_minutes from private.set_work_ready_minutes('00000000-0000-0000-0000-000000000011')), 30, 'open set work counts'); -- 30 minutes

-- ---------------------------------------------------------------------------
-- The warning: tutors with under 2 hours ready.
-- ---------------------------------------------------------------------------
select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- acting as tutor T1
set local role authenticated; -- with the access rules on
select tests.fails_with($$ select * from public.set_work_shortage() $$, 'Only CLG owner or operations admins', 'tutors cannot see the warning'); -- refused
reset role; -- back to the test user
select tests.claims('00000000-0000-0000-0000-0000000000b0', 'aal2'); -- acting as the operations admin
set local role authenticated; -- with the access rules on
select tests.eq((select count(*) from public.set_work_shortage() where account_id in ('00000000-0000-0000-0000-000000000011', '00000000-0000-0000-0000-000000000012')), 0::bigint, 'nobody listed with 2 hours or more ready'); -- T1 120, T2 135
select public.set_work_cancel(:'w2'); -- cancels T2's set work
select tests.eq((select total_minutes from public.set_work_shortage() where account_id = '00000000-0000-0000-0000-000000000012'), 90, 'T2 listed once short (90 minutes)'); -- T2 now short
select tests.fails_with(format($$ select public.set_work_cancel(%L) $$, :'w2'), 'already done or cancelled', 'cannot cancel twice'); -- refused
reset role; -- back to the test user

select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- acting as tutor T1
set local role authenticated; -- with the access rules on
select public.set_work_done(:'w1', 'Made ten fraction cards and saved them to the shared folder.'); -- T1 finishes their set work
select tests.eq((select (status = 'done')::int from public.tutor_set_work where id = :'w1'), 1, 'the tutor marked it done'); -- done
reset role; -- back to the test user

select tests.claims('00000000-0000-0000-0000-0000000000b0', 'aal2'); -- acting as the operations admin
set local role authenticated; -- with the access rules on
select tests.eq((select total_minutes from public.set_work_shortage() where account_id = '00000000-0000-0000-0000-000000000011'), 90, 'T1 listed once their set work is done'); -- T1 now short
select public.training_assign('00000000-0000-0000-0000-000000000011', '30000000-0000-0000-0000-0000000000a2', current_date + 14); -- assigns the optional module to T1
select tests.eq((select count(*) from public.set_work_shortage() where account_id = '00000000-0000-0000-0000-000000000011'), 0::bigint, 'an assigned module counts, so T1 is no longer short'); -- 150 ready
reset role; -- back to the test user

-- Families see no set work.
select tests.claims('00000000-0000-0000-0000-000000000001', 'aal2'); -- acting as parent P1
set local role authenticated; -- with the access rules on
select tests.eq((select count(*) from public.tutor_set_work), 0::bigint, 'a parent sees no set work'); -- nothing
reset role; -- back to the test user

-- Undoes everything this file did.
rollback;

-- Prints that every check in this file passed.
\echo '  set work and the under 2 hours warning: all checks passed'
