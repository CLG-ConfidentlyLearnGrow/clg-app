-- Summary: four fixes from testing on 2 Jan 2027.
--   1. The database now works in Adelaide time. It ran on UTC time, so
--      "today" in the database (current_date, and any time turned into a
--      date) was still yesterday in Adelaide between midnight and 10:30 am
--      (9:30 am in winter). For example Matching > Gaps and Students waiting
--      showed "-1 days", and check expiry, under-18 checks, booking end
--      dates, renewals and deletion warning dates could be a day out in the
--      morning. CLG is based in South Australia, so the database's clock
--      setting is now Australia/Adelaide. Stored times do not change (they
--      are kept as exact moments); only "today" and dates worked out from a
--      time now follow Adelaide, and summer time is handled automatically.
--   2. Admin > Billing > Family billing showed "No billing plan yet" for
--      every family, because signed-in admins were never allowed to read
--      when and by whom a plan was chosen, so the whole read failed. They
--      can now read those two columns (the table's own rules still decide
--      which families each person sees).
--   3. Matching found no tutor when the tutor and the family wrote the same
--      subject in different ways (for example "Essential Mathematics" and
--      "Mathematics: Essential"), so Matching > Gaps listed a student with
--      no tutor although one teaches it. Subjects are now compared the same
--      tidied way the curriculum matching already uses (private.norm_subject),
--      which also covers every subject tutors have already entered.
--   4. Reports counted a new learner who has not chosen a subject yet (for
--      example a new adult learner) as "Did not go ahead". They now count as
--      still waiting until they choose a subject.
-- Safe to run more than once.

-- ---------------------------------------------------------------------------
-- 1. Adelaide time for the whole database
-- ---------------------------------------------------------------------------
do $$ -- runs this step once:
begin -- Starts the step.
  execute format('alter database %I set timezone to %L', current_database(), 'Australia/Adelaide'); -- sets this database's clock to Adelaide (for every new connection)
end; -- Ends the step.
$$; -- (end of the step)
set timezone to 'Australia/Adelaide'; -- and uses Adelaide time for the rest of this run too

-- ---------------------------------------------------------------------------
-- 2. Admins can read when a billing plan was chosen
-- ---------------------------------------------------------------------------
grant select (plan_chosen_at, plan_chosen_by) on public.billing_accounts to authenticated; -- lets signed-in people read these two columns (row rules still limit whose)

-- ---------------------------------------------------------------------------
-- 3. Tutor and student subjects compared the same tidied way
-- ---------------------------------------------------------------------------
-- Whether a tutor teaches a subject at a level (used by matching, offers,
-- bookings and tutor changes). Same as before, except the subject names are
-- tidied on both sides before comparing.
create or replace function private.tutor_teaches(p_tutor uuid, p_subject text, p_level text) -- the tutor, the subject and the level asked about,
returns boolean -- yes or no
language sql stable security definer -- reads with full access (it only answers yes or no)
set search_path = '' -- (names are written in full, so nothing can be swapped in)
as $$ -- the steps start here
  select exists ( -- yes when there is
    select 1 from public.tutor_teaching t -- a subject the tutor teaches
    where t.tutor_id = p_tutor -- for this tutor,
      and private.norm_subject(t.subject) = private.norm_subject(p_subject) -- with the same subject once both names are tidied,
      and private.year_level_rank(p_level) -- and the level asked about
          between private.year_level_rank(t.from_level) and private.year_level_rank(t.to_level) -- inside the tutor's range
  ) -- (end of the check)
$$; -- the steps end here

-- The level a student works at in a subject: their working level for that
-- subject if one is set, otherwise their year level. Same as before, except
-- the subject names are tidied on both sides before comparing.
create or replace function private.matching_level(p_student uuid, p_subject text) -- the student and the subject,
returns text -- the level, as text
language sql stable security definer -- reads with full access (it only gives back a level)
set search_path = '' -- (names are written in full, so nothing can be swapped in)
as $$ -- the steps start here
  select coalesce( -- the first of:
    (select ss.working_level from public.student_subjects ss -- the working level
     where ss.student_id = p_student and private.norm_subject(ss.subject) = private.norm_subject(p_subject) -- for this student and subject (names tidied),
       and ss.working_level is not null -- when one is set,
     limit 1), -- (just one)
    (select s.year_level from public.students s where s.id = p_student) -- otherwise the student's year level
  ) -- (end of the choice)
$$; -- the steps end here

-- ---------------------------------------------------------------------------
-- 4. Reports: a learner with no subject yet is still waiting
-- ---------------------------------------------------------------------------
-- Changes one line of the monthly report figures in place: a learner counts
-- as waiting when they have no subject yet, as well as when matching is still
-- finding them a tutor. (A second run finds the old words gone and changes nothing.)
select private.retarget_function( -- changes the report figures function:
  'private.report_figures', -- this function,
  'exists (select 1 from private.matching_rows() r where r.student_id = s.id', -- where it only asked "is matching still finding a tutor",
  'not exists (select 1 from public.student_subjects ss0 where ss0.student_id = s.id) or exists (select 1 from private.matching_rows() r where r.student_id = s.id' -- to also count "no subject chosen yet" as waiting
); -- (end of the change)
