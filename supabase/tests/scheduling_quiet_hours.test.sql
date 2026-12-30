-- Summary: checks quiet hours (Carla, 29 Dec 2026). Quiet hours are off for
-- everyone unless they turn them on; 10pm to 5am is suggested; each person
-- can pick their own times. Notices and requests are saved at their real
-- time (only pop-ups and emails wait). Covers CLG's default and who may
-- change it, each person's own choice and its rules, whose time zone is
-- used, the check itself, and the early-session reminder. Runs after
-- scheduling_notices.test.sql and reuses earlier people: owner admin
-- (...a0), tutor T2 (...12, works in Victoria), tutor T3 (...13, no work
-- state), parent P3 (...03) and Sam Three (lives in SA).

select tests.claims(null); -- acts as the database itself while setting up
-- Keeps Sam's student id as sam.
select id as sam from public.students where full_name = 'Sam Three' \gset
update public.tutor_work_settings set work_state = 'VIC' where tutor_id = '00000000-0000-0000-0000-000000000012'; -- makes sure tutor T2 works in Victoria
update public.notice_settings set quiet_on = null, quiet_starts = null, quiet_ends = null; -- makes sure nobody has their own quiet hours choice yet

-- 1. CLG's default: off, with 10pm to 5am suggested.
select tests.eq(((select on_by_default from public.quiet_hours_settings) = false)::int, 1, 'quiet hours are off by default'); -- checks the switch
select tests.eq(((select starts_at from public.quiet_hours_settings) = time '22:00')::int, 1, 'the suggested start is 10pm'); -- checks the start time
select tests.eq(((select ends_at from public.quiet_hours_settings) = time '05:00')::int, 1, 'the suggested end is 5am'); -- checks the end time

-- 2. Whose local time is used.
select tests.eq((private.account_timezone('00000000-0000-0000-0000-000000000003') = 'Australia/Adelaide')::int, 1, 'a parent uses their child''s state (SA)'); -- checks P3 (Sam is in SA)
select tests.eq((private.account_timezone('00000000-0000-0000-0000-000000000012') = 'Australia/Melbourne')::int, 1, 'a tutor uses their work state (VIC)'); -- checks T2
select tests.eq((private.account_timezone('00000000-0000-0000-0000-0000000000a0') = 'Australia/Adelaide')::int, 1, 'someone with no state uses Adelaide time'); -- checks the owner admin

-- 3. The check itself, in other time zones (suggested times).
select tests.eq((private.outside_quiet_hours(timestamptz '2026-11-03 22:30 Australia/Melbourne', 'Australia/Melbourne') -- 10:30pm in Melbourne
  = timestamptz '2026-11-04 05:00 Australia/Melbourne')::int, 1, 'Melbourne 10:30pm waits until 5am Melbourne time'); -- moves to 5am there
select tests.eq((private.outside_quiet_hours(timestamptz '2026-11-03 21:30 Australia/Perth', 'Australia/Perth') -- 9:30pm in Perth (midnight in Adelaide)
  = timestamptz '2026-11-03 21:30 Australia/Perth')::int, 1, 'Perth 9:30pm is not quiet, even though it is late in Adelaide'); -- left alone
select tests.eq((private.outside_quiet_window(timestamptz '2026-11-04 03:00 Australia/Adelaide', 'Australia/Adelaide', time '00:00', time '06:00') -- 3am, with quiet hours midnight to 6am
  = timestamptz '2026-11-04 06:00 Australia/Adelaide')::int, 1, 'quiet hours within one day (midnight to 6am) work too'); -- moves to 6am
select tests.eq((private.outside_quiet_hours(null, 'Australia/Adelaide') is null)::int, 1, 'no time stays no time'); -- a missing time is not invented

-- 4. Each person's own choice.
-- Keeps 10:45pm Melbourne time in 5 days as late.
select ((current_date + 5) + time '22:45') at time zone 'Australia/Melbourne' as late \gset
select tests.eq((private.outside_quiet_hours_for('00000000-0000-0000-0000-000000000012', :'late') = :'late'::timestamptz)::int, 1, 'with quiet hours off (the default), nothing waits'); -- T2 has not turned them on
select tests.claims('00000000-0000-0000-0000-000000000012'); -- signs in as tutor T2
set role authenticated; -- acts as a signed-in person, so access rules apply
insert into public.notice_settings (account_id, quiet_on) values ('00000000-0000-0000-0000-000000000012', true) -- T2 turns quiet hours on (suggested times)
  on conflict (account_id) do update set quiet_on = true; -- (or updates their row if they have one)
select tests.fails($q$update public.notice_settings set quiet_starts = '22:00', quiet_ends = '22:00'$q$, 'start and end cannot be the same'); -- refused: same time
select tests.fails($q$update public.notice_settings set quiet_starts = '22:15', quiet_ends = '05:00'$q$, 'own times only on the hour or half hour'); -- refused: 10:15pm
select tests.fails($q$update public.notice_settings set quiet_starts = '18:00', quiet_ends = '07:00'$q$, 'own quiet hours are 12 hours at most'); -- refused: 13 hours
select tests.fails($q$update public.notice_settings set quiet_starts = '22:00', quiet_ends = null$q$, 'both times are needed together'); -- refused: only one time
select tests.fails($q$insert into public.notice_settings (account_id, quiet_on) values ('00000000-0000-0000-0000-000000000013', true)$q$, 'nobody sets someone else''s quiet hours'); -- refused: T3's row
reset role; -- back to the database itself
select tests.claims(null); -- acts as the database itself
select tests.eq((private.outside_quiet_hours_for('00000000-0000-0000-0000-000000000012', :'late') -- with quiet hours on, 10:45pm Melbourne
  = ((current_date + 6) + time '05:00') at time zone 'Australia/Melbourne')::int, 1, 'with quiet hours on, a pop-up at 10:45pm waits until 5am in their own time zone'); -- held until 5am there
select tests.eq(private.in_quiet_hours('00000000-0000-0000-0000-000000000012', :'late')::int, 1, 'they are in quiet hours at 10:45pm'); -- in quiet hours
update public.notice_settings set quiet_starts = '23:00', quiet_ends = '07:00' where account_id = '00000000-0000-0000-0000-000000000012'; -- T2 picks 11pm to 7am
select tests.eq((private.outside_quiet_hours_for('00000000-0000-0000-0000-000000000012', :'late') = :'late'::timestamptz)::int, 1, 'their own times are used (10:45pm is not quiet for 11pm to 7am)'); -- not held
select tests.eq(private.in_quiet_hours('00000000-0000-0000-0000-0000000000a0', :'late')::int, 0, 'someone else still has quiet hours off'); -- the owner is unaffected

-- 5. Notices and requests are saved at their real time (nothing moved).
insert into public.session_notices (account_id, kind, title, body, deliver_at) values -- adds a test notice for T2 at 11:30pm Melbourne time in 5 days (in their quiet hours):
  ('00000000-0000-0000-0000-000000000012', 'booking_confirmed', 'Quiet test', 'Victoria', ((current_date + 5) + time '23:30') at time zone 'Australia/Melbourne'); -- (11:30pm)
select tests.eq((select count(*) from public.session_notices where title = 'Quiet test' -- that notice
  and deliver_at = ((current_date + 5) + time '23:30') at time zone 'Australia/Melbourne'), 1::bigint, 'a notice in someone''s quiet hours keeps its real time'); -- not moved
insert into public.progress_notices (account_id, student_id, kind, title, body, deliver_at) -- adds a test progress notice:
  values ('00000000-0000-0000-0000-000000000003', :'sam', 'session_update', 'Quiet test', 'Early', ((current_date + 5) + time '04:00') at time zone 'Australia/Adelaide'); -- at 4am in 5 days
select tests.eq((select count(*) from public.progress_notices where title = 'Quiet test' -- that notice
  and deliver_at = ((current_date + 5) + time '04:00') at time zone 'Australia/Adelaide'), 1::bigint, 'progress notices keep their real time too'); -- not moved
delete from public.session_notices where title = 'Quiet test'; -- tidies up the test session notice
delete from public.progress_notices where title = 'Quiet test'; -- tidies up the test progress notice

-- 6. Reminders: a 4:30am session's "1 hr before" reminder is at 3:30am. For
-- someone with quiet hours on, the pop-up would wait until 5am (after the
-- session starts), so their reminder comes at 9:30pm the evening before
-- (30 min before their quiet hours start). Quiet hours off: real time.
-- Keeps 4:30am Adelaide in 4 days' time as dawn.
select ((current_date + 4) + time '04:30') at time zone 'Australia/Adelaide' as dawn \gset
insert into public.notice_settings (account_id, quiet_on) values ('00000000-0000-0000-0000-000000000003', true) -- parent P3 turns quiet hours on
  on conflict (account_id) do update set quiet_on = true; -- (P3 already has a row from the earlier tests)
insert into public.sessions (student_id, tutor_id, subject, level_kind, delivery, starts_at, ends_at) -- adds a session for Sam with T3:
  values (:'sam', '00000000-0000-0000-0000-000000000013', 'General Maths', 'school', 'online', :'dawn', :'dawn'::timestamptz + interval '1 hour') -- at 4:30am, online
  returning id as s_dawn \gset
-- (keeps the new session's id as s_dawn)
select private.queue_reminders(); -- queues the reminders
select tests.eq((select count(*) from public.session_notices where session_id = :'s_dawn' and kind = 'reminder_final' -- P3's final reminder
  and account_id = '00000000-0000-0000-0000-000000000003' -- (quiet hours on)
  and deliver_at = ((current_date + 3) + time '21:30') at time zone 'Australia/Adelaide'), 1::bigint, '4:30am session: with quiet hours on, final reminder at 9:30pm the evening before'); -- moved earlier
select tests.eq((select count(*) from public.session_notices where session_id = :'s_dawn' and kind = 'reminder_final' -- T3's final reminder
  and account_id = '00000000-0000-0000-0000-000000000013' -- (quiet hours off)
  and deliver_at = :'dawn'::timestamptz - interval '1 hour'), 1::bigint, '4:30am session: with quiet hours off, final reminder at 3:30am'); -- its real time
select tests.eq((select count(*) from public.session_notices where session_id = :'s_dawn' and kind = 'reminder_first' -- P3's first reminder (24 hr before, 4:30am)
  and account_id = '00000000-0000-0000-0000-000000000003' -- (for P3)
  and deliver_at = :'dawn'::timestamptz - interval '24 hours'), 1::bigint, 'first reminder keeps its real time (only the pop-up waits)'); -- not moved
delete from public.sessions where id = :'s_dawn'; -- tidies up the test session (its reminders go with it)

-- 7. Who can change CLG's default.
select tests.claims('00000000-0000-0000-0000-000000000013', 'aal2'); -- signs in as tutor T3
set role authenticated; -- acts as a signed-in person, so access rules apply
select tests.eq((select count(*) from public.quiet_hours_settings), 1::bigint, 'signed-in people can read the default'); -- reading is fine
select tests.fails($q$select public.set_quiet_hours(true, '22:00', '06:00')$q$, 'tutors cannot change the default'); -- refused for a tutor
select tests.fails($q$update public.quiet_hours_settings set ends_at = '07:00'$q$, 'nobody edits the default directly'); -- only through the function
reset role; -- back to the database itself
select tests.claims(null); -- signs out
set role anon; -- acts as someone not signed in
select tests.fails($q$select * from public.quiet_hours_settings$q$, 'signed-out visitors cannot read the default'); -- refused for anon
reset role; -- back to the database itself

select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- signs in as the owner admin
set role authenticated; -- acts as a signed-in person
select tests.fails($q$select public.set_quiet_hours(true, '21:00', '21:00')$q$, 'start and end cannot be the same'); -- refused: same time
select tests.fails($q$select public.set_quiet_hours(true, '21:15', '05:00')$q$, 'only on the hour or half hour'); -- refused: 9:15pm
select tests.fails($q$select public.set_quiet_hours(true, '17:00', '06:00')$q$, 'the default is 12 hours at most'); -- refused: 13 hours
select public.set_quiet_hours(true, '22:00', '06:00'); -- the owner turns quiet hours on by default, 10pm to 6am
reset role; -- back to the database itself
select tests.claims(null); -- acts as the database itself
select tests.eq((private.outside_quiet_hours_for('00000000-0000-0000-0000-0000000000a0', timestamptz '2026-11-04 05:30 Australia/Adelaide') -- 5:30am Adelaide, for the owner (no own choice)
  = timestamptz '2026-11-04 06:00 Australia/Adelaide')::int, 1, 'with the default on, someone without their own choice follows it'); -- waits until 6am
select tests.eq((private.outside_quiet_hours_for('00000000-0000-0000-0000-000000000013', timestamptz '2026-11-04 05:30 Australia/Adelaide') -- the same for T3
  = timestamptz '2026-11-04 06:00 Australia/Adelaide')::int, 1, 'tutors without their own choice follow it too'); -- waits until 6am
update public.notice_settings set quiet_on = false where account_id = '00000000-0000-0000-0000-000000000003'; -- P3 turns quiet hours off
select tests.eq((private.outside_quiet_hours_for('00000000-0000-0000-0000-000000000003', timestamptz '2026-11-04 05:30 Australia/Adelaide') -- 5:30am for P3
  = timestamptz '2026-11-04 05:30 Australia/Adelaide')::int, 1, 'a person who turned quiet hours off is not held, even with the default on'); -- their choice wins
update public.quiet_hours_settings set on_by_default = false, starts_at = '22:00', ends_at = '05:00' where id; -- puts back the default (off, 10pm to 5am) for later tests
update public.notice_settings set quiet_on = null, quiet_starts = null, quiet_ends = null; -- clears everyone's own choice for later tests
\echo '  quiet hours: all checks passed'
