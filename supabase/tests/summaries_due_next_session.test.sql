-- Summary: checks Carla's 27 Dec 2026 summary rules:
--   * a summary is due by the student's next session, or within 24 hours of
--     the session, whichever is first;
--   * the tutor is reminded 2 hours before it is due (or 6 hours after the
--     session, if sooner), and admins are told once it is overdue;
--   * "noted on time" means by the due time;
--   * no gap is left after a session for summary time;
--   * plans for the next session follow the same due time.
-- Reuses the earlier tests' people: tutor T3 (...13) and Sam Three.
-- Everything runs inside one transaction that is rolled back at the end.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- Acts as the database itself.
select tests.claims(null);
-- Runs the change (twice, to check it is safe to run more than once), after the older files earlier tests put back.
\ir ../migrations/20261227300200_summary_due_next_session.sql
\ir ../migrations/20261227300200_summary_due_next_session.sql

-- Keeps Sam's student id as sam.
select id as sam from public.students where full_name = 'Sam Three' \gset
-- Removes Sam's sessions from earlier tests (inside this transaction only), so only the sessions below count.
delete from public.sessions where student_id = :'sam';
-- A session for Sam with tutor T3, given its start and status; gives back its id.
create function tests.sam_session(p_start timestamptz, p_status text) returns uuid language sql as $$ -- (takes the start and status)
  insert into public.sessions (student_id, tutor_id, family_id, subject, level_kind, delivery, starts_at, ends_at, status) -- Adds the session:
  select s.id, '00000000-0000-0000-0000-000000000013', s.family_id, 'General Maths', 'school', 'online', p_start, p_start + interval '1 hour', p_status::public.session_status -- 1 hr, online,
  from public.students s where s.full_name = 'Sam Three' -- (Sam's family)
  returning id -- and hands back its id.
$$; -- (end of the helper)

-- A session that ended 3 hours ago, with the next one in 1 hour: due at the next session.
select tests.sam_session(date_trunc('minute', now()) - interval '4 hours', 'completed') as near \gset
select tests.sam_session(date_trunc('minute', now()) + interval '1 hour', 'scheduled') as next_one \gset
select tests.eq((private.note_due_at(:'near') = (select starts_at from public.sessions where id = :'next_one'))::int, 1, 'due at the next session when that is sooner'); -- Checks the due time.
-- A session that ended 30 hours ago with no session soon after: due 24 hours after it ended.
select tests.sam_session(date_trunc('minute', now()) - interval '31 hours', 'completed') as old_one \gset
select tests.eq((private.note_due_at(:'old_one') = (select ends_at + interval '24 hours' from public.sessions where id = :'old_one'))::int, 1, 'due 24 hr after when no session is sooner'); -- Checks the due time.

-- Clears earlier reminders for these sessions, then runs the job.
delete from public.progress_notices where session_id in (:'near', :'old_one'); -- (none expected)
select private.queue_note_reminders(); -- Runs the reminder job.
select tests.eq((select count(*) from public.progress_notices where session_id = :'near' and kind = 'note_reminder'), 1, 'tutor reminded 2 hr before the next session'); -- Checks the tutor's reminder.
select tests.eq((select count(*) from public.progress_notices where session_id = :'near' and kind = 'note_overdue'), 0, 'admins not told before it is due'); -- Checks admins wait.
select tests.eq(((select count(*) from public.progress_notices where session_id = :'old_one' and kind = 'note_overdue') > 0)::int, 1, 'admins told once overdue'); -- Checks admins are told.

-- The due times are listed for staff.
select tests.claims('00000000-0000-0000-0000-000000000013', 'aal2'); -- Signs in as tutor T3 with two-step sign-in.
set local role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.eq((select count(*) from public.list_notes_due_at() where session_id = :'near'), 1, 'due time listed for the tutor'); -- Checks the tutor sees it.
reset role; -- Goes back to the all-powerful test user (access rules off).
select tests.claims('00000000-0000-0000-0000-000000000004'); -- Signs in as parent P4.
set local role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.eq((select count(*) from public.list_notes_due_at()), 0, 'a parent sees no due times'); -- Checks: nothing for families.
reset role; -- Goes back to the all-powerful test user (access rules off).
select tests.claims(null); -- Acts as the database itself.

-- "Noted on time" uses the due time.
select tests.eq((strpos(pg_get_functiondef('public.progress_measures(date, date)'::regprocedure), 'h.noted_at <= h.due_at') > 0)::int, 1, 'on time means by the due time'); -- Checks the measure.

-- No gap is left after a session for summary time.
select tests.eq((private.summary_gap(true) = interval '0')::int, 1, 'no summary gap'); -- Checks the gap.

-- Plans for the next session follow the same due time.
-- Earlier test files re-run older changes that put back a shorter list of
-- notice kinds; this puts the plan kinds back (as they are in the live app).
do $$ -- a short block:
declare v_def text; -- the current list of notice kinds
begin -- start
  select pg_get_constraintdef(oid) into v_def from pg_constraint where conname = 'progress_notices_kind_check'; -- reads the list
  if strpos(v_def, 'plan_reminder') > 0 then return; end if; -- already there: nothing to do
  alter table public.progress_notices drop constraint progress_notices_kind_check; -- removes the short list
  execute 'alter table public.progress_notices add constraint progress_notices_kind_check ' -- adds it back
    || replace(v_def, 'ARRAY[', 'ARRAY[''plan_reminder''::text, ''plan_overdue''::text, '); -- with the plan kinds added
end; -- finish
$$; -- end of the block
-- Summaries (student came, no plan yet) for the near session and the old one.
insert into public.session_notes (student_id, tutor_id, session_id, session_date, minutes, attendance, went_well, next_step) -- Adds the two summaries:
select :'sam', '00000000-0000-0000-0000-000000000013', se.id, se.starts_at::date, 60, 'attended', 'Good work on fractions.', 'Order three fractions.' -- came, with a next step,
from public.sessions se where se.id in (:'near', :'old_one'); -- (for those two sessions)
delete from public.progress_notices where session_id in (:'near', :'old_one') and kind in ('plan_reminder', 'plan_overdue'); -- Clears any plan notices (none expected).
select private.queue_plan_reminders(); -- Runs the plan job.
select tests.eq((select count(*) from public.progress_notices where session_id = :'near' and kind = 'plan_reminder'), 1::bigint, 'tutor reminded about the plan before it is due'); -- Checks the tutor's plan reminder.
select tests.eq((select count(*) from public.progress_notices where session_id = :'near' and kind = 'plan_overdue'), 0::bigint, 'admins not told about the plan before it is due'); -- Checks admins wait.
select tests.eq(((select count(*) from public.progress_notices where session_id = :'old_one' and kind = 'plan_overdue') > 0)::int, 1, 'admins told once the plan is overdue'); -- Checks admins are told.

-- Undoes everything above.
rollback;

-- Prints that every check in this file passed.
\echo '  summaries due by the next session or 24 hr: all checks passed'
