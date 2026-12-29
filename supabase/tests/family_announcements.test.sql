-- Summary: checks announcements to all families (Carla, 30 Nov 2026): only
-- full admins with two-step sign-in can write, preview, export and send;
-- the audience is parents and payers, never a learner's own login; sending
-- needs the preview's number; each person sees only their own notices; the
-- email greets them by first name and waits for quiet hours; pop-ups carry
-- no details; and the contact list download is recorded in the audit log.
-- Reuses access_rules.test.sql people: owner Olive (...a0), operations admin
-- Sam Staff (...b0), tutor T1 (...11). Everything is rolled back.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- Runs the announcements database change again (checks it can run twice).
\ir ../migrations/20261127100100_family_announcements.sql
-- Runs the quiet hours change again (it holds the newest quiet hours rules for this feature).
\ir ../migrations/20261229100100_quiet_hours_personal_real_time.sql

\set sam '00000000-0000-0000-0000-0000000000b0'
-- (Sam Staff's account id: operations admin)
\set t1 '00000000-0000-0000-0000-000000000011'
-- (tutor T1's account id)
\set court '00000000-0000-0000-0000-0000000000c1'
-- (Courtney, a parent in the test family)
\set extra '00000000-0000-0000-0000-0000000000c2'
-- (Eli, an extra payer in the test family)
\set lou '00000000-0000-0000-0000-0000000000c3'
-- (Lou, a learner with their own login)
\set fam '00000000-0000-0000-0000-0000000000f1'
-- (the test family's id)

-- 1. Setting up a test family (as the database itself).
select tests.claims(null); -- acts as the database itself while setting up
insert into auth.users (id, email, raw_user_meta_data) values -- adds three people:
  (:'court', 'courtney@example.com', '{"signup_as":"parent","full_name":"Courtney Test"}'), -- Courtney, a parent,
  (:'extra', 'eli@example.com', '{"signup_as":"parent","full_name":"Eli Extra"}'), -- Eli, who will share the bill,
  (:'lou', 'lou@example.com', json_build_object('signup_as', 'learner', 'full_name', 'Lou Learner', 'state', 'SA', 'year_level', 'Year 11', 'school', 'Hill HS', 'date_of_birth', (current_date - interval '16 years')::date)); -- and Lou, a learner aged 16 with their own login
insert into public.families (id, name) values (:'fam', 'Test family'); -- the family
update public.students set family_id = :'fam' where account_id = :'lou'; -- Lou joins the test family
update public.billing_accounts set bill_payer_id = null where bill_payer_id = :'lou'; -- Lou pays for nothing (so the test only checks a learner who does not pay)
insert into public.parent_student_links (parent_id, student_id, verified_at) select :'court', id, now() from public.students where account_id = :'lou'; -- Courtney is Lou's parent
insert into public.billing_accounts (family_id) values (:'fam') on conflict (family_id) do nothing; -- the family's billing account, if not already made
update public.billing_accounts set bill_payer_id = :'court' where family_id = :'fam'; -- Courtney pays the bill
insert into public.billing_payers (family_id, account_id, share_percent) values (:'fam', :'extra', 50); -- Eli pays half

-- 2. Only full admins with two-step sign-in can use announcements.
select tests.claims(:'t1', 'aal2'); -- signs in as tutor T1
set role authenticated; -- acts as a signed-in person, so access rules apply
select tests.fails($q$select public.announcement_save(null, 'Hello families', 'A message for every family.', 'family_contacts', true, true)$q$, 'a tutor cannot write announcements'); -- refused
select tests.fails($q$select * from public.announcement_audience('family_contacts')$q$, 'a tutor cannot see the family contact list'); -- refused
reset role; -- back to the database itself
select tests.claims(:'court', 'aal1'); -- signs in as Courtney (a parent)
set role authenticated; -- acts as a signed-in person
select tests.fails($q$select * from public.announcement_audience('family_contacts')$q$, 'a parent cannot see the family contact list'); -- refused
select tests.fails($q$insert into public.announcements (title, body) values ('Direct', 'Direct insert attempt.')$q$, 'nobody adds announcements directly'); -- refused
reset role; -- back to the database itself
select tests.claims(:'sam', 'aal1'); -- Sam WITHOUT two-step sign-in
set role authenticated; -- acts as a signed-in person
select tests.fails($q$select public.announcement_save(null, 'Hello families', 'A message for every family.', 'family_contacts', true, true)$q$, 'an admin without two-step sign-in cannot write announcements'); -- refused
reset role; -- back to the database itself

-- 3. Sam (operations, two-step) writes a draft and checks the preview.
select tests.claims(:'sam', 'aal2'); -- Sam with two-step sign-in
set role authenticated; -- acts as a signed-in person
select tests.fails($q$select public.announcement_save(null, 'Hi', 'Too short heading test.', 'family_contacts', true, true)$q$, 'a heading needs at least 3 letters'); -- refused
select tests.fails($q$select public.announcement_save(null, 'Hello families', 'A message for every family.', 'everyone', true, true)$q$, 'the audience must be a known one'); -- refused
select tests.fails($q$select public.announcement_save(null, 'Hello families', 'A message for every family.', 'family_contacts', false, false)$q$, 'it must go by email, the app, or both'); -- refused
-- Sam saves a draft and keeps its id as a1 (psql commands cannot carry a comment on the same line).
select public.announcement_save(null, '2027 cancellation policy', 'From 1 January 2027 the cancellation policy changes.', 'family_contacts', true, true) as a1 \gset
select tests.eq((select count(*) from public.announcement_audience('family_contacts') x where x.account_id = :'court' and x.first_name = 'Courtney' and x.email = 'courtney@example.com' and x.families = 'Test family'), 1::bigint, 'the preview lists Courtney with her first name, email and family'); -- listed
select tests.eq((select count(*) from public.announcement_audience('family_contacts') x where x.account_id = :'court' and x.contact_type = 'Bill payer, Parent'), 1::bigint, 'Courtney is listed once, as parent and bill payer'); -- once, both reasons
select tests.eq((select count(*) from public.announcement_audience('family_contacts') x where x.account_id = :'extra'), 1::bigint, 'an extra payer is included'); -- included
select tests.eq((select count(*) from public.announcement_audience('family_contacts') x where x.account_id = :'lou'), 0::bigint, 'a learner''s own login is not included'); -- left out
select tests.eq((select count(*) from public.announcement_audience('payers') x where x.account_id in (:'court', :'extra')), 2::bigint, 'the payers audience has the bill payer and the extra payer'); -- both payers
select tests.eq((select count(*) from public.audit_log where action = 'export_family_contacts'), 0::bigint, 'looking at the preview is not recorded as a download'); -- not logged
-- Keeps the number of people in the preview as n_all.
select count(*) as n_all from public.announcement_audience('family_contacts') \gset
select tests.eq((select count(*) from public.announcement_audience('family_contacts', true)), :n_all::bigint, 'the download has the same people as the preview'); -- same list
reset role; -- back to the database itself
select tests.eq((select count(*) from public.audit_log where action = 'export_family_contacts' and actor_id = :'sam'), 1::bigint, 'the download is recorded in the audit log with who did it'); -- logged

-- 4. Sending needs the preview's number, and happens once.
select tests.claims(:'sam', 'aal2'); -- Sam with two-step sign-in
set role authenticated; -- acts as a signed-in person
select tests.fails(format($q$select public.announcement_send(%L, %s)$q$, :'a1', :n_all + 1), 'sending stops when the number differs from the preview'); -- refused
select tests.eq(public.announcement_send(:'a1', :n_all)::bigint, :n_all::bigint, 'sending goes to everyone in the preview'); -- sent
select tests.fails(format($q$select public.announcement_send(%L, %s)$q$, :'a1', :n_all), 'an announcement cannot be sent twice'); -- refused
select tests.fails(format($q$select public.announcement_save(%L, 'Changed', 'Changed after sending it.', 'family_contacts', true, true)$q$, :'a1'), 'a sent announcement cannot be changed'); -- refused
select tests.fails(format($q$select public.announcement_delete(%L)$q$, :'a1'), 'a sent announcement cannot be deleted'); -- refused
select tests.eq((select count(*) from public.announcement_recipients where announcement_id = :'a1'), :n_all::bigint, 'admins can see who it was sent to'); -- visible to admins
-- Sam saves a second draft (app notice only) and keeps its id as a2.
select public.announcement_save(null, 'A draft to delete', 'This draft will be deleted.', 'payers', false, true) as a2 \gset
select public.announcement_delete(:'a2'); -- a draft can be deleted
select tests.eq((select count(*) from public.announcements where id = :'a2'), 0::bigint, 'a draft is deleted'); -- gone
reset role; -- back to the database itself
select tests.eq((select count(*) from public.announcement_recipients where announcement_id = :'a1' and account_id = :'lou'), 0::bigint, 'the learner''s own login did not receive it'); -- not sent
select tests.eq((select count(*) from public.announcement_recipients where announcement_id = :'a1' and account_id = :'court' and email_due_at is not null), 1::bigint, 'Courtney''s email is queued'); -- queued

-- 5. Each person sees only their own notices.
select tests.claims(:'court', 'aal1'); -- signs in as Courtney
set role authenticated; -- acts as a signed-in person
select tests.eq((select count(*) from public.announcements where id = :'a1'), 1::bigint, 'Courtney can read the announcement she received'); -- visible
select tests.eq((select count(*) from public.announcement_recipients), 1::bigint, 'Courtney sees only her own recipient row'); -- only hers
select public.announcement_mark_read(:'a1'); -- she marks it as read
select tests.eq((select count(*) from public.announcement_recipients where read_at is not null), 1::bigint, 'Courtney can mark it as read'); -- read
reset role; -- back to the database itself
select tests.claims(:'lou', 'aal1'); -- signs in as Lou (the learner)
set role authenticated; -- acts as a signed-in person
select tests.eq((select count(*) from public.announcements), 0::bigint, 'a learner who did not receive it cannot read it'); -- hidden
select public.announcement_mark_read(:'a1'); -- tries to mark it read (nothing to mark)
reset role; -- back to the database itself
select tests.eq((select count(*) from public.announcement_recipients where announcement_id = :'a1' and account_id = :'extra' and read_at is null), 1::bigint, 'one person cannot mark it read for another'); -- Eli's still unread

-- 6. Emails: only the server collects them; each greets the person by name.
select tests.claims(:'sam', 'aal2'); -- Sam with two-step sign-in
set role authenticated; -- acts as a signed-in person
select tests.fails($q$select * from public.announcement_emails_claim(10)$q$, 'signed-in people cannot collect emails to send'); -- refused
reset role; -- back to the database itself
select tests.claims(null); -- the database itself (as the email sender would be)
update public.announcement_recipients set email_due_at = now() - interval '1 minute' where announcement_id = :'a1'; -- makes every email due now (whatever the time of day)
select tests.eq(private.announcement_emails_waiting()::int::bigint, 1::bigint, 'the email sender is told emails are waiting'); -- waiting
select tests.eq(private.emails_waiting()::int::bigint, 1::bigint, 'the shared email check includes announcements'); -- included
create temp table claimed as select * from public.announcement_emails_claim(100); -- collects them
select tests.eq((select count(*) from claimed where email = 'courtney@example.com' and first_name = 'Courtney' and subject = '2027 cancellation policy' and footer like '%ABN 61 247 841 912%'), 1::bigint, 'Courtney''s email greets her by first name and names CLG and its ABN'); -- right email
select tests.eq((select count(*) from public.announcement_emails_claim(100)), 0::bigint, 'an email is never collected twice'); -- once only
select public.announcement_emails_release(array(select id from claimed)); -- the sender puts them back (as if Resend failed)
select tests.eq((select count(*) from public.announcement_emails_claim(100)), (select count(*) from claimed), 'failed emails are tried again'); -- retried
update public.announcement_recipients set emailed_at = null, email_id = null, email_due_at = now() - interval '8 days' where announcement_id = :'a1' and account_id = :'extra'; -- makes Eli's email more than a week late
select tests.eq((select count(*) from public.announcement_emails_claim(100)), 0::bigint, 'an email more than a week late is not sent'); -- dropped

-- 7. Quiet hours (Carla, 29 Dec 2026): off unless the person turns them on.
-- With them off, a 10:30pm email is not held; with them on, it waits until 5am.
select tests.eq((select count(*) from (select private.outside_quiet_hours_for(:'court', ((current_date) + time '22:30') at time zone 'Australia/Adelaide') as t) q where (q.t at time zone 'Australia/Adelaide')::time = time '22:30'), 1::bigint, 'with quiet hours off, a 10:30pm email is not held'); -- not held
insert into public.notice_settings (account_id, quiet_on) values (:'court', true) on conflict (account_id) do update set quiet_on = true; -- Courtney turns quiet hours on (suggested 10pm to 5am)
select tests.eq((select count(*) from (select private.outside_quiet_hours_for(:'court', ((current_date) + time '22:30') at time zone 'Australia/Adelaide') as t) q where (q.t at time zone 'Australia/Adelaide')::time = time '05:00'), 1::bigint, 'with quiet hours on, an email due at 10:30pm waits until 5am'); -- held
delete from public.notice_settings where account_id = :'court'; -- puts Courtney back to the default (off)

-- 8. Pop-ups: no details, and only for unread notices shown in the app.
insert into public.push_subscriptions (account_id, endpoint, p256dh, auth_secret) values (:'extra', 'https://push.example.com/eli', repeat('k', 87), repeat('a', 22)); -- Eli has pop-ups turned on
update public.announcement_recipients set created_at = ((current_date - 1) + time '11:00') at time zone 'Australia/Adelaide' where announcement_id = :'a1'; -- sent at 11am yesterday
select tests.eq((select count(*) from private.push_due(((current_date - 1) + time '12:00') at time zone 'Australia/Adelaide') d where d.source = 'announcement' and d.account_id = :'extra' and d.body not like '%cancellation%'), 1::bigint, 'Eli gets a pop-up with no details'); -- one pop-up, no details
update public.announcement_recipients set read_at = now() where announcement_id = :'a1' and account_id = :'extra'; -- Eli reads it in the app
select tests.eq((select count(*) from private.push_due(((current_date - 1) + time '12:00') at time zone 'Australia/Adelaide') d where d.source = 'announcement'), 0::bigint, 'a notice already read does not pop up'); -- skipped

-- Undoes everything above.
rollback;
-- Prints that every check in this file passed.
\echo '  family announcements: all checks passed'
