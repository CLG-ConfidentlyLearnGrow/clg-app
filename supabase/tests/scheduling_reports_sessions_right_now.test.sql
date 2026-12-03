-- Summary: checks the dashboard measures (Carla's notes, 3 Dec 2026; plan
-- approved 4 Dec 2026):
--   * the Sessions part of a report counts moved sessions (who asked, per
--     student and per tutor), no-shows, family late cancels (under 2 hours),
--     tutor late cancels, and summaries written on time, late or not at all
--     with plans saved on time;
--   * every report now includes the Sessions part;
--   * the Right now figures are for admins only, and the overdue payments
--     part is only filled in for the owner.
-- Uses a quiet month in the past (March 2020), so nothing else in the test
-- database is counted. Reuses the earlier scheduling tests' people: Sam
-- Three, his parent Paula (...03), tutor T3 (...13) and the owner admin
-- (...a0). Everything is rolled back.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- Runs the change again (and twice), to check it is safe to run more than once.
\ir ../migrations/20261204200100_report_sessions_right_now.sql
\ir ../migrations/20261204200100_report_sessions_right_now.sql

-- ---------------------------------------------------------------------------
-- Setting up: seven sessions for Sam with T3 in March 2020
-- ---------------------------------------------------------------------------
select tests.claims(null); -- acts as the database itself while setting up
select id as sam, family_id as fam from public.students where full_name = 'Sam Three' \gset
-- A helper that adds a 1-hour session for Sam with T3 on a March 2020 day, with a given status, and gives back its id.
create function tests.report_session(p_day int, p_status public.session_status) returns uuid language sql as $f$ -- takes the day and status
  insert into public.sessions (student_id, tutor_id, family_id, subject, level_kind, delivery, starts_at, ends_at, status, cancelled_at) -- adds the session:
  select s.id, '00000000-0000-0000-0000-000000000013', s.family_id, 'General Maths', 'school', 'online', -- Sam with T3, online,
         (date '2020-03-01' + p_day + time '16:00') at time zone 'Australia/Adelaide', -- at 4pm on that day,
         (date '2020-03-01' + p_day + time '17:00') at time zone 'Australia/Adelaide', p_status, -- for an hour, with the status,
         case when p_status = 'cancelled' then (date '2020-03-01' + p_day) at time zone 'Australia/Adelaide' end -- and a cancel time if cancelled (changed below)
  from public.students s where s.full_name = 'Sam Three' -- (Sam's record)
  returning id -- gives back its id
$f$; -- end of the helper
select tests.report_session(1, 'completed') as s_on_time \gset
select tests.report_session(2, 'completed') as s_late \gset
select tests.report_session(3, 'completed') as s_missing \gset
select tests.report_session(4, 'no_show') as s_no_show \gset
select tests.report_session(5, 'cancelled') as s_family_late \gset
select tests.report_session(6, 'cancelled') as s_tutor_late \gset
select tests.report_session(7, 'cancelled') as s_family_early \gset
-- Who cancelled, and when.
update public.sessions set cancelled_by_role = 'family', cancelled_at = starts_at - interval '1 hour' where id = :'s_family_late'; -- the family, 1 hour before
update public.sessions set cancelled_by_role = 'tutor', cancelled_at = starts_at - interval '30 minutes' where id = :'s_tutor_late'; -- the tutor, 30 minutes before
update public.sessions set cancelled_by_role = 'family', cancelled_at = starts_at - interval '3 days' where id = :'s_family_early'; -- the family, 3 days before (not late)
-- Summaries: one the same evening (with a plan), one 3 days later, none for the third.
insert into public.session_notes (student_id, tutor_id, session_id, session_date, went_well, next_step, created_at) -- the two summaries:
select :'sam', '00000000-0000-0000-0000-000000000013', se.id, (se.starts_at at time zone 'Australia/Adelaide')::date, 'Fractions', 'Decimals', -- for Sam with T3,
       se.ends_at + case when se.id = :'s_on_time'::uuid then interval '2 hours' else interval '3 days' end -- written 2 hours or 3 days after
from public.sessions se where se.id in (:'s_on_time', :'s_late'); -- (the first two sessions)
insert into public.session_plans (note_id, student_id, tutor_id, focus, activities, created_at) -- a plan with the first summary:
select n.id, :'sam', '00000000-0000-0000-0000-000000000013', 'Decimals', 'Worked examples', n.created_at -- saved with it
from public.session_notes n where n.session_id = :'s_on_time'; -- (the first summary)
-- Two moves agreed in March 2020: one asked for by the family, one by the tutor.
insert into public.session_move_offers (session_id, student_id, tutor_id, offered_by_role, answer_by, from_starts_at, option_1, expires_at, status, moved_to, answered_at) -- the two moves:
select se.id, :'sam', '00000000-0000-0000-0000-000000000013', -- for Sam with T3,
       case when se.id = :'s_on_time'::uuid then 'family' else 'tutor' end, case when se.id = :'s_on_time'::uuid then 'tutor' else 'family' end, -- who asked and who answered,
       se.starts_at - interval '1 day', se.starts_at, se.starts_at - interval '2 hours', 'moved', se.starts_at, se.starts_at - interval '3 hours' -- moved by a day, agreed 3 hours before
from public.sessions se where se.id in (:'s_on_time', :'s_late'); -- (the first two sessions)

-- ---------------------------------------------------------------------------
-- The Sessions part of a report
-- ---------------------------------------------------------------------------
select private.report_session_figures('2020-03-01', '2020-03-31') as f \gset
select tests.eq((:'f'::jsonb #>> '{moves,total}')::bigint, 2::bigint, 'two moved sessions'); -- moves in total
select tests.eq((:'f'::jsonb #>> '{moves,asked_by_family}')::bigint, 1::bigint, 'one asked for by the family'); -- by the family
select tests.eq((:'f'::jsonb #>> '{moves,asked_by_tutor}')::bigint, 1::bigint, 'one asked for by the tutor'); -- by the tutor
select tests.eq((select count(*) from jsonb_array_elements(:'f'::jsonb #> '{moves,students}') e where e ->> 'name' = 'Sam Three' and (e ->> 'total')::int = 2), 1::bigint, 'moves are listed per student'); -- Sam's line
select tests.eq(jsonb_array_length(:'f'::jsonb #> '{moves,tutors}')::bigint, 1::bigint, 'moves are listed per tutor'); -- T3's line
select tests.eq((:'f'::jsonb #>> '{missed,no_shows}')::bigint, 1::bigint, 'one no-show'); -- no-shows
select tests.eq((:'f'::jsonb #>> '{missed,late_cancels}')::bigint, 1::bigint, 'one family late cancel (the early cancel is not counted)'); -- family late cancels
select tests.eq((:'f'::jsonb #>> '{missed,tutor_late_cancels}')::bigint, 1::bigint, 'one tutor late cancel'); -- tutor late cancels
select tests.eq((select count(*) from jsonb_array_elements(:'f'::jsonb #> '{missed,students}') e where e ->> 'name' = 'Sam Three'
  and (e ->> 'no_shows')::int = 1 and (e ->> 'late_cancels')::int = 1), 1::bigint, 'missed sessions are listed per student'); -- Sam's line
select tests.eq((:'f'::jsonb #>> '{summaries,sessions}')::bigint, 3::bigint, 'three sessions went ahead'); -- sessions with a summary due
select tests.eq((:'f'::jsonb #>> '{summaries,on_time}')::bigint, 1::bigint, 'one summary on time'); -- within 24 hours
select tests.eq((:'f'::jsonb #>> '{summaries,late}')::bigint, 1::bigint, 'one summary late'); -- later
select tests.eq((:'f'::jsonb #>> '{summaries,missing}')::bigint, 1::bigint, 'one summary missing'); -- none
select tests.eq((:'f'::jsonb #>> '{summaries,plans_on_time}')::bigint, 1::bigint, 'one plan on time'); -- plan within 24 hours
select tests.eq((select count(*) from jsonb_array_elements(:'f'::jsonb #> '{summaries,tutors}') e where (e ->> 'missing')::int = 1 and (e ->> 'late')::int = 1), 1::bigint, 'summaries are listed per tutor'); -- T3's line

-- Every report now includes the Sessions part.
select tests.eq((select (private.report_figures('2020-03-01', '2020-03-31') #>> '{sessions,moves,total}')::bigint), 2::bigint, 'reports include the Sessions part'); -- in the full figures

-- ---------------------------------------------------------------------------
-- Right now
-- ---------------------------------------------------------------------------
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- signs in as the owner
set role authenticated; -- the access rules apply
select tests.eq((select (public.report_right_now() -> 'overdue') is not null)::int::bigint, 1::bigint, 'the owner sees overdue payments'); -- money for the owner
select tests.eq((select (public.report_right_now() -> 'ssp' ->> 'spaces') is not null)::int::bigint, 1::bigint, 'the owner sees Student Success places'); -- places
select tests.eq((select jsonb_typeof(public.report_right_now() -> 'tutors') = 'array')::int::bigint, 1::bigint, 'the owner sees tutor capacity'); -- tutors
reset role; -- back to the test user
select tests.claims('00000000-0000-0000-0000-000000000003', 'aal2'); -- signs in as Paula (a parent)
set role authenticated; -- the access rules apply
do $$ begin -- tries to read the figures:
  perform public.report_right_now(); -- (should be refused)
  raise exception 'FAILED: a parent could read the Right now figures'; -- it was allowed
exception when insufficient_privilege then null; -- refused, as it should be
end $$; -- end of the check
reset role; -- back to the test user

-- Throws away everything this test did.
rollback;
\echo '  reports sessions and right now: all checks passed'
