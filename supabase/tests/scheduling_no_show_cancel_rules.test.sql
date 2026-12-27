-- Summary: tests the cancellation, make-up and no-show rules (Carla, 27 Dec 2026).
-- Runs after scheduling.test.sql and the make-up tests, and reuses their
-- people: tutor T3 (...13, Sam's tutor), parents P3 (...03, Sam Three's
-- parent) and P4 (...04, not Sam's parent), and the owner admin (...a0).
-- Everything runs inside one transaction that is rolled back at the end, so
-- nothing here is kept (the older billing files run again below).
-- Checks:
--   * tutor pay: no-show and under 2 hours' notice paid in full; 24 to 2
--     hours paid 50% only once it can no longer be moved; never if moved;
--     more than 24 hours not paid; system cancels keep the old rule;
--   * family credit waits while the tutor may still offer times;
--   * under 2 hours' notice, or a session already moved, cannot be moved;
--   * times must be within 7 days after, and inside the tutor's availability;
--   * up to 3 times, the deadline 2 hours before, and late cancels when it passes;
--   * the tutor can offer extra times when the family found none;
--   * the family cannot offer a move, and a make-up cannot be moved again.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- Puts back today's version of the pay rules (billing_pay.test.sql put back older ones), then this change.
\ir ../migrations/20261118100300_makeup_cancel_pay_rules.sql
\ir ../migrations/20261121700200_award_penalty_rates.sql
\ir ../migrations/20261124711000_quiet_hours_count_from_5am.sql
\ir ../migrations/20261124711100_pending_change_no_no_show.sql
\ir ../migrations/20261125400100_change_waiting_cancels_session.sql
\ir ../migrations/20261227300100_cancel_move_no_show_rules.sql
-- Runs this change a second time, to check it is safe to run more than once.
\ir ../migrations/20261227300100_cancel_move_no_show_rules.sql
-- Then the later sign-on rules (a late cancel is paid in full only when the tutor signs on, Carla 27 Dec 2026).
\ir ../migrations/20261227300500_no_show_needs_sign_on.sql

select tests.claims(null); -- Signs out, so no one is signed in.
-- Keeps Sam's student id as sam.
select id as sam from public.students where full_name = 'Sam Three' \gset

-- ===========================================================================
-- Tutor pay and family credit (sessions written straight in, in September 2026)
-- ===========================================================================
-- A cancelled (or no-show) session for these tests, with how much notice was given and who cancelled.
create function tests.past_session( -- A test helper that adds a session and gives back its id. It takes:
  p_day date, p_status text, p_notice interval, p_role text, p_person boolean -- the day, its status, notice given, who cancelled, and whether a person did (not the system).
) returns uuid language sql as $$ -- (gives back the new session's id)
  insert into public.sessions (student_id, tutor_id, family_id, subject, level_kind, delivery, starts_at, ends_at, -- Adds the session:
                               status, cancelled_at, cancelled_by, cancelled_by_role) -- (with how it ended)
  select s.id, '00000000-0000-0000-0000-000000000013', s.family_id, 'General Maths', 'school', 'online', -- for Sam with tutor T3, online,
         (p_day + time '16:00') at time zone 'Australia/Adelaide', (p_day + time '17:00') at time zone 'Australia/Adelaide', -- for 1 hr at 4pm,
         p_status::public.session_status, -- cancelled or no-show,
         case when p_notice is null then null else ((p_day + time '16:00') at time zone 'Australia/Adelaide') - p_notice end, -- cancelled with that much notice,
         case when p_person then '00000000-0000-0000-0000-0000000000a0'::uuid end, p_role -- by a person (or the system), on that side
  from public.students s where s.full_name = 'Sam Three' -- (Sam's family)
  returning id -- and hands back its id.
$$; -- (end of the helper)
-- A make-up offer for a past session, in the given stage, with a deadline.
create function tests.past_offer(p_session uuid, p_status text, p_deadline timestamptz) returns void language sql as $$ -- A test helper that adds an offer.
  insert into public.session_makeup_offers (session_id, student_id, tutor_id, offered_by_role, answer_by, option_1, status, picked_at, answer_deadline) -- Adds the offer:
  select x.id, x.student_id, x.tutor_id, 'family', 'tutor', -- offered by the family, the tutor picks,
         case when p_status <> 'none_offered' then x.starts_at + interval '1 day' end, p_status, -- one time (none when none were offered), in that stage,
         case when p_status in ('picked', 'confirming') then x.starts_at + interval '1 day' end, p_deadline -- picked where it has been, and the deadline
  from public.sessions x where x.id = p_session -- (for that session)
$$; -- (end of the helper)

-- A no-show (tutor did not sign on).
select tests.past_session('2026-09-21', 'no_show', null, null, false) as p_noshow \gset
-- Under 2 hr notice (moved to 6pm on the next line).
select tests.past_session('2026-09-21', 'cancelled', interval '1 hour', 'family', true) as p_late \gset
update public.sessions set starts_at = starts_at + interval '2 hours', ends_at = ends_at + interval '2 hours', cancelled_at = cancelled_at + interval '2 hours' where id = :'p_late'; -- (moves it to 6pm so the two do not overlap)
-- 10 hr notice, no make-up offer.
select tests.past_session('2026-09-22', 'cancelled', interval '10 hours', 'family', true) as p_mid_none \gset
-- 10 hr notice, moved.
select tests.past_session('2026-09-23', 'cancelled', interval '10 hours', 'family', true) as p_mid_moved \gset
-- 10 hr notice, times still waiting.
select tests.past_session('2026-09-24', 'cancelled', interval '10 hours', 'family', true) as p_mid_waiting \gset
-- 10 hr notice, the tutor may still offer times.
select tests.past_session('2026-09-25', 'cancelled', interval '10 hours', 'family', true) as p_mid_open \gset
-- 10 hr notice, no times and the deadline passed.
select tests.past_session('2026-09-26', 'cancelled', interval '10 hours', 'family', true) as p_mid_gone \gset
-- 30 hr notice.
select tests.past_session('2026-09-27', 'cancelled', interval '30 hours', 'family', true) as p_early \gset
-- A system cancel (overdue payment) with 1 hr notice.
select tests.past_session('2026-09-28', 'cancelled', interval '1 hour', 'admin', false) as p_sys_late \gset
-- A system cancel with 10 hr notice.
select tests.past_session('2026-09-29', 'cancelled', interval '10 hours', 'admin', false) as p_sys_mid \gset
select tests.past_offer(:'p_mid_moved', 'picked', now() - interval '1 day'); -- A make-up was booked.
select tests.past_offer(:'p_mid_waiting', 'waiting', now() + interval '1 day'); -- Times are still waiting for the tutor.
select tests.past_offer(:'p_mid_open', 'none_offered', now() + interval '1 day'); -- No times yet, and the tutor can still offer some.
select tests.past_offer(:'p_mid_gone', 'none_offered', now() - interval '1 day'); -- No times, and the deadline passed.

insert into public.billing_staff_pay (account_id, employment, school_rate_cents) values ('00000000-0000-0000-0000-000000000013', 'casual', 3400) -- Gives tutor T3 a casual school rate,
  on conflict (account_id) do update set school_rate_cents = 3400; -- (or updates the one there).
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- Signs in as the owner admin with two-step sign-in.
set local role authenticated; -- Acts as a signed-in user, so the access rules apply.
select public.billing_build_pay('2026-09-21', '2026-09-29'); -- Works out pay for those days.
reset role; -- Goes back to the all-powerful test user (access rules off).
-- A shortcut: the minutes of one kind of pay for one session.
create function tests.paid(p_session uuid, p_kind text) returns bigint language sql as $$ -- (takes the session and kind)
  select coalesce(sum(minutes), 0)::bigint from public.billing_pay_lines where session_id = p_session and kind = p_kind -- adds up its minutes
$$; -- (end of the helper)
select tests.eq(tests.paid(:'p_noshow', 'session'), 60, 'no-show: full session pay'); -- Checks: a no-show is paid in full, as session pay.
select tests.eq(tests.paid(:'p_noshow', 'late_cancel'), 0, 'no-show: not late-cancel pay'); -- Checks: and not as a late cancel.
select tests.eq(tests.paid(:'p_late', 'late_cancel'), 30, 'under 2 hr, not signed on: 50%'); -- Checks: under 2 hr notice without sign-on pays 50% (Carla, 27 Dec 2026; full pay needs sign-on, tested in scheduling_no_show_needs_sign_on.test.sql).
select tests.eq(tests.paid(:'p_mid_none', 'late_cancel'), 30, '24 to 2 hr, no make-up: 50%'); -- Checks: 24 to 2 hr with no make-up pays half.
select tests.eq(tests.paid(:'p_mid_moved', 'late_cancel') + tests.paid(:'p_mid_moved', 'session'), 0, '24 to 2 hr, moved: no pay for the old session'); -- Checks: paid once (the make-up pays).
select tests.eq(tests.paid(:'p_mid_waiting', 'late_cancel'), 0, '24 to 2 hr, times waiting: pay waits'); -- Checks: nothing while a time may still be accepted.
select tests.eq(tests.paid(:'p_mid_open', 'late_cancel'), 0, '24 to 2 hr, tutor may offer times: pay waits'); -- Checks: nothing while the tutor may offer times.
select tests.eq(tests.paid(:'p_mid_gone', 'late_cancel'), 30, '24 to 2 hr, deadline passed: 50%'); -- Checks: half once nothing can be moved.
select tests.eq(tests.paid(:'p_early', 'late_cancel') + tests.paid(:'p_early', 'session'), 0, 'more than 24 hr: no pay'); -- Checks: more than 24 hr is not paid.
select tests.eq(tests.paid(:'p_sys_late', 'late_cancel'), 30, 'system cancel under 2 hr: 50% as before'); -- Checks: a system cancel keeps the old rule.
select tests.eq(tests.paid(:'p_sys_mid', 'late_cancel'), 0, 'system cancel 10 hr: no pay as before'); -- Checks: a system cancel at 10 hr is not paid, as before.
select tests.eq((select count(*) from public.billing_pay_lines where session_id = :'p_noshow' and note like '%set work%'), 1, 'marked as set work'); -- Checks: the pay line says it is set work.

-- Family credit.
select tests.eq((private.billing_session_credit_percent(:'p_mid_open') is null)::int, 1, 'credit waits while the tutor may offer times'); -- Checks: no credit yet.
select tests.eq(private.billing_session_credit_percent(:'p_mid_gone'), 50, 'deadline passed: 50% credit'); -- Checks: 50% once it can no longer be moved.
select tests.eq(private.billing_session_credit_percent(:'p_mid_moved'), 100, 'moved: nothing more to pay'); -- Checks: moved means full credit for the old session.
select tests.eq(private.billing_session_credit_percent(:'p_late'), 0, 'under 2 hr: no credit'); -- Checks: under 2 hr the family pays in full.

-- ===========================================================================
-- Cancelling with make-up times (live sessions, three weeks from now)
-- ===========================================================================
-- Keeps the Monday three weeks from now as mon (a quiet week, away from the other tests).
select (date_trunc('week', (now() at time zone 'Australia/Adelaide'))::date + 21) as mon \gset
-- Tutor T3 is available Monday to Friday, 3pm to 7pm (online and in person).
insert into public.tutor_availability (tutor_id, weekday, starts_at, ends_at) -- Adds available times:
select '00000000-0000-0000-0000-000000000013', d, '15:00', '19:00' from generate_series(1, 5) d; -- for tutor T3, Monday to Friday, 3pm to 7pm.
-- A live session for Sam with T3, online, 1 hr, on a given day and time; gives back its id.
create function tests.live_session(p_at timestamptz) returns uuid language sql as $$ -- (takes the start time)
  insert into public.sessions (student_id, tutor_id, family_id, subject, level_kind, delivery, starts_at, ends_at) -- Adds the session:
  select s.id, '00000000-0000-0000-0000-000000000013', s.family_id, 'General Maths', 'school', 'online', p_at, p_at + interval '1 hour' -- Sam with T3, online, 1 hr,
  from public.students s where s.full_name = 'Sam Three' -- (Sam's family)
  returning id -- and hands back its id.
$$; -- (end of the helper)
-- Monday 3pm.
select tests.live_session(((:'mon'::date) + time '15:00') at time zone 'Australia/Adelaide') as s_a \gset
-- Tuesday 3pm.
select tests.live_session(((:'mon'::date + 1) + time '15:00') at time zone 'Australia/Adelaide') as s_b \gset
-- About an hour from now.
select tests.live_session(date_trunc('hour', now()) + interval '1 hour 15 minutes') as s_soon \gset

-- The tutor's free times, for the family's form.
select tests.claims('00000000-0000-0000-0000-000000000004'); -- Signs in as parent P4 (not Sam's parent).
set local role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.fails(format($$select public.makeup_free_times(%L)$$, :'s_a'), 'another parent cannot see the tutor''s free times'); -- Checks: refused.
reset role; -- Goes back to the all-powerful test user (access rules off).
select tests.claims('00000000-0000-0000-0000-000000000003'); -- Signs in as parent P3.
set local role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.eq((select count(*) from public.makeup_free_times(:'s_a') t -- Checks every free time is inside the tutor's availability:
  where extract(isodow from t at time zone 'Australia/Adelaide') > 5 -- (no weekend)
     or (t at time zone 'Australia/Adelaide')::time < '15:00' or (t at time zone 'Australia/Adelaide')::time > '18:00'), 0, 'free times are inside availability'); -- (3pm to 6pm starts for a 1 hr session).
select tests.eq((select count(*) from public.makeup_free_times(:'s_a') t where t = ((:'mon'::date + 1) + time '15:00') at time zone 'Australia/Adelaide'), 0, 'a time with a session is not free'); -- Checks: Tuesday 3pm (Sam's session) is left out.
select tests.eq((select (count(*) > 0)::int from public.makeup_free_times(:'s_a') t where t = ((:'mon'::date + 2) + time '16:00') at time zone 'Australia/Adelaide'), 1, 'a free time is listed'); -- Checks: Wednesday 4pm is listed.

-- Refused: under 2 hours with times, outside availability, and more than 7 days after.
select tests.fails_with(format($$select public.cancel_session_with_times(%L, 'sick', null, %L, '16:00')$$, :'s_soon', :'mon'::date + 2), 'less than 2 hours', 'under 2 hr cannot be moved'); -- Checks: under 2 hr cannot be moved.
select tests.fails_with(format($$select public.cancel_session_with_times(%L, 'sick', null, %L, '10:00')$$, :'s_a', :'mon'::date + 2), 'not available', 'a time outside the tutor''s availability'); -- Checks: the tutor must be available.
select tests.fails_with(format($$select public.cancel_session_with_times(%L, 'sick', null, %L, '16:00')$$, :'s_a', :'mon'::date + 8), 'within 7 days', 'more than 7 days after'); -- Checks: within 7 days after the session.
select tests.fails_with(format($$select public.offer_session_move(%L, %L, '16:00')$$, :'s_a', :'mon'::date + 2), 'cancel the session', 'the family cannot offer a move'); -- Checks: the family cancels instead of moving.

-- Under 2 hours: cancelled with no offer, the tutor is told about full pay and set work.
select (public.cancel_session_with_times(:'s_soon', 'sick', null, p_no_times => true) is null)::int as no_offer \gset
select tests.eq(:'no_offer', 1, 'under 2 hr: no make-up offer'); -- Checks: nothing to pick.
-- Three times, accepted by the deadline.
select public.cancel_session_with_times(:'s_a', 'sick', null, :'mon'::date + 2, '16:00', :'mon'::date + 3, '15:30', p_date_3 => :'mon'::date + 4, p_time_3 => '17:00') as offer_a \gset
reset role; -- Goes back to the all-powerful test user (access rules off).
select tests.eq((select count(*) from public.sessions where id = :'s_soon' and status = 'cancelled'), 1, 'under 2 hr: cancelled'); -- Checks: it is cancelled.
select tests.eq((select count(*) from public.session_makeup_offers where session_id = :'s_soon'), 0, 'under 2 hr: no offer saved'); -- Checks: no offer.
select tests.eq((select count(*) from public.session_notices where session_id = :'s_soon' and account_id = '00000000-0000-0000-0000-000000000013' -- Checks the tutor is told:
  and body like '%paid for the full session%set training%'), 1, 'tutor told full pay and set work'); -- (full pay, set work).
select tests.eq((select count(*) from public.session_makeup_offers where id = :'offer_a' and option_3 is not null -- Checks the offer has three times
  and answer_deadline = (select starts_at - interval '2 hours' from public.sessions where id = :'s_a')), 1, 'three times and a deadline 2 hr before'); -- and the deadline.

select tests.claims('00000000-0000-0000-0000-000000000013', 'aal2'); -- Signs in as tutor T3 with two-step sign-in.
set local role authenticated; -- Acts as a signed-in user, so the access rules apply.
-- The tutor picks the third time.
select public.answer_makeup_times(:'offer_a', 3) as makeup_a \gset
reset role; -- Goes back to the all-powerful test user (access rules off).
select tests.eq((select count(*) from public.sessions where id = :'makeup_a' and makeup_for = :'s_a' -- Checks the make-up is booked
  and starts_at = ((:'mon'::date + 4) + time '17:00') at time zone 'Australia/Adelaide'), 1, 'third time booked'); -- at the third time.

-- Moved only once: the make-up cannot be made up or moved again by the family; the tutor cannot move it either.
select tests.claims('00000000-0000-0000-0000-000000000003'); -- Signs in as parent P3.
set local role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.fails_with(format($$select public.cancel_session_with_times(%L, 'sick', null, %L, '16:00')$$, :'makeup_a', :'mon'::date + 7), 'moved once', 'a make-up cannot be moved again'); -- Checks: refused.
reset role; -- Goes back to the all-powerful test user (access rules off).
select tests.claims('00000000-0000-0000-0000-000000000013', 'aal2'); -- Signs in as tutor T3.
set local role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.fails_with(format($$select public.offer_session_move(%L, %L, '16:00')$$, :'makeup_a', :'mon'::date + 7), 'make-up session', 'the tutor cannot move a make-up'); -- Checks: refused.
reset role; -- Goes back to the all-powerful test user (access rules off).

-- No free time: the tutor is asked, offers extra times, and the family picks one.
select tests.claims('00000000-0000-0000-0000-000000000003'); -- Signs in as parent P3.
set local role authenticated; -- Acts as a signed-in user, so the access rules apply.
-- The parent finds no free time.
select public.cancel_session_with_times(:'s_b', 'away', null, p_no_times => true) as offer_b \gset
reset role; -- Goes back to the all-powerful test user (access rules off).
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-000000000013' -- Checks the tutor is asked:
  and title = 'Can you offer a make-up time?' and body like '%not required%'), 1, 'tutor asked for extra times'); -- (not required).
select tests.claims('00000000-0000-0000-0000-000000000013', 'aal2'); -- Signs in as tutor T3.
set local role authenticated; -- Acts as a signed-in user, so the access rules apply.
select public.offer_makeup_times_instead(:'offer_b', :'mon'::date + 5, '10:00'); -- The tutor offers an extra Saturday 10am (outside their usual times).
select tests.fails_with(format($$select public.offer_makeup_times_instead(%L, %L, '11:00')$$, :'offer_b', :'mon'::date + 5), 'already been offered', 'only once'); -- Checks: only once.
reset role; -- Goes back to the all-powerful test user (access rules off).
select tests.claims('00000000-0000-0000-0000-000000000003'); -- Signs in as parent P3.
set local role authenticated; -- Acts as a signed-in user, so the access rules apply.
-- The parent picks it.
select public.answer_makeup_times(:'offer_b', 1) as makeup_b \gset
reset role; -- Goes back to the all-powerful test user (access rules off).
select tests.eq((select count(*) from public.sessions where id = :'makeup_b' and makeup_for = :'s_b'), 1, 'extra time booked'); -- Checks: the make-up is booked straight away.

-- The deadline passes: a late cancellation, and everyone is told.
-- Wednesday 3pm.
select tests.live_session(((:'mon'::date + 2) + time '15:00') at time zone 'Australia/Adelaide') as s_c \gset
select tests.claims('00000000-0000-0000-0000-000000000003'); -- Signs in as parent P3.
set local role authenticated; -- Acts as a signed-in user, so the access rules apply.
-- The parent offers Thursday 4pm.
select public.cancel_session_with_times(:'s_c', 'sick', null, :'mon'::date + 3, '16:00') as offer_c \gset
reset role; -- Goes back to the all-powerful test user (access rules off).
update public.session_makeup_offers set answer_deadline = now() - interval '1 minute' where id = :'offer_c'; -- (test only) as if the deadline has passed
select tests.claims('00000000-0000-0000-0000-000000000013', 'aal2'); -- Signs in as tutor T3.
set local role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.fails_with(format($$select public.answer_makeup_times(%L, 1)$$, :'offer_c'), 'late cancellation', 'too late to accept'); -- Checks: refused after the deadline.
reset role; -- Goes back to the all-powerful test user (access rules off).
select private.expire_makeup_offers(); -- Runs the job.
select tests.eq((select count(*) from public.session_makeup_offers where id = :'offer_c' and status = 'expired'), 1, 'marked as run out'); -- Checks: it ran out.
select tests.eq((select count(distinct account_id) from public.session_notices where session_id = :'s_c' and title = 'No make-up time agreed'), 2, 'tutor and parent told'); -- Checks: both are told it is a late cancellation.

-- Throws everything away.
rollback;

-- Prints that every check in this file passed.
\echo '  cancellation, make-up and no-show rules (27 Dec 2026): all checks passed'
