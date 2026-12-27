-- Tutor checks, 2 Nov 2026: RRHAN-EC everywhere and expiry worked out from
-- the date done. Renewal reminders at 60 and 30 days for every staff member
-- with checks (Carla's notes, 21 Dec 2026; was 6 and 2 weeks for tutors).
-- Runs after tutor_checks.test.sql. Uses tutor T1 (...11) and owner admin (...a0).

select tests.claims(null); -- Signs out, so no one is signed in.

-- Training follows each state's own rules (27 Dec 2026): RRHAN-EC only for
-- South Australian students, Victoria's training only for Victorian students.
select tests.eq((select count(*)::int from public.check_requirements -- Checks the training is listed for its own state:
  where kind = 'rrhan_ec_fundamentals' and basis = 'student_state' and state = 'SA'), 1, 'RRHAN-EC Fundamentals only for SA students'); -- (it is listed there).
select tests.eq((select count(*)::int from public.check_requirements where kind = 'rrhan_ec_fundamentals' and basis = 'student_state' and state <> 'SA'), 0, 'rrhan_ec_fundamentals not needed in other states'); -- Checks no other state lists it.
select tests.eq((select count(*)::int from public.check_requirements -- Checks the training is listed for its own state:
  where kind = 'rrhan_ec_masterclass' and basis = 'student_state' and state = 'SA'), 1, 'RRHAN-EC Masterclass only for SA students'); -- (it is listed there).
select tests.eq((select count(*)::int from public.check_requirements where kind = 'rrhan_ec_masterclass' and basis = 'student_state' and state <> 'SA'), 0, 'rrhan_ec_masterclass not needed in other states'); -- Checks no other state lists it.
select tests.eq((select count(*)::int from public.check_requirements -- Checks the training is listed for its own state:
  where kind = 'vic_wwc_training' and basis = 'student_state' and state = 'VIC'), 1, 'Victoria training only for VIC students'); -- (it is listed there).
select tests.eq((select count(*)::int from public.check_requirements where kind = 'vic_wwc_training' and basis = 'student_state' and state <> 'VIC'), 0, 'vic_wwc_training not needed in other states'); -- Checks no other state lists it.
select tests.eq((select count(*)::int from public.check_requirements -- Checks every state still needs its own working with children check:
  where basis = 'student_state' and kind::text not in ('rrhan_ec_fundamentals', 'rrhan_ec_masterclass', 'vic_wwc_training')), 8, 'each state still needs its own card'); -- (one card per state).

-- Expiry from the date done, for training with a set life.
insert into public.tutor_checks (tutor_id, kind, completed_on) values -- Adds a first aid certificate for tutor T1:
  ('00000000-0000-0000-0000-000000000011', 'first_aid', current_date - 10) -- (done 10 days ago, no expiry)
-- and keeps its id as fa.
returning id as fa \gset
select tests.eq((select (expires_on = (current_date - 10 + interval '3 years')::date)::int from public.tutor_checks where id = :'fa'), 1, 'first aid: 3 years from the date done'); -- Checks: first aid: 3 years from the date done.
select tests.fails($$insert into public.tutor_checks (tutor_id, kind, reference, completed_on) values ('00000000-0000-0000-0000-000000000011', 'wwcc_sa', 'X1', current_date - 10)$$, 'a card needs its expiry date'); -- Checks this is refused: a card needs its expiry date.
select tests.fails($$insert into public.tutor_checks (tutor_id, kind) values ('00000000-0000-0000-0000-000000000011', 'first_aid')$$, 'no dates at all'); -- Checks this is refused: no dates at all.
delete from public.tutor_checks where id = :'fa'; -- Removes it.
insert into public.tutor_checks (tutor_id, kind, completed_on) values -- Adds Victoria's child safety training for tutor T1:
  ('00000000-0000-0000-0000-000000000011', 'vic_wwc_training', current_date - 10) -- (done 10 days ago, no expiry)
-- and keeps its id as vt.
returning id as vt \gset
select tests.eq((select (expires_on = (current_date - 10 + interval '5 years')::date)::int from public.tutor_checks where id = :'vt'), 1, 'Victoria training: 5 years from the date done'); -- Checks: Victoria training lasts 5 years.
delete from public.tutor_checks where id = :'vt'; -- Removes it.

-- A verified check expiring in 50 days: one reminder now, another at 30 days.
update public.tutor_profiles set active = true where account_id = '00000000-0000-0000-0000-000000000011'; -- Makes tutor T1 active.
insert into public.tutor_checks (tutor_id, kind, reference, expires_on) values -- Adds a Queensland blue card for tutor T1:
  ('00000000-0000-0000-0000-000000000011', 'blue_card_qld', 'QLD-1', current_date + 61) -- expiring in 61 days (too early for a reminder),
-- and keeps its id as soon.
returning id as soon \gset
select tests.eq(private.queue_check_reminders(), 0, 'no reminder at 61 days'); -- Checks: nothing yet at 61 days.
update public.tutor_checks set expires_on = current_date + 50 where id = :'soon'; -- Moves the expiry to 50 days away.
select tests.eq(private.queue_check_reminders(), 1, 'reminded within 60 days'); -- Checks: reminded within 60 days.
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-000000000011' -- Checks the tutor gets a "time to renew" notice:
  and kind = 'check_renewal' and title = 'Time to renew: QLD blue card'), 1, 'tutor gets a notice with the check''s name'); -- (one notice, naming the check properly).
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-0000000000a0' -- Checks admins are not told yet:
  and kind = 'staff_alert' and title like 'Check expiring%'), 0, 'admins not told at 60 days'); -- (no alert yet).
select tests.eq(private.queue_check_reminders(), 0, 'not again until 30 days'); -- Checks: not again until 30 days.
update public.tutor_checks set expires_on = current_date + 30 where id = :'soon'; -- Moves the expiry to 30 days away.
select tests.eq(private.queue_check_reminders(), 1, 'reminded at 30 days'); -- Checks: reminded at 30 days.
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-0000000000a0' -- Checks admins are told at 30 days:
  and kind = 'staff_alert' and title like 'Check expiring%'), 1, 'admins told at 30 days'); -- (one "check expiring" alert).
select tests.eq(private.queue_check_reminders(), 0, 'each reminder once'); -- Checks: each reminder once.

-- A renewed check stops reminders for the old one.
update public.tutor_checks set reminded_60d_at = null, reminded_30d_at = null where id = :'soon'; -- Clears the reminder marks.
insert into public.tutor_checks (tutor_id, kind, reference, expires_on) values -- Adds a renewed blue card:
  ('00000000-0000-0000-0000-000000000011', 'blue_card_qld', 'QLD-2', current_date + 1000) -- expiring in about three years,
-- and keeps its id as renewed.
returning id as renewed \gset
select tests.eq(private.queue_check_reminders(), 0, 'no reminder once renewed'); -- Checks: no reminder once renewed.
delete from public.tutor_checks where id in (:'soon', :'renewed'); -- Removes both test cards.

-- A switched-off tutor (for example someone who has left) gets no reminders.
update public.tutor_profiles set active = false where account_id = '00000000-0000-0000-0000-000000000011'; -- Switches tutor T1 off.
insert into public.tutor_checks (tutor_id, kind, reference, expires_on) values -- Adds a card expiring soon:
  ('00000000-0000-0000-0000-000000000011', 'wwcc_sa', 'SA-OFF', current_date + 20) -- in 20 days,
-- and keeps its id as off.
returning id as off \gset
select tests.eq(private.queue_check_reminders(), 0, 'switched-off tutor not reminded'); -- Checks: no reminder for a switched-off tutor.
delete from public.tutor_checks where id = :'off'; -- Removes the test card.
update public.tutor_profiles set active = true where account_id = '00000000-0000-0000-0000-000000000011'; -- Switches tutor T1 back on.

-- Prints that every check in this file passed.
\echo '  tutor check reminders: all checks passed'
