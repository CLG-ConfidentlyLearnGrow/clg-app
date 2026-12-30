-- Taking a break, deletion requests through the owner, and warnings before
-- automatic deletion (Carla, 30 Dec 2026). Reuses access_rules.test.sql
-- people: owner Olive (...a0) and operations admin (...b0).
-- Adds parents Bea (...f01), Ben (...f02, Bea's co-parent), Cal (...f03, a
-- sole parent) and Dot (...f04, a stranger), tutor Tess (...f10), an unused
-- login Ula (...f20) and parent Vi (...f21).

-- ===========================================================================
-- Setting up
-- ===========================================================================

select tests.claims(null); -- Signs out, so no one is signed in.
insert into auth.users (id, email, raw_user_meta_data) values -- Adds the test people:
  ('00000000-0000-0000-0000-000000000f01', 'bea@example.com', '{"signup_as":"parent","full_name":"Bea Break"}'), -- Bea,
  ('00000000-0000-0000-0000-000000000f02', 'ben@example.com', '{"signup_as":"parent","full_name":"Ben Break"}'), -- Ben,
  ('00000000-0000-0000-0000-000000000f03', 'cal@example.com', '{"signup_as":"parent","full_name":"Cal Alone"}'), -- Cal,
  ('00000000-0000-0000-0000-000000000f04', 'dot@example.com', '{"signup_as":"parent","full_name":"Dot Stranger"}'), -- Dot,
  ('00000000-0000-0000-0000-000000000f10', 'tess@example.com', '{"signup_as":"parent","full_name":"Tess Tutor"}'), -- Tess,
  ('00000000-0000-0000-0000-000000000f20', 'ula@example.com', '{"signup_as":"parent","full_name":"Ula Unused"}'), -- Ula,
  ('00000000-0000-0000-0000-000000000f21', 'vi@example.com', '{"signup_as":"parent","full_name":"Vi Warned"}'); -- and Vi.
insert into public.account_roles (account_id, role) values ('00000000-0000-0000-0000-000000000f10', 'tutor') on conflict do nothing; -- Tess is a tutor,
insert into public.tutor_profiles (account_id) values ('00000000-0000-0000-0000-000000000f10') on conflict do nothing; -- with a tutor profile.

-- Bea adds her child Kit; Cal adds Lone; Dot adds Dee; Vi adds Val.
select tests.claims('00000000-0000-0000-0000-000000000f01'); -- Signs in as Bea.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select public.add_my_child('Kit Break', (current_date - interval '10 years')::date, 'SA', 'Year 5', 'Hill PS', '[{"subject": "English"}]') as kit \gset
reset role; -- Goes back to the all-powerful test user (access rules off).
select tests.claims('00000000-0000-0000-0000-000000000f03'); -- Signs in as Cal.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select public.add_my_child('Lone Alone', (current_date - interval '9 years')::date, 'SA', 'Year 4', 'Hill PS', '[{"subject": "English"}]') as lone \gset
reset role; -- Goes back to the all-powerful test user (access rules off).
select tests.claims('00000000-0000-0000-0000-000000000f04'); -- Signs in as Dot.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select public.add_my_child('Dee Stranger', (current_date - interval '9 years')::date, 'SA', 'Year 4', 'Hill PS', '[{"subject": "English"}]') as dee \gset
reset role; -- Goes back to the all-powerful test user (access rules off).
select tests.claims('00000000-0000-0000-0000-000000000f21'); -- Signs in as Vi.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select public.add_my_child('Val Warned', (current_date - interval '9 years')::date, 'SA', 'Year 4', 'Hill PS', '[{"subject": "English"}]') as val \gset
reset role; -- Goes back to the all-powerful test user (access rules off).
select tests.claims(null); -- Signs out, so no one is signed in.
select family_id as kit_family from public.students where id = :'kit' \gset

-- Ben is Kit's other parent (an admin would normally link him).
insert into public.parent_profiles (account_id) values ('00000000-0000-0000-0000-000000000f02') on conflict do nothing; -- Ben's family profile (if not made at sign-up),
insert into public.parent_student_links (parent_id, student_id, can_manage) values ('00000000-0000-0000-0000-000000000f02', :'kit', true) on conflict do nothing; -- linked to Kit.

-- Kit has a tutor match, a waiting list place and a session next week.
-- (Added with the database's own checks paused, as setup only.)
set session_replication_role = replica; -- Pauses triggers for the setup rows.
insert into public.tutor_assignments (tutor_id, student_id, subject, starts_on) values ('00000000-0000-0000-0000-000000000f10', :'kit', 'English', current_date - 30); -- Kit's match with Tess,
insert into public.waitlist (student_id, subject, minutes) values (:'kit', 'Maths', 60); -- a waiting list place for Maths,
insert into public.sessions (id, student_id, tutor_id, family_id, subject, level_kind, delivery, starts_at, ends_at) values -- and a session next week:
  ('00000000-0000-0000-0000-000000000f50', :'kit', '00000000-0000-0000-0000-000000000f10', :'kit_family', 'English', 'school', 'online', now() + interval '7 days', now() + interval '7 days 1 hour'); -- (online, 1 hour)
set session_replication_role = origin; -- Turns triggers back on.

-- ===========================================================================
-- Part 1: Take a break
-- ===========================================================================

select tests.claims('00000000-0000-0000-0000-000000000f01'); -- Signs in as Bea.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.eq((select count(*) from public.my_break_families()), 1, 'Bea sees her family'); -- Checks: Bea sees her family.
select tests.eq((select sessions_booked from public.my_break_families()), 1, 'one session still booked'); -- Checks: one session still booked.
select tests.fails(format($$select public.family_break_start(%L, 'Busy term')$$, :'kit_family'), 'break with a session booked'); -- Checks this is refused: break with a session booked.
reset role; -- Goes back to the all-powerful test user (access rules off).

select tests.claims('00000000-0000-0000-0000-000000000f04'); -- Signs in as Dot (a stranger).
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.fails(format($$select public.family_break_start(%L)$$, :'kit_family'), 'stranger starts a break'); -- Checks this is refused: stranger starts a break.
select tests.eq((select count(*) from public.my_break_families() where family_id = :'kit_family'), 0, 'stranger does not see the family'); -- Checks: stranger does not see the family.
reset role; -- Goes back to the all-powerful test user (access rules off).

update public.sessions set status = 'cancelled', cancelled_at = now() where id = '00000000-0000-0000-0000-000000000f50'; -- The session is cancelled (the usual way, in real use).

select tests.claims('00000000-0000-0000-0000-000000000f01'); -- Signs in as Bea.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select public.family_break_start(:'kit_family', 'Busy term'); -- Bea starts a break.
select tests.eq((select count(*) from public.my_break_families() where on_break), 1, 'family is on a break'); -- Checks: family is on a break.
select tests.fails(format($$select public.family_break_start(%L)$$, :'kit_family'), 'second break at once'); -- Checks this is refused: second break at once.
reset role; -- Goes back to the all-powerful test user (access rules off).
select tests.eq((select count(*) from public.tutor_assignments where student_id = :'kit' and ends_on = current_date), 1, 'tutor match ended today'); -- Checks: tutor match ended today.
select tests.eq((select count(*) from public.waitlist where student_id = :'kit' and closed_at is not null), 1, 'waiting list place closed'); -- Checks: waiting list place closed.
select tests.fails(format($$insert into public.waitlist (student_id, subject, minutes) values (%L, 'Maths', 60)$$, :'kit'), 'waiting list place while on a break'); -- Checks this is refused: waiting list place while on a break.
select tests.fails(format($$insert into public.tutor_assignments (tutor_id, student_id, subject) values ('00000000-0000-0000-0000-000000000f10', %L, 'English')$$, :'kit'), 'new match while on a break'); -- Checks this is refused: new match while on a break.

select tests.claims('00000000-0000-0000-0000-000000000f02'); -- Signs in as Ben (the other parent).
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.eq((select count(*) from public.family_breaks), 1, 'other parent sees the break'); -- Checks: other parent sees the break.
select public.family_break_end(:'kit_family'); -- Ben ends the break ("Come back").
select tests.eq((select count(*) from public.my_break_families() where on_break), 0, 'break ended'); -- Checks: break ended.
select tests.fails(format($$select public.family_break_end(%L)$$, :'kit_family'), 'end a break that is not there'); -- Checks this is refused: end a break that is not there.
reset role; -- Goes back to the all-powerful test user (access rules off).

select tests.claims('00000000-0000-0000-0000-000000000f04'); -- Signs in as Dot.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.eq((select count(*) from public.family_breaks), 0, 'stranger sees no breaks'); -- Checks: stranger sees no breaks.
reset role; -- Goes back to the all-powerful test user (access rules off).

-- ===========================================================================
-- Part 2: deletion requests
-- ===========================================================================

-- Kit has another session next week, already paid for ($95).
set session_replication_role = replica; -- Pauses triggers for the setup rows.
insert into public.sessions (id, student_id, tutor_id, family_id, subject, level_kind, delivery, starts_at, ends_at) values -- the session:
  ('00000000-0000-0000-0000-000000000f51', :'kit', '00000000-0000-0000-0000-000000000f10', :'kit_family', 'English', 'school', 'online', now() + interval '8 days', now() + interval '8 days 1 hour'); -- (online, 1 hour)
insert into public.billing_invoices (id, family_id, family_name, plan, method, period_start, period_end, first_session_on, send_on, due_on, charge_on, status, subtotal_cents, total_cents) values -- a paid invoice:
  ('00000000-0000-0000-0000-000000000f60', :'kit_family', 'Break family', 'weekly', 'card', current_date, current_date + 13, current_date + 8, current_date, current_date, current_date, 'paid', 9500, 9500); -- ($95)
insert into public.billing_invoice_lines (invoice_id, session_id, student_id, line_date, description, minutes, billed_minutes, hourly_cents, amount_cents) values -- with a line for the session:
  ('00000000-0000-0000-0000-000000000f60', '00000000-0000-0000-0000-000000000f51', :'kit', current_date + 8, 'English session', 60, 60, 9500, 9500); -- ($95)
set session_replication_role = origin; -- Turns triggers back on.

-- Bea asks to delete Kit's information. Ben is told.
select tests.claims('00000000-0000-0000-0000-000000000f01'); -- Signs in as Bea.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.fails($$select public.deletion_request_make(false, '{}')$$, 'nothing ticked'); -- Checks this is refused: nothing ticked.
select public.deletion_request_make(false, array[:'kit']::uuid[], 'Moving overseas') as bea_req \gset
select tests.fails(format($$select public.deletion_request_make(false, array[%L]::uuid[])$$, :'kit'), 'second open request'); -- Checks this is refused: second open request.
select tests.eq((select count(*) from public.privacy_requests where kind = 'deletion' and account_id = auth.uid()), 1, 'privacy request made too'); -- Checks: privacy request made too.
select tests.eq((select count(*) from public.deletion_requests where status = 'waiting' and names like '%Kit Break%'), 1, 'asker sees it waiting'); -- Checks: asker sees it waiting.
select tests.fails($$select confirm_email from public.deletion_requests$$, 'reads the kept email column'); -- Checks this is refused: reads the kept email column.
select tests.fails(format($$select public.deletion_request_object(%L, 'I changed my mind')$$, :'bea_req'), 'asker objects to own request'); -- Checks this is refused: asker objects to own request.
reset role; -- Goes back to the all-powerful test user (access rules off).
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-000000000f02' and kind = 'account_change'), 1, 'other parent told'); -- Checks: other parent told.

select tests.claims('00000000-0000-0000-0000-000000000f04'); -- Signs in as Dot (a stranger).
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.eq((select count(*) from public.deletion_requests), 0, 'stranger sees no requests'); -- Checks: stranger sees no requests.
select tests.fails(format($$select public.deletion_request_make(false, array[%L]::uuid[])$$, :'kit'), 'stranger asks about Kit'); -- Checks this is refused: stranger asks about Kit.
select tests.fails(format($$select public.deletion_request_object(%L, 'No')$$, :'bea_req'), 'stranger objects'); -- Checks this is refused: stranger objects.
reset role; -- Goes back to the all-powerful test user (access rules off).

-- Ben objects, so it waits for the owner.
select tests.claims('00000000-0000-0000-0000-000000000f02'); -- Signs in as Ben.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.eq((select count(*) from public.deletion_requests), 1, 'other parent sees the request'); -- Checks: other parent sees the request.
select tests.fails(format($$select public.deletion_request_object(%L, ' ')$$, :'bea_req'), 'objection with no reason'); -- Checks this is refused: objection with no reason.
select public.deletion_request_object(:'bea_req', 'I would like Kit to keep going later'); -- Ben objects.
select tests.eq((select count(*) from public.deletion_requests where status = 'objected'), 1, 'request objected to'); -- Checks: request objected to.
reset role; -- Goes back to the all-powerful test user (access rules off).

-- Only the owner decides.
select tests.claims('00000000-0000-0000-0000-0000000000b0', 'aal2'); -- Signs in as the operations admin.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.eq((select count(*) from public.deletion_requests where id = :'bea_req'), 1, 'operations admin sees the request'); -- Checks: operations admin sees the request.
select tests.fails(format($$select public.deletion_request_approve(%L)$$, :'bea_req'), 'operations admin approves'); -- Checks this is refused: operations admin approves.
select tests.fails(format($$select public.deletion_request_delete_now(%L)$$, :'bea_req'), 'operations admin deletes now'); -- Checks this is refused: operations admin deletes now.
reset role; -- Goes back to the all-powerful test user (access rules off).

select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- Signs in as the owner.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select public.deletion_request_approve(:'bea_req', 'Thank you for letting us know.'); -- The owner approves (after talking with both parents).
select tests.eq((select count(*) from public.deletion_requests where id = :'bea_req' and status = 'cooling_off' and delete_on > now() + interval '13 days'), 1, '14 days to change your mind'); -- Checks: 14 days to change your mind.
select tests.eq((select refund_cents from public.deletion_requests where id = :'bea_req'), 9500, 'prepaid session to refund'); -- Checks: prepaid session to refund.
select tests.fails(format($$select public.deletion_request_approve(%L)$$, :'bea_req'), 'approved twice'); -- Checks this is refused: approved twice.
reset role; -- Goes back to the all-powerful test user (access rules off).
select tests.eq((select count(*) from public.privacy_requests p join public.deletion_requests d on d.privacy_request_id = p.id where d.id = :'bea_req' and p.status = 'in_progress' and p.outcome like 'CLG has approved%'), 1, 'asker told when it will happen'); -- Checks: asker told when it will happen.
select tests.eq(private.run_deletion_requests(), 0, 'nothing carried out before the 14 days'); -- Checks: nothing carried out before the 14 days.

-- A hold stops it; then the owner deletes straight away.
insert into public.retention_holds (student_id, reason) values (:'kit', 'Open complaint'); -- A hold on Kit's records.
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- Signs in as the owner.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.fails(format($$select public.deletion_request_delete_now(%L)$$, :'bea_req'), 'delete while held'); -- Checks this is refused: delete while held.
reset role; -- Goes back to the all-powerful test user (access rules off).
update public.retention_holds set released_at = now() where student_id = :'kit' and released_at is null; -- The hold is released.
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- Signs in as the owner.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select public.deletion_request_delete_now(:'bea_req'); -- The owner deletes straight away (fast track).
reset role; -- Goes back to the all-powerful test user (access rules off).
select tests.claims(null); -- Signs out, so no one is signed in.
select tests.eq((select count(*) from public.students where id = :'kit'), 0, 'Kit deleted'); -- Checks: Kit deleted.
select tests.eq((select count(*) from auth.users where id = '00000000-0000-0000-0000-000000000f01'), 1, 'Bea keeps her login'); -- Checks: Bea keeps her login.
select tests.eq((select count(*) from public.billing_invoices where id = '00000000-0000-0000-0000-000000000f60'), 1, 'invoice kept by law'); -- Checks: invoice kept by law.
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-000000000f10' and kind = 'session_cancelled'), 1, 'tutor told the session is off'); -- Checks: tutor told the session is off.
select tests.eq((select count(*) from public.deletion_requests where id = :'bea_req' and status = 'done' and names is not null and reason is null and confirm_email is null), 1, 'done, name kept until refunded'); -- Checks: done, name kept until refunded.
select tests.eq((select count(*) from public.privacy_requests p join public.deletion_requests d on d.privacy_request_id = p.id where d.id = :'bea_req' and p.status = 'done' and p.closed_at is not null), 1, 'privacy request closed'); -- Checks: privacy request closed.
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-000000000f01' and title = 'Information deleted'), 1, 'asker told it is done'); -- Checks: asker told it is done.
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- Signs in as the owner.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select public.deletion_request_refund_done(:'bea_req'); -- The owner marks the refund done.
select tests.fails(format($$select public.deletion_request_refund_done(%L)$$, :'bea_req'), 'refund marked twice'); -- Checks this is refused: refund marked twice.
select tests.eq((select count(*) from public.deletion_requests where id = :'bea_req' and names is null and refund_done_at is not null), 1, 'names cleared once refunded'); -- Checks: names cleared once refunded.
reset role; -- Goes back to the all-powerful test user (access rules off).

-- Cal is Lone's only parent: deleting his login must include Lone. He
-- cancels once, then asks again and it is carried out by the nightly job.
select tests.claims('00000000-0000-0000-0000-000000000f03'); -- Signs in as Cal.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.fails($$select public.deletion_request_make(true, '{}')$$, 'sole parent leaves child behind'); -- Checks this is refused: sole parent leaves child behind.
select public.deletion_request_make(true, array[:'lone']::uuid[]) as cal_req \gset
select public.deletion_request_cancel(:'cal_req'); -- Cal changes his mind.
select tests.eq((select count(*) from public.deletion_requests where id = :'cal_req' and status = 'cancelled' and names is null), 1, 'cancelled, details cleared'); -- Checks: cancelled, details cleared.
select tests.fails(format($$select public.deletion_request_cancel(%L)$$, :'cal_req'), 'cancelled twice'); -- Checks this is refused: cancelled twice.
select public.deletion_request_make(true, array[:'lone']::uuid[]) as cal_req2 \gset
reset role; -- Goes back to the all-powerful test user (access rules off).
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- Signs in as the owner.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select public.deletion_request_approve(:'cal_req2'); -- The owner approves.
reset role; -- Goes back to the all-powerful test user (access rules off).
select tests.claims(null); -- Signs out, so no one is signed in.
update public.deletion_requests set delete_on = now() - interval '1 minute' where id = :'cal_req2'; -- The 14 days pass.
select tests.eq(private.run_deletion_requests(), 1, 'nightly job carries it out'); -- Checks: nightly job carries it out.
select tests.eq((select count(*) from auth.users where id = '00000000-0000-0000-0000-000000000f03'), 0, 'Cal''s login deleted'); -- Checks: Cal's login deleted.
select tests.eq((select count(*) from public.students where id = :'lone'), 0, 'Lone deleted'); -- Checks: Lone deleted.
select tests.eq((select count(*) from public.deletion_requests where id = :'cal_req2' and status = 'done' and names is null and confirm_email = 'cal@example.com'), 1, 'email kept only for the answer'); -- Checks: email kept only for the answer.
select tests.eq((select count(*) from public.deletion_done_emails_claim(10)), 1, 'it is done email sent'); -- Checks: it is done email sent.
select tests.eq((select count(*) from public.deletion_requests where confirm_email is not null), 0, 'email address cleared once sent'); -- Checks: email address cleared once sent.

-- Staff cannot use this for their own login; the owner can refuse.
select tests.claims('00000000-0000-0000-0000-000000000f10'); -- Signs in as Tess (a tutor).
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.fails($$select public.deletion_request_make(true, '{}')$$, 'staff deletes own login'); -- Checks this is refused: staff deletes own login.
reset role; -- Goes back to the all-powerful test user (access rules off).
select tests.claims('00000000-0000-0000-0000-000000000f04'); -- Signs in as Dot.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select public.deletion_request_make(false, array[:'dee']::uuid[]) as dot_req \gset
reset role; -- Goes back to the all-powerful test user (access rules off).
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- Signs in as the owner.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.fails(format($$select public.deletion_request_refuse(%L, ' ')$$, :'dot_req'), 'refuse with no reason'); -- Checks this is refused: refuse with no reason.
select public.deletion_request_refuse(:'dot_req', 'There is an open child safety matter, so CLG must keep these records for now.'); -- The owner refuses, with the reason.
reset role; -- Goes back to the all-powerful test user (access rules off).
select tests.eq((select count(*) from public.privacy_requests p join public.deletion_requests d on d.privacy_request_id = p.id where d.id = :'dot_req' and p.status = 'refused'), 1, 'privacy request refused with the reason'); -- Checks: privacy request refused with the reason.
select tests.eq((select count(*) from public.students where id = :'dee'), 1, 'refused: nothing deleted'); -- Checks: refused: nothing deleted.

-- ===========================================================================
-- Part 3: warnings before automatic deletion, and "Keep my account"
-- ===========================================================================

-- Ula has not signed in for 12 months less 10 days; Val's last activity
-- was 2 years less 5 days ago.
update public.accounts set created_at = now() - interval '12 months' + interval '10 days' where id = '00000000-0000-0000-0000-000000000f20'; -- Ula's login is old,
update auth.users set created_at = now() - interval '12 months' + interval '10 days', last_sign_in_at = now() - interval '12 months' + interval '10 days' where id = '00000000-0000-0000-0000-000000000f20'; -- and last used then.
update public.students set created_at = now() - interval '2 years' + interval '5 days', last_activity_at = now() - interval '2 years' + interval '5 days' where id = :'val'; -- Val's records are nearly due.

select private.queue_retention_warnings(); -- Queues the warnings.
select tests.eq((select count(*) from public.retention_warnings where account_id = '00000000-0000-0000-0000-000000000f20' and stage = 30), 1, '30-day warning for Ula'); -- Checks: 30-day warning for Ula.
select tests.eq((select count(*) from public.retention_warnings where account_id = '00000000-0000-0000-0000-000000000f21' and record_id = :'val' and stage = 7 and due_on >= current_date + 7), 1, '7-day warning for Val''s parent'); -- Checks: 7-day warning for Val's parent.
select private.queue_retention_warnings(); -- Queues again (should add nothing new).
select tests.eq((select count(*) from public.retention_warnings where account_id in ('00000000-0000-0000-0000-000000000f20', '00000000-0000-0000-0000-000000000f21')), 2, 'each warning once'); -- Checks: each warning once.
select tests.eq((select count(*) from public.retention_warning_emails_claim(100) where email in ('ula@example.com', 'vi@example.com') and button = 'Keep my account'), 2, 'warning emails handed to the sender'); -- Checks: warning emails handed to the sender.

-- Val is due in 5 days, but the warning has only just gone out: kept.
update public.students set created_at = now() - interval '2 years' - interval '1 day', last_activity_at = now() - interval '2 years' - interval '1 day' where id = :'val'; -- Val's date passes.
select private.run_retention(); -- Runs the nightly clean-up.
select tests.eq((select count(*) from public.students where id = :'val'), 1, 'kept until the warning is a week old'); -- Checks: kept until the warning is a week old.

-- Vi presses "Keep my account": Val is kept for another 2 years.
select tests.claims('00000000-0000-0000-0000-000000000f21'); -- Signs in as Vi.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.eq((select count(*) from public.my_retention_due() where kind = 'student'), 1, 'Vi sees Val is due'); -- Checks: Vi sees Val is due.
select tests.fails($$select * from public.retention_keeps$$, 'reads the keep table directly'); -- Checks this is refused: reads the keep table directly.
select tests.eq(public.retention_keep_mine(), 2, 'login and Val kept'); -- Checks: login and Val kept.
select tests.eq((select count(*) from public.my_retention_due()), 0, 'nothing due now'); -- Checks: nothing due now.
reset role; -- Goes back to the all-powerful test user (access rules off).
select tests.claims(null); -- Signs out, so no one is signed in.
update public.retention_warnings set emailed_at = now() - interval '7 days' where account_id = '00000000-0000-0000-0000-000000000f21'; -- Even once the warning is a week old,
select private.run_retention(); -- runs the nightly clean-up:
select tests.eq((select count(*) from public.students where id = :'val'), 1, 'kept after Keep my account'); -- Checks: kept after Keep my account.

-- Ula did nothing: once her warning is a week old and her date has passed, her login goes.
update public.accounts set created_at = now() - interval '13 months' where id = '00000000-0000-0000-0000-000000000f20'; -- Her date passes,
update auth.users set created_at = now() - interval '13 months', last_sign_in_at = now() - interval '13 months' where id = '00000000-0000-0000-0000-000000000f20'; -- (both dates)
select private.run_retention(); -- Runs the nightly clean-up.
select tests.eq((select count(*) from auth.users where id = '00000000-0000-0000-0000-000000000f20'), 1, 'not deleted until warned a week ago'); -- Checks: not deleted until warned a week ago.
update public.retention_warnings set emailed_at = now() - interval '7 days' where account_id = '00000000-0000-0000-0000-000000000f20'; -- Her warning is now a week old.
select private.run_retention(); -- Runs the nightly clean-up.
select tests.eq((select count(*) from auth.users where id = '00000000-0000-0000-0000-000000000f20'), 0, 'unused login deleted after the warning'); -- Checks: unused login deleted after the warning.

-- Prints that every check in this file passed.
\echo '  take a break and delete requests: all checks passed'
