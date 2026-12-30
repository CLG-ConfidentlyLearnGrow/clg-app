-- Summary: tests for a tutor's time off that still allows online tutoring
-- (Carla, 30 Dec 2026). Runs after scheduling_away.test.sql and reuses its
-- people: owner admin (...a0), tutors T3 (...13, free Mondays 3pm to 7pm,
-- online and in person) and T4 (...14), parents P3 (...03, Sam Three's
-- parent) and the Alpha Library. Checks: only a tutor can choose online
-- during time off; the hours must be chosen and sensible; the different
-- times are seen only by the tutor and admins; sessions that fit the online
-- offer stay booked and off the admin list; sessions that do not fit are
-- listed; full time off still blocks everything; make-up free times follow
-- the online hours; every away check uses the new rule. Everything is
-- rolled back.

-- Starts a transaction so nothing here is kept.
begin; -- Starts the transaction.
-- Runs this database change again (checks it can run twice).
\ir ../migrations/20261230600100_away_online_tutoring.sql

select tests.claims(null); -- Signs out, so no one is signed in.
-- Keeps Sam's student id as sam.
select id as sam from public.students where full_name = 'Sam Three' \gset
-- Keeps Alpha Library's id as lib_a.
select id as lib_a from public.libraries where name = 'Alpha Library' \gset
-- Keeps a Monday about ten weeks ahead as d0 (clear of every earlier test's sessions).
select (current_date + 70 + ((8 - extract(isodow from current_date)::int) % 7)) as d0 \gset
\set t3 '00000000-0000-0000-0000-000000000013'
-- (tutor T3's account id)

-- ---------------------------------------------------------------------------
-- Every away check now uses the new rule
-- ---------------------------------------------------------------------------
select tests.eq((select count(*) from unnest(array[ -- Checks each function's code uses away_blocks:
  'private.make_sessions(uuid, date)', -- weekly sessions,
  'public.offer_one_off(uuid, uuid, date, time, integer, public.session_delivery, uuid, text)', -- one-off sessions,
  'private.makeup_time_problem(public.sessions, timestamptz, interval)', -- make-up times,
  'private.move_time_problem(public.sessions, timestamptz, interval)' -- and moved sessions.
]) f where pg_get_functiondef(f::regprocedure) like '%private.away_blocks(%'), 4, 'every away check uses the online rule'); -- (all four)

-- ---------------------------------------------------------------------------
-- Adding time off with online tutoring
-- ---------------------------------------------------------------------------
select tests.claims('00000000-0000-0000-0000-000000000003'); -- Signs in as Sam's parent.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.fails_with(format($$select public.add_away_dates(null, %L, %L::date, %L::date, null, null, true, 'usual')$$, :'sam', :'d0', :'d0'), 'only for a tutor', 'a family cannot choose online during time off'); -- Checks this is refused: online for a student.
reset role; -- Goes back to the all-powerful test user.

select tests.claims(:'t3', 'aal2'); -- Signs in as tutor T3 with two-step sign-in.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.fails_with(format($$select public.add_away_dates(%L, null, %L::date, %L::date, null, null, true)$$, :'t3', :'d0', :'d0'), 'usual times or in different times', 'online needs a kind of hours'); -- Checks this is refused: no hours chosen.
select tests.fails_with(format($$select public.add_away_dates(%L, null, %L::date, %L::date, null, null, true, 'different', '[]')$$, :'t3', :'d0', :'d0'), 'at least one day and time', 'different hours need a time'); -- Checks this is refused: no times.
select tests.fails_with(format($$select public.add_away_dates(%L, null, %L::date, %L::date, null, null, true, 'different', '[{"weekday":1,"starts_at":"11:00","ends_at":"09:00"}]')$$, :'t3', :'d0', :'d0'), 'end after it starts', 'times must be in order'); -- Checks this is refused: ends before it starts.
select tests.fails_with(format($$select public.add_away_dates(%L, null, %L::date, %L::date, null, null, true, 'different', '[{"weekday":1,"starts_at":"09:10","ends_at":"11:00"}]')$$, :'t3', :'d0', :'d0'), 'on the hour', 'times on the quarter hour'); -- Checks this is refused: 9:10am.
select tests.fails_with(format($$select public.add_away_dates(%L, null, %L::date, %L::date, null, null, true, 'different', '[{"weekday":9,"starts_at":"09:00","ends_at":"11:00"}]')$$, :'t3', :'d0', :'d0'), 'Choose a day', 'a real day of the week'); -- Checks this is refused: day 9.
select tests.fails_with(format($$select public.add_away_dates(%L, null, %L::date, %L::date, null, null, true, 'different', '[{"weekday":1,"starts_at":"soon","ends_at":"11:00"}]')$$, :'t3', :'d0', :'d0'), 'could not be read', 'a time that is not a time'); -- Checks this is refused: "soon".
-- Week 1 (d0): still tutoring online in the usual online times.
select tests.eq(public.add_away_dates(:'t3', null, :'d0'::date, :'d0'::date, 'Holiday', null, true, 'usual'), 0, 'time off with usual online times saved'); -- Checks: saved, nothing cancelled.
-- Week 2 (d0 + 7): still tutoring online, Mondays 8am to 11am only.
select tests.eq(public.add_away_dates(:'t3', null, :'d0'::date + 7, :'d0'::date + 7, 'Holiday', null, true, 'different', '[{"weekday":1,"starts_at":"08:00","ends_at":"11:00"}]'), 0, 'time off with different online times saved'); -- Checks: saved, nothing cancelled.
-- Week 3 (d0 + 14): full time off.
select tests.eq(public.add_away_dates(:'t3', null, :'d0'::date + 14, :'d0'::date + 14, 'Holiday'), 0, 'full time off saved'); -- Checks: saved, nothing cancelled.
select tests.eq((select count(*) from public.away_online_times), 1, 'the tutor sees their different times'); -- Checks: one time visible to the tutor.
select tests.fails($$insert into public.away_online_times (away_id, weekday, starts_at, ends_at) select id, 2, '09:00', '10:00' from public.away_dates$$, 'tutor writes the times table directly'); -- Checks this is refused: writing the table directly.
reset role; -- Goes back to the all-powerful test user.

select tests.claims('00000000-0000-0000-0000-000000000014', 'aal2'); -- Signs in as another tutor, T4.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.eq((select count(*) from public.away_online_times), 0, 'another tutor sees no online times'); -- Checks: T4 sees none.
reset role; -- Goes back to the all-powerful test user.
select tests.claims('00000000-0000-0000-0000-000000000003'); -- Signs in as Sam's parent.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.eq((select count(*) from public.away_online_times), 0, 'a family sees no tutor online times'); -- Checks: the family sees none.
reset role; -- Goes back to the all-powerful test user.
select tests.claims(null); -- Signs out.
set role anon; -- Acts as someone who is not signed in.
select tests.fails($$select * from public.away_online_times$$, 'signed-out visitors cannot read online times'); -- Checks this is refused for visitors.
reset role; -- Goes back to the all-powerful test user.

-- ---------------------------------------------------------------------------
-- Which sessions still fit
-- ---------------------------------------------------------------------------
insert into public.sessions (student_id, tutor_id, subject, level_kind, delivery, library_id, starts_at, ends_at) values -- Adds Sam's sessions with T3:
  (:'sam', :'t3', 'General Maths', 'school', 'online', null, -- week 1, online 4pm (inside the usual online times): stays,
   (:'d0'::date + time '16:00') at time zone 'Australia/Adelaide', (:'d0'::date + time '17:00') at time zone 'Australia/Adelaide'), -- its start and end.
  (:'sam', :'t3', 'General Maths', 'school', 'library', :'lib_a', -- week 1, at the library 5:30pm (in person): listed,
   (:'d0'::date + time '17:30') at time zone 'Australia/Adelaide', (:'d0'::date + time '18:30') at time zone 'Australia/Adelaide'), -- its start and end.
  (:'sam', :'t3', 'General Maths', 'school', 'online', null, -- week 1, online 8pm (outside the usual times): listed,
   (:'d0'::date + time '20:00') at time zone 'Australia/Adelaide', (:'d0'::date + time '21:00') at time zone 'Australia/Adelaide'), -- its start and end.
  (:'sam', :'t3', 'General Maths', 'school', 'online', null, -- week 2, online 9:30am (inside the different times): stays,
   (:'d0'::date + 7 + time '09:30') at time zone 'Australia/Adelaide', (:'d0'::date + 7 + time '10:30') at time zone 'Australia/Adelaide'), -- its start and end.
  (:'sam', :'t3', 'General Maths', 'school', 'online', null, -- week 2, online 4pm (usual, but not in the different times): listed,
   (:'d0'::date + 7 + time '16:00') at time zone 'Australia/Adelaide', (:'d0'::date + 7 + time '17:00') at time zone 'Australia/Adelaide'), -- its start and end.
  (:'sam', :'t3', 'General Maths', 'school', 'online', null, -- week 3, online 4pm (full time off): listed.
   (:'d0'::date + 14 + time '16:00') at time zone 'Australia/Adelaide', (:'d0'::date + 14 + time '17:00') at time zone 'Australia/Adelaide'); -- its start and end.
-- Keeps the week 2 4pm session's id as s_w2.
select id as s_w2 from public.sessions where tutor_id = :'t3' and starts_at = (:'d0'::date + 7 + time '16:00') at time zone 'Australia/Adelaide' \gset

-- The rule, checked directly (a made-up student id, so only the tutor's time off counts).
select tests.eq(private.away_blocks(:'t3', gen_random_uuid(), :'d0'::date, '16:00', 60, 'online')::int, 0, 'online in usual times during online time off is fine'); -- Checks: not blocked.
select tests.eq(private.away_blocks(:'t3', gen_random_uuid(), :'d0'::date, '16:00', 60, 'library')::int, 1, 'in person during online time off is blocked'); -- Checks: blocked.
select tests.eq(private.away_blocks(:'t3', gen_random_uuid(), :'d0'::date, '18:30', 60, 'online')::int, 1, 'online past the usual times is blocked'); -- Checks: 6:30pm to 7:30pm runs past 7pm.
select tests.eq(private.away_blocks(:'t3', gen_random_uuid(), :'d0'::date + 7, '09:30', 60, 'online')::int, 0, 'online in the different times is fine'); -- Checks: not blocked.
select tests.eq(private.away_blocks(:'t3', gen_random_uuid(), :'d0'::date + 7, '16:00', 60, 'online')::int, 1, 'usual times do not count when different times were chosen'); -- Checks: blocked.
select tests.eq(private.away_blocks(:'t3', gen_random_uuid(), :'d0'::date + 14, '16:00', 60, 'online')::int, 1, 'full time off blocks online too'); -- Checks: blocked.
select tests.eq(private.away_blocks(:'t3', gen_random_uuid(), :'d0'::date + 21, '16:00', 60, 'online')::int, 0, 'no time off, nothing blocked'); -- Checks: the week after is free.

-- The tutor's 2 hours are up: admins hear only about sessions that do not fit.
update public.away_dates set applies_at = now() - interval '1 minute' where tutor_id = :'t3' and applied_at is null; -- Makes the three entries due.
select tests.eq(private.apply_due_away_dates(), 0, 'nothing is cancelled'); -- Checks: nothing cancelled.
select tests.eq((select count(*) from public.sessions where tutor_id = :'t3' and starts_at >= :'d0'::date and status = 'scheduled'), 6, 'every session is still booked'); -- Checks: all six still booked.
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-0000000000a0' -- Checks the admin notice for week 1:
  and title like 'Tutor away%' and body like '%Still tutoring online in their usual online times%' and body like '%2 booked sessions fall on these dates and do not fit their online times%' -- (names the online offer and the 2 sessions that do not fit,
  and body like '%an online session in the tutor''s online times%' and body not like '%''t %'), 1, 'admins told about the 2 week 1 sessions that do not fit'); -- suggests online, and has no contractions)
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-0000000000a0' -- Checks the admin notice for week 2:
  and title like 'Tutor away%' and body like '%Still tutoring online: Mon 8:00am to 11:00am%' and body like '%1 booked session falls on these dates and does not fit%'), 1, 'admins told the different times and the 1 session'); -- (lists the different times)

select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- Signs in as the owner admin.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.eq((select count(*) from public.tutor_away_sessions() where starts_at >= :'d0'::date), 4, 'the admin list shows only the 4 that do not fit'); -- Checks: library, 8pm, week 2 4pm and week 3.
select tests.eq((select count(*) from public.tutor_away_sessions() where starts_at >= :'d0'::date and online_text like 'Still tutoring online%'), 3, 'the list says when the tutor still tutors online'); -- Checks: three rows carry the online offer.
select tests.eq((select count(*) from public.tutor_away_sessions() where starts_at >= :'d0'::date and online_text is null), 1, 'full time off has no online words'); -- Checks: week 3 has none.
select tests.eq((select count(*) from public.away_online_times), 1, 'admins see the different times'); -- Checks: admins see the time.
reset role; -- Goes back to the all-powerful test user.

-- Make-up free times: during the different online times the tutor counts as free.
select tests.eq(private.makeup_tutor_free((select x from public.sessions x where x.id = :'s_w2'), (:'d0'::date + 7 + time '09:00') at time zone 'Australia/Adelaide')::int, 1, 'free in the different online times'); -- Checks: 9am Monday week 2 is free (outside the usual Monday times).
select tests.eq(private.makeup_tutor_free((select x from public.sessions x where x.id = :'s_w2'), (:'d0'::date + 7 + time '12:00') at time zone 'Australia/Adelaide')::int, 0, 'not free outside them'); -- Checks: 12pm is not.
-- Moving a session: allowed into the online times, refused outside them.
select tests.eq((private.move_time_problem((select x from public.sessions x where x.id = :'s_w2'), (:'d0'::date + 7 + time '08:00') at time zone 'Australia/Adelaide', interval '0') is null)::int, 1, 'moving into the online times is allowed'); -- Checks: no problem at 8am (before the 9:30am session).
select tests.eq((private.move_time_problem((select x from public.sessions x where x.id = :'s_w2'), (:'d0'::date + 7 + time '17:30') at time zone 'Australia/Adelaide', interval '0') like 'Someone is marked as away%')::int, 1, 'moving outside them is refused'); -- Checks: 5:30pm is refused.

-- Removing the time off removes its online times too.
delete from public.away_dates where tutor_id = :'t3' and from_date = :'d0'::date + 7; -- Removes week 2's entry.
select tests.eq((select count(*) from public.away_online_times), 0, 'online times go with their time off'); -- Checks: none left.

-- Puts everything back as it was.
rollback; -- Undoes everything above.
