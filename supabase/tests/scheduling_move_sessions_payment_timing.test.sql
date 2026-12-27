-- Summary: checks the December changes from Carla's notes (3 Dec 2026):
--   1. Move this session: only the tutor or the family can offer new times
--      (never CLG staff or another parent); more than 24 hours' notice is
--      needed; a session can be moved once; the other side picks a time
--      (moving the same session) or says neither works (with a reason);
--      the side that offered can take it back; reminders every 6 hours, a
--      final reminder in the last hour, and closing with both sides told;
--      only the people involved can read an offer.
--   2. Unpaid sessions: cancelled 24 hours before (not 2 hours), and only
--      after the family was warned.
--   3. Per term invoices: due the Wednesday before the first session, the
--      family goes on hold only once term starts, and Monday, Wednesday and
--      Friday follow-ups go once each.
--   4. 30 minutes paid preparation for a tutor's first session with a
--      student and the first session each year, only from the start date.
--   5. The end-of-session prompt goes to the tutor once.
-- Reuses the earlier tests' people: tutor T3 (...13, Sam Three's tutor),
-- parent P3 (...03, Sam's parent), parent P4 (...04, not Sam's parent),
-- parent P1 (...01, Cal Two's parent), tutor T1 (...11) and the owner
-- admin (...a0). Everything is rolled back.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- Runs the change again (and twice), to check it is safe to run more than once.
\ir ../migrations/20261203500100_move_sessions_payment_timing.sql
\ir ../migrations/20261203500100_move_sessions_payment_timing.sql
-- Runs the 27 Dec 2026 rules again on top (a make-up is moved only once; families cancel instead of moving).
\ir ../migrations/20261227300100_cancel_move_no_show_rules.sql

-- A test helper: checks a statement is refused with a message holding certain words.
create or replace function tests.refused_with(p_sql text, p_words text, p_label text) returns void -- takes the statement, the words and a label
language plpgsql as $f$ -- (a few steps)
begin -- start
  execute p_sql; -- runs the statement
  raise exception 'FAILED: % (it was allowed)', p_label; -- it should have been refused
exception when others then -- it was refused (or the line above raised):
  if sqlerrm like 'FAILED:%' or strpos(sqlerrm, p_words) = 0 then -- not refused, or refused for another reason:
    raise exception 'FAILED: % (message: %)', p_label, sqlerrm; -- says what happened
  end if; -- end of the check
end; -- finish
$f$; -- end of the helper

-- ===========================================================================
-- 1. Move this session
-- ===========================================================================
select tests.claims(null); -- acts as the database itself while setting up
select id as sam from public.students where full_name = 'Sam Three' \gset
-- The Monday three weeks from now (a quiet week, away from the other tests).
select (date_trunc('week', (now() at time zone 'Australia/Adelaide'))::date + 21) as mon \gset
update public.billing_accounts set paused = false where family_id = (select family_id from public.students where id = :'sam'); -- Sam's family is not on hold
-- A helper that adds a 1-hour online session for Sam with T3 at a given local time, and gives back its id.
create function tests.move_session(p_at timestamp) returns uuid language sql as $f$ -- takes the local start time
  insert into public.sessions (student_id, tutor_id, family_id, subject, level_kind, delivery, starts_at, ends_at) -- adds the session:
  select s.id, '00000000-0000-0000-0000-000000000013', s.family_id, 'General Maths', 'school', 'online', -- Sam with T3, online,
         p_at at time zone 'Australia/Adelaide', (p_at + interval '1 hour') at time zone 'Australia/Adelaide' -- at that time, for an hour
  from public.students s where s.full_name = 'Sam Three' -- (Sam's record)
  returning id -- gives back its id
$f$; -- end of the helper
select tests.move_session(:'mon'::date + 1 + time '06:45') as s_a \gset
select tests.move_session(:'mon'::date + 4 + time '06:45') as s_c \gset
select tests.move_session(:'mon'::date + 5 + time '06:45') as s_d \gset
select tests.move_session(:'mon'::date + 6 + time '06:45') as s_e \gset
select tests.move_session((date_trunc('hour', now() at time zone 'Australia/Adelaide') + interval '20 hours')::timestamp) as s_soon \gset

-- Who may offer: not another parent, not CLG staff.
select tests.claims('00000000-0000-0000-0000-000000000004'); -- signs in as parent P4 (not Sam's parent)
set local role authenticated; -- acts as a signed-in user
select tests.refused_with(format($$select public.offer_session_move(%L, %L, '06:45')$$, :'s_a', :'mon'::date + 2), 'Session not found', 'another parent offers a move'); -- refused
reset role; -- back to the test user
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- signs in as the owner admin
set local role authenticated; -- acts as a signed-in user
select tests.refused_with(format($$select public.offer_session_move(%L, %L, '06:45')$$, :'s_a', :'mon'::date + 2), 'Only the tutor or the family', 'CLG staff offer a move'); -- refused
reset role; -- back to the test user

-- The tutor offers Wednesday or Thursday at 6:45am for Tuesday's session.
select tests.claims('00000000-0000-0000-0000-000000000013', 'aal2'); -- signs in as tutor T3
set local role authenticated; -- acts as a signed-in user
select tests.refused_with(format($$select public.offer_session_move(%L, %L, '06:45')$$, :'s_soon', current_date + 3), '24 hours', 'a move with under 24 hours notice'); -- refused
select tests.refused_with(format($$select public.offer_session_move(%L, %L, '06:45')$$, :'s_a', :'mon'::date + 9), 'more than 7 days', 'a new time more than a week away'); -- refused
select tests.refused_with(format($$select public.offer_session_move(%L, %L, '06:50')$$, :'s_a', :'mon'::date + 2), '15, 30 or 45 minutes past', 'a time not on the quarter hour'); -- refused
select public.offer_session_move(:'s_a', :'mon'::date + 2, '06:45', :'mon'::date + 3, '06:45', 'School camp') as offer_a \gset
select tests.refused_with(format($$select public.answer_session_move(%L, 1)$$, :'offer_a'), 'not found', 'the tutor answers their own offer'); -- refused
select tests.refused_with(format($$select public.offer_session_move(%L, %L, '07:00')$$, :'s_a', :'mon'::date + 2), 'moved once', 'a second move for the same session'); -- refused
reset role; -- back to the test user
select tests.eq((select count(*) from public.session_move_offers where id = :'offer_a' and answer_by = 'family' and offered_by_role = 'tutor' -- the offer is saved,
  and expires_at <= now() + interval '48 hours' and expires_at > now() + interval '47 hours'), 1::bigint, 'the offer waits for the family for 48 hours'); -- open for 48 hours
select tests.eq((select count(*) from public.session_notices where session_id = :'s_a' and kind = 'session_move' -- the parent is asked,
  and account_id = '00000000-0000-0000-0000-000000000003' and title = 'Please answer: move a session?'), 1::bigint, 'the parent is asked to answer'); -- one notice

-- Only the people involved can read it.
select tests.claims('00000000-0000-0000-0000-000000000004'); -- signs in as parent P4
set local role authenticated; -- acts as a signed-in user
select tests.eq((select count(*) from public.session_move_offers), 0::bigint, 'another parent sees no move offers'); -- the access rule
select tests.eq((select count(*) from public.list_session_moves()), 0::bigint, 'another parent gets an empty list'); -- the list function
reset role; -- back to the test user

-- The parent picks Thursday: the same session moves.
select tests.claims('00000000-0000-0000-0000-000000000003'); -- signs in as parent P3
set local role authenticated; -- acts as a signed-in user
select tests.eq((select count(*) from public.list_session_moves() where id = :'offer_a'), 1::bigint, 'the parent sees the offer'); -- the list function
select tests.refused_with(format($$select public.answer_session_move(%L, 0)$$, :'offer_a'), 'say why', 'neither works with no reason'); -- refused
select public.answer_session_move(:'offer_a', 2); -- picks the second time
reset role; -- back to the test user
select tests.eq((select count(*) from public.sessions where id = :'s_a' and status = 'scheduled' -- the session itself moved,
  and starts_at = (:'mon'::date + 3 + time '06:45') at time zone 'Australia/Adelaide' and ends_at - starts_at = interval '1 hour'), 1::bigint, 'the same session moves, same length'); -- to Thursday
select tests.eq((select count(*) from public.session_move_offers where id = :'offer_a' and status = 'moved'), 1::bigint, 'the offer is marked moved'); -- the record
select tests.eq((select count(*) from public.session_notices where session_id = :'s_a' and title = 'Session moved' -- the tutor is told,
  and account_id = '00000000-0000-0000-0000-000000000013'), 1::bigint, 'the tutor is told it moved'); -- one notice

-- A family cannot offer a move: asking to move gives up the booked time, so they cancel and offer make-up times instead (Carla, 27 Dec 2026).
select tests.claims('00000000-0000-0000-0000-000000000003'); -- signs in as parent P3
set local role authenticated; -- acts as a signed-in user
select tests.refused_with(format($$select public.offer_session_move(%L, %L, '08:00')$$, :'s_c', :'mon'::date + 4), 'cancel the session', 'a family offers a move'); -- refused, with what to do instead
reset role; -- back to the test user

-- The tutor offers one time; the family says it does not work.
select tests.claims('00000000-0000-0000-0000-000000000013', 'aal2'); -- signs in as tutor T3
set local role authenticated; -- acts as a signed-in user
select public.offer_session_move(:'s_c', :'mon'::date + 4, '08:00') as offer_c \gset
reset role; -- back to the test user
select tests.claims('00000000-0000-0000-0000-000000000003'); -- signs in as parent P3
set local role authenticated; -- acts as a signed-in user
select tests.refused_with(format($$select public.answer_session_move(%L, 2)$$, :'offer_c'), 'pick one of the times', 'picking a second time that was not offered'); -- refused
select public.answer_session_move(:'offer_c', 0, 'I teach at another school then'); -- neither works
reset role; -- back to the test user
select tests.eq((select count(*) from public.sessions where id = :'s_c' and starts_at = (:'mon'::date + 4 + time '06:45') at time zone 'Australia/Adelaide'), 1::bigint, 'the session stays where it was'); -- unchanged
select tests.eq((select count(*) from public.session_notices where session_id = :'s_c' and title = 'Session not moved' -- the tutor is told,
  and account_id = '00000000-0000-0000-0000-000000000013' and body like '%I teach at another school then%'), 1::bigint, 'the tutor is told why'); -- with the reason

-- Reminders, the final reminder and closing.
select tests.claims('00000000-0000-0000-0000-000000000013', 'aal2'); -- signs in as tutor T3
set local role authenticated; -- acts as a signed-in user
select public.offer_session_move(:'s_d', :'mon'::date + 5, '08:00') as offer_d \gset
reset role; -- back to the test user
select tests.claims(null); -- acts as the background job
select tests.eq((select count(*) from public.session_move_offers where id = :'offer_d' and reminders_sent = 0), 1::bigint, 'no reminder straight away'); -- not yet
select private.run_session_moves(); -- runs the job
select tests.eq((select reminders_sent from public.session_move_offers where id = :'offer_d')::bigint, 0::bigint, 'no reminder before 6 hours'); -- still none
update public.session_move_offers set created_at = now() - interval '7 hours' where id = :'offer_d'; -- (test only) as if offered 7 hours ago
select private.run_session_moves(); -- runs the job
select private.run_session_moves(); -- and again
select tests.eq((select count(*) from public.session_notices where session_id = :'s_d' and title = 'Reminder: move a session?' -- the parent is reminded,
  and account_id = '00000000-0000-0000-0000-000000000003'), 1::bigint, 'one reminder after 6 hours, not two'); -- once
update public.session_move_offers set expires_at = now() + interval '30 minutes' where id = :'offer_d'; -- (test only) it closes in 30 minutes
select private.run_session_moves(); -- runs the job
select private.run_session_moves(); -- and again
select tests.eq((select count(*) from public.session_notices where session_id = :'s_d' and title = 'Last chance: move a session?'), 1::bigint, 'one final reminder in the last hour'); -- once
update public.session_move_offers set expires_at = now() - interval '1 minute' where id = :'offer_d'; -- (test only) the time has run out
select private.run_session_moves(); -- runs the job
select tests.eq((select count(*) from public.session_move_offers where id = :'offer_d' and status = 'expired'), 1::bigint, 'the offer closes'); -- closed
select tests.eq((select count(distinct account_id) from public.session_notices where session_id = :'s_d' and title = 'Move offer closed'), 2::bigint, 'both sides are told'); -- the tutor and the parent
select tests.eq((select count(*) from public.sessions where id = :'s_d' and starts_at = (:'mon'::date + 5 + time '06:45') at time zone 'Australia/Adelaide'), 1::bigint, 'the session stays at its time'); -- unchanged

-- Taking an offer back.
select tests.claims('00000000-0000-0000-0000-000000000013', 'aal2'); -- signs in as tutor T3
set local role authenticated; -- acts as a signed-in user
select public.offer_session_move(:'s_e', :'mon'::date + 6, '08:00') as offer_e \gset
reset role; -- back to the test user
select tests.claims('00000000-0000-0000-0000-000000000003'); -- signs in as parent P3
set local role authenticated; -- acts as a signed-in user
select tests.refused_with(format($$select public.withdraw_session_move(%L)$$, :'offer_e'), 'not found', 'the answering side takes it back'); -- refused
reset role; -- back to the test user
select tests.claims('00000000-0000-0000-0000-000000000013', 'aal2'); -- signs in as tutor T3
set local role authenticated; -- acts as a signed-in user
select public.withdraw_session_move(:'offer_e'); -- takes it back
reset role; -- back to the test user
select tests.eq((select count(*) from public.session_move_offers where id = :'offer_e' and status = 'withdrawn'), 1::bigint, 'the offer is taken back'); -- the record
select tests.eq((select count(*) from public.session_notices where session_id = :'s_e' and title = 'Move offer taken back' -- the parent is told,
  and account_id = '00000000-0000-0000-0000-000000000003'), 1::bigint, 'the family is told it was taken back'); -- one notice

-- ===========================================================================
-- 2. Unpaid sessions are cancelled 24 hours before
-- ===========================================================================
select tests.claims(null); -- acts as the database itself
select family_id as fam from public.students where id = :'sam' \gset
insert into public.billing_accounts (family_id, bill_payer_id) values (:'fam', '00000000-0000-0000-0000-000000000003') -- P3 pays for the family
on conflict (family_id) do update set bill_payer_id = excluded.bill_payer_id; -- (names P3 as the bill payer)
select tests.move_session((date_trunc('hour', now() at time zone 'Australia/Adelaide') + interval '30 hours')::timestamp) as u30 \gset
update public.billing_accounts set paused = true, paused_since = now() where family_id = :'fam'; -- the family goes on hold
select private.queue_unpaid_holds(); -- runs the job
select tests.eq((select count(*) from public.session_notices where session_id = :'u30' and kind = 'unpaid_hold' -- the person who pays is warned,
  and account_id = '00000000-0000-0000-0000-000000000003'), 1::bigint, 'the person who pays is warned'); -- one notice
select tests.eq((select count(*) from public.sessions where id = :'u30' and status = 'cancelled'), 0::bigint, 'not cancelled more than 24 hours before'); -- still booked
update public.sessions set starts_at = now() + interval '20 hours', ends_at = now() + interval '21 hours' where id = :'u30'; -- (test only) now 20 hours away
update public.session_notices set created_at = now() - interval '3 hours' where session_id = :'u30' and kind = 'unpaid_hold'; -- (test only) warned 3 hours ago
select private.queue_unpaid_holds(); -- runs the job
select tests.eq((select count(*) from public.sessions where id = :'u30' and status = 'cancelled' and cancelled_by_role = 'admin'), 1::bigint, 'cancelled by CLG within 24 hours when still unpaid'); -- cancelled
select tests.eq((select count(*) from public.session_notices where session_id = :'u30' and kind = 'unpaid_cancelled' -- the tutor is told,
  and account_id = '00000000-0000-0000-0000-000000000013'), 1::bigint, 'the tutor is told'); -- one notice
update public.billing_accounts set paused = false, paused_since = null where family_id = :'fam'; -- off hold again

-- ===========================================================================
-- 3. Per term invoices
-- ===========================================================================
select tests.eq(((select due_on from private.billing_dates('term', 'none', date '2027-02-02')) = date '2027-01-27')::int::bigint, 1::bigint, 'per term: due the Wednesday before a Tuesday start'); -- Wednesday 27 Jan
select tests.eq(((select due_on from private.billing_dates('term', 'none', date '2027-02-01')) = date '2027-01-27')::int::bigint, 1::bigint, 'per term: due the Wednesday before a Monday start'); -- Wednesday 27 Jan
select tests.eq(((select due_on from private.billing_dates('weekly', 'card', date '2027-02-01')) = date '2027-01-28')::int::bigint, 1::bigint, 'weekly: still due 4 days before'); -- unchanged

select id as cal, family_id as calfam from public.students where full_name = 'Cal Two' \gset
insert into public.parent_student_links (parent_id, student_id) values ('00000000-0000-0000-0000-000000000001', :'cal') on conflict do nothing; -- P1 is Cal's parent
delete from public.billing_invoices where family_id = :'calfam'; -- clears Cal's family's invoices
delete from public.billing_accounts where family_id = :'calfam'; -- and billing set-up
insert into public.billing_accounts (family_id, bill_payer_id, plan, method) values (:'calfam', '00000000-0000-0000-0000-000000000001', 'term', 'none'); -- P1 pays per term, by hand
select date_trunc('week', private.billing_today() + 35)::date as tmon \gset
delete from public.sessions where family_id = :'calfam' and starts_at >= (:'tmon'::date - 7) at time zone 'Australia/Adelaide'; -- clears later sessions
insert into public.sessions (student_id, tutor_id, family_id, subject, level_kind, delivery, starts_at, ends_at) -- one session on the first day of "term":
values (:'cal', '00000000-0000-0000-0000-000000000011', :'calfam', 'General Maths', 'school', 'online', -- Cal with T1, online,
        (:'tmon'::date + time '16:00') at time zone 'Australia/Adelaide', (:'tmon'::date + time '17:00') at time zone 'Australia/Adelaide'); -- 4pm to 5pm
select public.billing_build_invoice(:'calfam', :'tmon', :'tmon'::date + 6) as tinv \gset
update public.billing_invoices set status = 'open' where id = :'tinv'; -- (test only) as if sent
select tests.eq(((select due_on from public.billing_invoices where id = :'tinv') = :'tmon'::date - 5)::int::bigint, 1::bigint, 'the per term invoice is due the Wednesday before'); -- Wednesday
select tests.eq(private.billing_should_pause(:'calfam', :'tmon'::date - 3)::int::bigint, 0::bigint, 'no hold on the Friday after the due day'); -- before term
select tests.eq(private.billing_should_pause(:'calfam', :'tmon'::date)::int::bigint, 1::bigint, 'on hold when term starts and it is still unpaid'); -- term has started
select tests.eq(public.billing_queue_term_followups(:'tmon'::date - 7)::bigint, 1::bigint, 'Monday follow-up'); -- Monday
select tests.eq(public.billing_queue_term_followups(:'tmon'::date - 7)::bigint, 0::bigint, 'Monday follow-up once'); -- not again
select tests.eq(public.billing_queue_term_followups(:'tmon'::date - 6)::bigint, 0::bigint, 'nothing on the Tuesday'); -- Tuesday
select tests.eq(public.billing_queue_payment_reminders(:'tmon'::date - 6)::bigint, 0::bigint, 'no "due tomorrow" reminder for a per term invoice paid by hand'); -- replaced by the follow-ups
select tests.eq(public.billing_queue_term_followups(:'tmon'::date - 5)::bigint, 1::bigint, 'Wednesday follow-up'); -- Wednesday
select tests.eq(public.billing_queue_term_followups(:'tmon'::date - 3)::bigint, 1::bigint, 'Friday follow-up'); -- Friday
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-000000000001' -- the Friday words,
  and body like '%sessions go on hold until it is paid%'), 1::bigint, 'the Friday follow-up says what happens when term starts'); -- one notice
select tests.claims('00000000-0000-0000-0000-000000000001'); -- signs in as parent P1
set local role authenticated; -- acts as a signed-in user
select tests.refused_with($$select public.billing_queue_term_followups()$$, 'permission denied', 'a parent sends follow-ups'); -- refused
select tests.eq((select count(*) from public.billing_term_followups), 0::bigint, 'a parent cannot read follow-up rows'); -- the access rule
reset role; -- back to the test user

-- ===========================================================================
-- 4. First-session preparation pay
-- ===========================================================================
select tests.claims(null); -- acts as the daily run
select id as cara from public.students where full_name = 'Cara One' \gset
insert into public.billing_staff_pay (account_id, employment, school_rate_cents) values ('00000000-0000-0000-0000-000000000011', 'casual', 4000) -- T1 is paid $40 an hour
on conflict (account_id) do update set school_rate_cents = 4000; -- (or updated to that)
update public.sessions set status = 'cancelled', cancelled_by_role = 'admin', cancelled_at = starts_at -- (test only) no earlier sessions for Cara with T1
where student_id = :'cara' and tutor_id = '00000000-0000-0000-0000-000000000011' and status = 'completed'; -- (so the next one is the first)
create function tests.prep_session(p_day date) returns uuid language sql as $f$ -- takes the day, gives back a completed session's id
  insert into public.sessions (student_id, tutor_id, family_id, subject, level_kind, delivery, starts_at, ends_at, status, worked_from, worked_to) -- adds the session:
  select s.id, '00000000-0000-0000-0000-000000000011', s.family_id, 'General Maths', 'school', 'online', -- Cara with T1, online,
         (p_day + time '16:00') at time zone 'Australia/Adelaide', (p_day + time '17:00') at time zone 'Australia/Adelaide', 'completed', -- 4pm to 5pm, done,
         (p_day + time '16:00') at time zone 'Australia/Adelaide', (p_day + time '17:00') at time zone 'Australia/Adelaide' -- signed on and off
  from public.students s where s.full_name = 'Cara One' -- (Cara's record)
  returning id -- gives back its id
$f$; -- end of the helper
select tests.prep_session('2026-07-06') as first_s \gset
select tests.prep_session('2026-07-13') as second_s \gset
select tests.prep_session('2027-01-19') as next_year_s \gset
update public.billing_settings set first_prep_from = null; -- switched off
select tests.eq(public.billing_build_first_prep_pay('2026-07-01', '2026-07-31'), 0, 'no preparation pay until a start date is set'); -- off
update public.billing_settings set first_prep_from = '2026-07-01', first_prep_minutes = 30; -- on from 1 July
select tests.eq(public.billing_build_first_prep_pay('2026-07-01', '2026-07-31'), 1, 'one preparation line, for the first session only'); -- one line
select tests.eq(public.billing_build_first_prep_pay('2026-07-01', '2026-07-31'), 1, 'working it out again does not double up'); -- still one
select tests.eq(public.billing_build_first_prep_pay('2027-01-01', '2027-01-31'), 1, 'preparation pay again for the first session of a new year'); -- one line in January
select tests.eq((select amount_cents from public.billing_pay_lines where session_id = :'first_s' and kind = 'first_prep'), 2000, '30 minutes at $40 an hour'); -- $20
select tests.eq((select count(*) from public.billing_pay_lines where session_id = :'second_s' and kind = 'first_prep'), 0::bigint, 'no preparation pay for the second session'); -- none
select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- signs in as tutor T1
set local role authenticated; -- acts as a signed-in user
select tests.refused_with($$select public.billing_build_first_prep_pay('2026-07-01', '2026-07-31')$$, 'Only the owner or a Finance admin', 'a tutor works out pay'); -- refused
reset role; -- back to the test user

-- ===========================================================================
-- 5. The end-of-session prompt
-- ===========================================================================
select tests.claims(null); -- acts as the background job
select tests.move_session((date_trunc('minute', now() at time zone 'Australia/Adelaide') - interval '50 minutes')::timestamp) as ending \gset
select private.queue_summary_prompts(); -- runs the job
select private.queue_summary_prompts(); -- and again
select tests.eq((select count(*) from public.session_notices where session_id = :'ending' and kind = 'summary_prompt' -- the tutor is prompted,
  and account_id = '00000000-0000-0000-0000-000000000013'), 1::bigint, 'the tutor is prompted once when the session ends'); -- once
select tests.eq((select count(*) from public.session_notices where session_id = :'ending' and kind = 'summary_prompt' -- nobody else is,
  and account_id <> '00000000-0000-0000-0000-000000000013'), 0::bigint, 'only the tutor is prompted'); -- just the tutor

-- Undoes everything above.
rollback;
-- Says the checks passed.
\echo '  move sessions and payment timing: all checks passed'
