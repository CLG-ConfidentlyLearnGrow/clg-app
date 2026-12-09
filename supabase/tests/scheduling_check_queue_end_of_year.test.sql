-- Summary: checks end-of-year reports and the check queue (Carla's notes,
-- 3 Dec 2026):
--   * a review whose term ends in November or December is an end-of-year
--     report, and a Term 3 review is not;
--   * a review waiting to be checked is no longer counted in the Progress
--     number (the Check queue tab counts it instead).
-- Reuses the earlier scheduling tests' people: Sam Three, tutor T3 (...13)
-- and the owner admin (...a0). Everything is rolled back.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- Runs the change again (and twice), to check it is safe to run more than once.
\ir ../migrations/20261209200100_check_queue_end_of_year.sql
\ir ../migrations/20261209200100_check_queue_end_of_year.sql

-- ---------------------------------------------------------------------------
-- Setting up: two reviews for Sam, one for Term 3 and one for Term 4
-- ---------------------------------------------------------------------------
select tests.claims(null); -- acts as the database itself while setting up
-- Finds Sam.
select id as sam from public.students where full_name = 'Sam Three' \gset
insert into public.term_reviews (student_id, tutor_id, term_label, term_starts_on, term_ends_on, summary, next_focus, recommendation, status, submitted_at) values -- the two reviews:
  (:'sam', '00000000-0000-0000-0000-000000000013', 'Term 3 2030', '2030-07-22', '2030-09-27', 'Good term', 'Fractions', 'continue', 'submitted', now()), -- Term 3, waiting to be checked
  (:'sam', '00000000-0000-0000-0000-000000000013', 'Term 4 2030', '2030-10-14', '2030-12-13', 'Great year', 'Algebra', 'continue', 'submitted', now()); -- Term 4, waiting to be checked

-- ---------------------------------------------------------------------------
-- End-of-year reports
-- ---------------------------------------------------------------------------
select tests.eq((select end_of_year from public.term_reviews where student_id = :'sam' and term_label = 'Term 4 2030')::int::bigint, 1::bigint, 'a Term 4 review is an end-of-year report'); -- yes
select tests.eq((select end_of_year from public.term_reviews where student_id = :'sam' and term_label = 'Term 3 2030')::int::bigint, 0::bigint, 'a Term 3 review is not'); -- no

-- ---------------------------------------------------------------------------
-- The Progress number no longer counts reviews
-- ---------------------------------------------------------------------------
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- signs in as the owner
set role authenticated; -- the access rules apply
select tests.eq((select n from public.to_do_counts() where area = 'admin' and section = 'progress')::bigint, -- the Progress number
  (select count(*) from public.list_notes_due() d where d.hours_since_end >= 12), 'the Progress number counts only overdue notes'); -- equals the overdue notes alone
select tests.eq((select count(*) from public.term_reviews where status = 'submitted' and student_id = :'sam'), 2::bigint, 'the owner sees both reviews to check'); -- both waiting
reset role; -- back to the test user

-- Throws away everything this test did.
rollback;
\echo '  check queue and end-of-year reports: all checks passed'
