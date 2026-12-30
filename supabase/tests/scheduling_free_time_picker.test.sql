-- Summary: tests for the tutor's free times that families pick from (Carla,
-- 30 Dec 2026). Reuses scheduling.test.sql's people: tutor T3 (...13, Sam's
-- tutor), tutor T4 (...14), parents P3 (...03, Sam Three's parent) and P4
-- (...04, not Sam's parent). Checks: only free quarter-hour starts inside
-- the tutor's times, each marked online or in person; clashes, full time
-- off, public holidays and the weekly maximum remove times; during online
-- time off only online times show; only the family and CLG can ask; picked
-- times are checked and saved on the family's request. Everything is
-- rolled back.

begin; -- Starts a transaction so nothing here is kept.
-- Runs this database change again (checks it can run twice).
\ir ../migrations/20261230960100_family_free_time_picker.sql

select tests.claims(null); -- Signs out, so no one is signed in.
-- Keeps Sam's student id as sam.
select id as sam from public.students where full_name = 'Sam Three' \gset
-- Keeps a Monday about ten weeks ahead as d0 (clear of every earlier test's
-- sessions). The Monday and its Wednesday must not be real public holidays
-- in Sam's state (for example Easter Monday or Australia Day), so these
-- tests give the same result whatever day they run.
select m::date as d0 -- Keeps the chosen Monday as d0:
from generate_series(current_date + 70 + ((8 - extract(isodow from current_date)::int) % 7), -- (from the Monday about ten weeks ahead,
                     current_date + 140, interval '7 days') m -- checking one Monday a week for ten weeks)
where not exists ( -- where neither day is a real public holiday:
  select 1 from public.public_holidays h -- (looks at the loaded public holidays)
  join public.students s on s.state = h.state -- (in Sam's state)
  where s.full_name = 'Sam Three' and h.holiday_on in (m::date, m::date + 2)) -- (the Monday or the Wednesday)
order by m -- (the earliest Monday that fits)
limit 1 \gset
-- (keeps only that one Monday)
\set t3 '00000000-0000-0000-0000-000000000013'
-- (tutor T3's account id)

-- T3's times for this test: Mondays 3pm to 5pm in person only, Wednesdays 4pm to 6pm online only.
delete from public.tutor_availability where tutor_id = :'t3'; -- Clears T3's times.
insert into public.tutor_availability (tutor_id, weekday, starts_at, ends_at, online, in_person) values -- Adds:
  (:'t3', 1, '15:00', '17:00', false, true), -- Mondays, in person only,
  (:'t3', 3, '16:00', '18:00', true, false); -- Wednesdays, online only.
delete from public.away_dates where tutor_id = :'t3' or student_id = :'sam'; -- No away dates to start.
update public.tutor_work_settings set max_weekly_hours = null where tutor_id = :'t3'; -- No weekly maximum to start.
-- A booked session that week links T3 to Sam: Monday 4:30pm to 5:30pm.
insert into public.sessions (student_id, tutor_id, subject, level_kind, delivery, starts_at, ends_at) values -- Adds the session:
  (:'sam', :'t3', 'General Maths', 'school', 'online', (:'d0'::date + time '16:30') at time zone 'Australia/Adelaide', (:'d0'::date + time '17:30') at time zone 'Australia/Adelaide'); -- its start and end.

-- Who can ask.
select tests.claims('00000000-0000-0000-0000-000000000004'); -- Signs in as another parent, P4.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.fails_with(format($$select * from public.tutor_free_times(%L, %L, null, 60, %L::date, %L::date + 6)$$, :'sam', :'t3', :'d0', :'d0'), 'Student not found', 'another family cannot see the times'); -- Checks this is refused.
reset role; -- Goes back to the all-powerful test user.
select tests.claims(:'t3', 'aal2'); -- Signs in as tutor T3.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.fails_with(format($$select * from public.tutor_free_times(%L, %L, null, 60, %L::date, %L::date + 6)$$, :'sam', :'t3', :'d0', :'d0'), 'Student not found', 'tutors do not use this list'); -- Checks this is refused.
reset role; -- Goes back to the all-powerful test user.

-- Sam's parent asks.
select tests.claims('00000000-0000-0000-0000-000000000003'); -- Signs in as Sam's parent.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.eq((select count(*) from public.tutor_free_times(:'sam', :'t3', null, 60, :'d0'::date, :'d0'::date + 6) where in_person and not online), 3, 'Monday: 3pm, 3:15pm and 3:30pm, in person only (the 4:30pm session blocks the rest)'); -- Checks the Monday times.
select tests.eq((select count(*) from public.tutor_free_times(:'sam', :'t3', null, 60, :'d0'::date, :'d0'::date + 6) where online and not in_person), 5, 'Wednesday: 4pm to 5pm starts, online only'); -- Checks the Wednesday times.
select tests.eq((select count(*) from public.tutor_free_times(:'sam', :'t3', null, 60, :'d0'::date, :'d0'::date + 6) where extract(minute from starts_at at time zone 'Australia/Adelaide')::int % 15 <> 0), 0, 'every start is on a quarter hour'); -- Checks the 15-minute starts.
select tests.eq((select count(*) from public.tutor_free_times(:'sam', gen_random_uuid(), null, 60, :'d0'::date, :'d0'::date + 6)), 0, 'no times for a tutor who is not Sam''s'); -- Checks an unlinked tutor gives nothing.
reset role; -- Goes back to the all-powerful test user.

-- Full time off on Monday removes Monday.
insert into public.away_dates (tutor_id, from_date, to_date, applies_at, applied_at) values (:'t3', :'d0'::date, :'d0'::date, now(), now()); -- T3 is fully off on Monday.
-- A public holiday on Wednesday removes Wednesday.
insert into public.public_holidays (state, holiday_on, name) select s.state, :'d0'::date + 2, 'Test holiday' from public.students s where s.id = :'sam'; -- Wednesday is a holiday in Sam's state.
select tests.claims('00000000-0000-0000-0000-000000000003'); -- Signs in as Sam's parent.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.eq((select count(*) from public.tutor_free_times(:'sam', :'t3', null, 60, :'d0'::date, :'d0'::date + 6)), 0, 'full time off and a public holiday leave nothing'); -- Checks: no times.
reset role; -- Goes back to the all-powerful test user.
delete from public.public_holidays where name = 'Test holiday'; -- Removes the test holiday.

-- Online time off on Monday with different times (9am to 10am): only 9am, online only.
update public.away_dates set online_ok = true, online_hours = 'different' where tutor_id = :'t3' and from_date = :'d0'::date; -- Monday becomes online time off.
insert into public.away_online_times (away_id, weekday, starts_at, ends_at) select id, 1, '09:00', '10:00' from public.away_dates where tutor_id = :'t3' and from_date = :'d0'::date; -- with Monday 9am to 10am online.
select tests.claims('00000000-0000-0000-0000-000000000003'); -- Signs in as Sam's parent.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.eq((select count(*) from public.tutor_free_times(:'sam', :'t3', null, 60, :'d0'::date, :'d0'::date) where online and not in_person), 1, 'during online time off: 9am online only'); -- Checks: one online-only time.
select tests.eq((select count(*) from public.tutor_free_times(:'sam', :'t3', null, 60, :'d0'::date, :'d0'::date) where in_person), 0, 'no in-person times during time off'); -- Checks: none in person.
reset role; -- Goes back to the all-powerful test user.

-- The weekly maximum: 1 hr, and 1 hr is already booked that week, so nothing fits.
update public.tutor_work_settings set max_weekly_hours = 1 where tutor_id = :'t3'; -- Sets a 1 hr maximum (if T3 has settings).
insert into public.tutor_work_settings (tutor_id, max_weekly_hours) select :'t3', 1 where not exists (select 1 from public.tutor_work_settings where tutor_id = :'t3'); -- (or adds them)
select tests.claims('00000000-0000-0000-0000-000000000003'); -- Signs in as Sam's parent.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.eq((select count(*) from public.tutor_free_times(:'sam', :'t3', null, 60, :'d0'::date, :'d0'::date + 6)), 0, 'nothing past the tutor''s weekly maximum'); -- Checks: no times.
reset role; -- Goes back to the all-powerful test user.
update public.tutor_work_settings set max_weekly_hours = null where tutor_id = :'t3'; -- Removes the maximum again.

-- Free times for one of the family's sessions (the 1 hr Monday session): the next 4 weeks of T3's times, each marked with its one place.
select id as sess from public.sessions where student_id = :'sam' and tutor_id = :'t3' and starts_at = (:'d0'::date + time '16:30') at time zone 'Australia/Adelaide' \gset
select tests.claims('00000000-0000-0000-0000-000000000003'); -- Signs in as Sam's parent.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.eq((select (count(*) > 0)::int from public.session_free_times(:'sess', 'same_tutor') where online and not in_person and extract(isodow from starts_at at time zone 'Australia/Adelaide') = 3), 1, 'a session''s free times: Wednesdays, online only'); -- Checks the Wednesday times.
select tests.eq((select count(*) from public.session_free_times(:'sess', 'same_tutor') where (online and in_person) or starts_at > now() + interval '29 days'), 0, 'each time has its one place, within 4 weeks'); -- Checks the places and the range.
select tests.eq((select count(*) from public.session_free_times(:'sess', 'new_tutor')), 0, 'no new tutor: no times'); -- Checks: none without a change of tutor.
select tests.fails_with(format($$select * from public.session_free_times(%L, 'move')$$, :'sess'), 'Choose what the times are for', 'only the two kinds'); -- Checks an odd kind is refused.
reset role; -- Goes back to the all-powerful test user.
select tests.claims('00000000-0000-0000-0000-000000000004'); -- Signs in as another parent, P4.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.fails_with(format($$select * from public.session_free_times(%L, 'same_tutor')$$, :'sess'), 'Session not found', 'another family cannot see a session''s times'); -- Checks this is refused.
reset role; -- Goes back to the all-powerful test user.

-- Picking times on a request.
select tests.claims('00000000-0000-0000-0000-000000000003'); -- Signs in as Sam's parent.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select public.make_session_request(:'sam', 'extra', 'General Maths', :'d0'::date + 10, 'Test') as req \gset
reset role; -- Goes back to the all-powerful test user.
update public.session_requests set tutor_id = :'t3' where id = :'req'; -- Makes sure the request is with T3.
select ((:'d0'::date + 2 + time '16:00') at time zone 'Australia/Adelaide') as wed4 \gset
select tests.claims('00000000-0000-0000-0000-000000000003'); -- Signs in as Sam's parent.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.fails_with(format($$select public.add_request_wanted_times(%L, jsonb_build_array(jsonb_build_object('starts_at', %L::timestamptz, 'place', 'in_person')), 60)$$, :'req', :'wed4'), 'no longer free in person', 'an online-only time cannot be picked in person'); -- Checks this is refused.
select tests.eq(public.add_request_wanted_times(:'req', jsonb_build_array(jsonb_build_object('starts_at', :'wed4'::timestamptz, 'place', 'online')), 60), 1, 'an online time is saved'); -- Checks: saved.
select tests.fails_with(format($$select public.add_request_wanted_times(%L, jsonb_build_array(jsonb_build_object('starts_at', %L::timestamptz, 'place', 'online')), 60)$$, :'req', :'wed4'), 'can no longer be added', 'times are picked once'); -- Checks this is refused.
select tests.eq((select count(*) from public.list_session_requests() where id = :'req' and jsonb_array_length(wanted_times) = 1), 1, 'the family sees the picked time'); -- Checks: on the list.
reset role; -- Goes back to the all-powerful test user.
select tests.claims('00000000-0000-0000-0000-000000000004'); -- Signs in as another parent, P4.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.fails_with(format($$select public.add_request_wanted_times(%L, '[]', 60)$$, :'req'), 'Request not found', 'another family cannot add times'); -- Checks this is refused.
reset role; -- Goes back to the all-powerful test user.

rollback; -- Undoes everything above.
