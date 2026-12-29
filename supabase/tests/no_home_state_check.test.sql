-- Summary: tests the 29 December 2026 file that stops asking tutors for the
-- check of their own state or territory (Carla, 29 Dec 2026). A tutor now
-- needs only the checks and training of the states and territories where
-- their students live. Uses tutor T2 from access_rules.test.sql, who holds
-- Victoria's checks and training only. Reuses its helpers (tests.eq).
-- Everything is undone at the end.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
begin; -- Starts a change that is undone at the end, so nothing is left behind.

-- Runs the file again: it must be safe to run twice.
\ir ../migrations/20261229100100_no_home_state_check.sql

-- No rule is left that comes from the tutor's own state.
select tests.eq((select count(*) from public.check_requirements where basis = 'tutor_state'), 0, 'no home-state check rules are left'); -- Checks every home-state rule is gone.

-- Students' states still have their rules (the change must not touch them).
select tests.eq((select (count(*) > 0)::int from public.check_requirements where basis = 'student_state' and state = 'SA'), 1, 'South Australian students still need their checks'); -- Checks SA rules remain,
select tests.eq((select (count(*) > 0)::int from public.check_requirements where basis = 'student_state' and state = 'VIC'), 1, 'Victorian students still need their checks'); -- and Victorian rules remain.

-- T2 lives in South Australia but holds only Victoria's checks.
update public.tutor_work_settings set work_state = 'SA' -- Moves T2's work state
where tutor_id = '00000000-0000-0000-0000-000000000012'; -- to South Australia.

-- T2 can still teach Victorian students: their home state adds nothing.
select tests.eq(private.tutor_cleared_for_state('00000000-0000-0000-0000-000000000012', 'VIC')::int, 1, 'tutor living in SA is cleared for VIC students with VIC checks only'); -- Checks T2 is cleared for Victoria.

-- T2 still cannot teach South Australian students without SA's checks.
select tests.eq(private.tutor_cleared_for_state('00000000-0000-0000-0000-000000000012', 'SA')::int, 0, 'tutor without SA checks is still not cleared for SA students'); -- Checks the student's state still decides.

-- The check list shows no "missing" line for T2's home state.
select tests.eq((select count(*) from public.tutor_check_status where tutor_id = '00000000-0000-0000-0000-000000000012' and status = 'missing'), 0, 'home state adds no missing check to the list'); -- Checks the list.

-- The list asks for the checks of the states where T2's students live.
select tests.eq((select count(*) from public.tutor_check_status where tutor_id = '00000000-0000-0000-0000-000000000012' and kind = 'wwcc_sa'), 0, 'no SA check asked for while all students are Victorian'); -- Checks SA is not asked for,
select tests.eq((select ('VIC' = any (private.tutor_needed_states('00000000-0000-0000-0000-000000000012')))::int), 1, 'Victoria asked for because a student lives there'); -- and Victoria is.

-- A tutor with no current students is asked for South Australia's checks (where CLG is based).
select tests.eq((select (private.tutor_needed_states(gen_random_uuid()) = array['SA']::public.au_state[])::int), 1, 'no students yet: South Australia asked for'); -- Checks the starting point.

-- An expired check still stops a tutor (the safety rule is unchanged).
update public.tutor_checks set expires_on = current_date - 1 -- Makes T2's Victorian check
where tutor_id = '00000000-0000-0000-0000-000000000012' and kind = 'wwc_vic'; -- expire yesterday.
select tests.eq(private.tutor_cleared_for_state('00000000-0000-0000-0000-000000000012', 'VIC')::int, 0, 'an expired student-state check still stops the tutor'); -- Checks T2 is no longer cleared.

rollback; -- Undoes everything above, so T2 is as before for later tests.
