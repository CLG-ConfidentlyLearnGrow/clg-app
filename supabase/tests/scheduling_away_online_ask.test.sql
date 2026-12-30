-- Summary: tests for asking families to move in-person sessions online
-- during a tutor's time off (Carla, 30 Dec 2026). Runs after
-- scheduling_away_online.test.sql and reuses its people: owner admin
-- (...a0), tutors T3 (...13, free Mondays 3pm to 7pm, online and in person)
-- and T4 (...14), parents P3 (...03, Sam Three's parent) and P4 (...04, not
-- Sam's parent), and the Alpha Library. Checks: families are asked only
-- about in-person sessions whose time fits the online times; those sessions
-- stay off CLG's list while the family decides; only the family can answer;
-- "online" moves the session online; "cancel" cancels it with full credit
-- and can ask for another time; no answer by 24 hr before cancels it with
-- full credit; others cannot see the questions. Everything is rolled back.

begin; -- Starts a transaction so nothing here is kept.
-- Runs this database change again (checks it can run twice).
\ir ../migrations/20261230900100_away_online_ask_families.sql

select tests.claims(null); -- Signs out, so no one is signed in.
-- Keeps Sam's student id as sam.
select id as sam from public.students where full_name = 'Sam Three' \gset
-- Keeps Alpha Library's id as lib_a.
select id as lib_a from public.libraries where name = 'Alpha Library' \gset
-- Keeps a Monday about ten weeks ahead as d0 (clear of every earlier test's sessions).
select (current_date + 70 + ((8 - extract(isodow from current_date)::int) % 7)) as d0 \gset
\set t3 '00000000-0000-0000-0000-000000000013'
-- (tutor T3's account id)

-- Four in-person sessions for Sam with T3 at the library.
insert into public.sessions (student_id, tutor_id, subject, level_kind, delivery, library_id, starts_at, ends_at) values -- Adds the sessions:
  (:'sam', :'t3', 'General Maths', 'school', 'library', :'lib_a', -- A: week 1 at 4pm (fits the online times): asked, then moved online,
   (:'d0'::date + time '16:00') at time zone 'Australia/Adelaide', (:'d0'::date + time '17:00') at time zone 'Australia/Adelaide'), -- its start and end.
  (:'sam', :'t3', 'General Maths', 'school', 'library', :'lib_a', -- B: week 2 at 4pm (fits): asked, then cancelled with a different time asked for,
   (:'d0'::date + 7 + time '16:00') at time zone 'Australia/Adelaide', (:'d0'::date + 7 + time '17:00') at time zone 'Australia/Adelaide'), -- its start and end.
  (:'sam', :'t3', 'General Maths', 'school', 'library', :'lib_a', -- C: week 3 at 4pm (fits): asked, never answered,
   (:'d0'::date + 14 + time '16:00') at time zone 'Australia/Adelaide', (:'d0'::date + 14 + time '17:00') at time zone 'Australia/Adelaide'), -- its start and end.
  (:'sam', :'t3', 'General Maths', 'school', 'library', :'lib_a', -- D: week 1 at 8pm (outside the online times): straight to CLG's list.
   (:'d0'::date + time '20:00') at time zone 'Australia/Adelaide', (:'d0'::date + time '21:00') at time zone 'Australia/Adelaide'); -- its start and end.
-- Keeps each session's id.
select id as s_a from public.sessions where tutor_id = :'t3' and starts_at = (:'d0'::date + time '16:00') at time zone 'Australia/Adelaide' \gset
select id as s_b from public.sessions where tutor_id = :'t3' and starts_at = (:'d0'::date + 7 + time '16:00') at time zone 'Australia/Adelaide' \gset
select id as s_c from public.sessions where tutor_id = :'t3' and starts_at = (:'d0'::date + 14 + time '16:00') at time zone 'Australia/Adelaide' \gset
select id as s_d from public.sessions where tutor_id = :'t3' and starts_at = (:'d0'::date + time '20:00') at time zone 'Australia/Adelaide' \gset

-- T3 takes three weeks off but still tutors online in their usual times.
select tests.claims(:'t3', 'aal2'); -- Signs in as tutor T3 with two-step sign-in.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select public.add_away_dates(:'t3', null, :'d0'::date, :'d0'::date + 14, 'Holiday', null, true, 'usual'); -- Saves the time off.
reset role; -- Goes back to the all-powerful test user.
select tests.claims(null); -- Signs out.
update public.away_dates set applies_at = now() - interval '1 minute' where tutor_id = :'t3' and applied_at is null; -- Makes it due (the 2 hours are up).
select tests.eq(private.apply_due_away_dates(), 0, 'nothing is cancelled when the time off starts'); -- Checks: nothing cancelled.
select tests.eq((select count(*) from public.away_online_offers where status = 'open'), 3, 'three in-person sessions that fit are asked about'); -- Checks: A, B and C.
select tests.eq((select count(*) from public.away_online_offers where session_id = :'s_d'), 0, 'the 8pm session is not asked about'); -- Checks: D is not.
select tests.eq((select count(*) from public.away_online_offers o join public.sessions x on x.id = o.session_id where o.answer_by = x.starts_at - interval '24 hours'), 3, 'the answer-by time is 24 hr before each session'); -- Checks: the deadline.
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-000000000003' and kind = 'tutor_away' -- Checks the family is asked, with the deadline,
  and title = 'Your tutor is away: online instead?' and body like '%Please answer by%' and body not like '%''t %'), 3, 'the family is asked about each one'); -- (three notices, with no contractions)
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-0000000000a0' and title like 'Tutor away%' -- Checks admins are told about both groups:
  and body like '%3 families have been asked to move an in-person session online%' and body like '%1 booked session falls on these dates%'), 1, 'admins told who was asked and what needs them'); -- (one notice)

-- CLG's list shows only the session that was not asked about.
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- Signs in as the owner admin.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.eq((select count(*) from public.tutor_away_sessions() where starts_at >= :'d0'::date), 1, 'only the 8pm session is on the admin list'); -- Checks: only D.
reset role; -- Goes back to the all-powerful test user.

-- Who can see and answer.
select tests.claims('00000000-0000-0000-0000-000000000004'); -- Signs in as another parent, P4.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.eq((select count(*) from public.my_away_online_offers()), 0, 'another family has no questions'); -- Checks: none.
select tests.eq((select count(*) from public.away_online_offers), 0, 'another family sees no offers'); -- Checks: none in the table.
select tests.fails_with(format($$select public.answer_away_online_offer(%L, 'online')$$, :'s_a'), 'Session not found', 'another family cannot answer'); -- Checks this is refused.
reset role; -- Goes back to the all-powerful test user.
select tests.claims(:'t3', 'aal2'); -- Signs in as tutor T3.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.fails_with(format($$select public.answer_away_online_offer(%L, 'online')$$, :'s_a'), 'Session not found', 'the tutor cannot answer for the family'); -- Checks this is refused.
select tests.eq((select count(*) from public.away_online_offers), 3, 'the tutor sees the questions about their sessions'); -- Checks: T3 sees three.
select tests.fails($$insert into public.away_online_offers (session_id, away_id, student_id, tutor_id, answer_by) select session_id, away_id, student_id, tutor_id, now() from public.away_online_offers$$, 'nobody writes the table directly'); -- Checks this is refused.
reset role; -- Goes back to the all-powerful test user.

-- The family answers.
select tests.claims('00000000-0000-0000-0000-000000000003'); -- Signs in as Sam's parent.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.eq((select count(*) from public.my_away_online_offers()), 3, 'the family has three questions'); -- Checks: A, B and C.
select tests.fails_with(format($$select public.answer_away_online_offer(%L, 'maybe')$$, :'s_a'), 'Please choose online', 'a choice is needed'); -- Checks this is refused.
select public.answer_away_online_offer(:'s_a', 'online'); -- A: yes, online with the same tutor.
select public.answer_away_online_offer(:'s_b', 'cancel', 'Tuesday after 4pm that week'); -- B: no, cancel and ask for Tuesday.
select tests.fails_with(format($$select public.answer_away_online_offer(%L, 'cancel')$$, :'s_a'), 'already been answered', 'cannot answer twice'); -- Checks this is refused.
select tests.eq((select count(*) from public.my_away_online_offers()), 1, 'one question left'); -- Checks: only C.
reset role; -- Goes back to the all-powerful test user.
select tests.claims(null); -- Signs out.
select tests.eq((select count(*) from public.sessions where id = :'s_a' and status = 'scheduled' and delivery = 'online' and library_id is null), 1, 'A is now online, still booked'); -- Checks: A moved online.
select tests.eq((select count(*) from public.session_notices where account_id = :'t3' and session_id = :'s_a' and title = 'Session moved online'), 1, 'the tutor is told A is online'); -- Checks: tutor told.
select tests.eq((select count(*) from public.sessions x join public.away_dates a on a.tutor_id = x.tutor_id and a.from_date = :'d0'::date -- Checks B is cancelled for the tutor's time off,
  where x.id = :'s_b' and x.status = 'cancelled' and x.cancelled_by_role = 'tutor' and x.cancel_reason_kind = 'away' and x.cancelled_at = a.created_at), 1, 'B cancelled with full credit'); -- (counted from when the time off was entered)
select tests.eq((select count(*) from public.session_requests where student_id = :'sam' and kind = 'away_cover' and note = 'Tuesday after 4pm that week'), 1, 'the different time goes to CLG''s Requests'); -- Checks: the request.

-- C is never answered: 24 hr before, it is cancelled with full credit.
update public.away_online_offers set answer_by = now() - interval '1 minute' where session_id = :'s_c'; -- Makes the answer-by time pass.
select tests.eq(private.apply_due_away_dates(), 1, 'the unanswered session is cancelled'); -- Checks: one cancelled.
select tests.eq((select count(*) from public.sessions where id = :'s_c' and status = 'cancelled' and cancelled_by_role = 'tutor' and cancel_reason_kind = 'away'), 1, 'C cancelled for the tutor''s time off'); -- Checks: C cancelled.
select tests.eq((select count(*) from public.away_online_offers where session_id = :'s_c' and status = 'expired'), 1, 'C marked not answered'); -- Checks: expired.
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-000000000003' and session_id = :'s_c' -- Checks the family is told, with how to ask for another time,
  and title = 'Session cancelled: your tutor is away' and body like '%no charge%' and body like '%Requests%'), 1, 'the family is told C is cancelled'); -- (one notice)
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-0000000000a0' and title = 'Session cancelled: no answer about online'), 1, 'admins told about C'); -- Checks: admins told.
select tests.eq(private.apply_due_away_dates(), 0, 'cancelled only once'); -- Checks: nothing more to do.

-- CLG's list still shows only the 8pm session.
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- Signs in as the owner admin.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.eq((select count(*) from public.tutor_away_sessions() where starts_at >= :'d0'::date), 1, 'the admin list still shows only the 8pm session'); -- Checks: only D.
reset role; -- Goes back to the all-powerful test user.

rollback; -- Undoes everything above.
