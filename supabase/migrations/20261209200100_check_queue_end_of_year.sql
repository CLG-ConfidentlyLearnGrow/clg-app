-- Summary: the check queue and end-of-year reports (progress module), from
-- Carla's notes of 3 Dec 2026 (plan approved the same day): "your check
-- queue for term reviews and end-of-year reports".
--
--   * A review for the last term of the school year (Term 4 at school, or
--     the second semester at university or TAFE) is called an
--     "End-of-year report" everywhere people see it. In Australia that term
--     always ends in November or December, so the review knows it is an
--     end-of-year report from its end date.
--   * Reviews waiting to be checked move from the Progress section to one
--     Check queue page, so the Progress number no longer counts them (the
--     Check queue tab has its own number).
--
-- Progress writes only its own table (term_reviews) and the shared to-do
-- counts function. Safe to run more than once. Run after
-- 20261111700100_to_do_counts.sql.

-- ---------------------------------------------------------------------------
-- 1. Which reviews are end-of-year reports
-- ---------------------------------------------------------------------------
alter table public.term_reviews add column if not exists end_of_year boolean -- whether the review is an end-of-year report:
  generated always as (extract(month from term_ends_on) >= 11) stored; -- yes when its term ends in November or December

-- ---------------------------------------------------------------------------
-- 2. The Progress number no longer counts reviews (the Check queue does)
-- ---------------------------------------------------------------------------
do $$ -- a one-off block
declare -- working values:
  v_def text; -- the function's current code
  v_old text := 'n := (select count(*) from public.term_reviews where status = ''submitted'')'; -- the part to change
begin -- start
  if to_regprocedure('public.to_do_counts()') is null then return; end if; -- not there: nothing to do
  v_def := pg_catalog.pg_get_functiondef('public.to_do_counts()'::regprocedure); -- reads its current code
  if strpos(v_def, v_old) > 0 then -- still counting reviews under Progress:
    v_def := replace(v_def, v_old, 'n := 0 -- term reviews are counted on the Check queue tab (9 Dec 2026)'); -- stops counting them there (the line after it adds overdue notes)
    execute v_def; -- saves the changed function
  end if; -- done
end; -- finish
$$; -- end of the block
