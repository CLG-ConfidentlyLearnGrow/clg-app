-- Enquiries follow families into the app (Carla, 30 Dec 2026): an enquiry
-- connects by itself when a family confirms the same email, its learners
-- connect to the children with the same first names, learner notes move onto
-- the children's records, only front-desk admins and the child's current
-- tutors (for "tutors" notes) can read them, admins can disconnect and
-- connect by hand, a profile made with no enquiry is added to the follow-up
-- list with a notice, and every new family gets one welcome email 5 minutes
-- after confirming. Reuses people from access_rules.test.sql: owner (...a0),
-- tutor T1 (...11), tutor T2 (...12), parent P1 (...01) and Cara One; and the
-- support admin (...7c1) and finance admin (...7c2) from staff_levels.test.sql.
-- Everything is rolled back.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- Runs the change again (checks it can run twice).
\ir ../migrations/20261230970100_enquiries_follow_profiles_and_learner_notes.sql
-- Runs the approved welcome email wording again too (it replaces the pick-up, so it comes after).
\ir ../migrations/20261230995100_welcome_email_wording.sql

-- Makes sure the two staff_levels.test.sql admins are at the levels this test needs (later tests may change them).
insert into public.account_roles (account_id, role) values ('00000000-0000-0000-0000-0000000007c1', 'admin'), ('00000000-0000-0000-0000-0000000007c2', 'admin') on conflict do nothing; -- both hold the admin role
insert into public.admin_profiles (account_id, level) values ('00000000-0000-0000-0000-0000000007c1', 'support'), ('00000000-0000-0000-0000-0000000007c2', 'finance') -- one Support admin, one Finance admin
on conflict (account_id) do update set level = excluded.level; -- (resets them if a later test changed them)

-- An enquiry from a parent with two children, Mia and Leo.
set role service_role; -- as the app's server
select public.tutoring_enquiry_submit('{"enquirer":"parent","first_name":"Robin","last_name":"Family","email":"Robin.Family@example.com","phone":"0400 111 222","state":"SA","suburb":"Nairne","learners":[{"first_name":"Mia","year_level":"Year 5","subjects":["maths"],"goals":"More confidence with fractions."},{"first_name":"Leo","year_level":"Year 9","subjects":["english"],"goals":"Lift English from a C to a B."}],"start_when":"asap","interested_in":"home_education","declared":true,"marketing_ok":false,"privacy_version":"2026-12-30"}'::jsonb, null) as enq \gset
reset role; -- back to the test user

-- Notes on the enquiry, before the family has a profile.
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- acting as the owner
set role authenticated; -- as a signed-in person
select public.learner_note_add(null, :'enq', 0::smallint, 'tutors', 'Mia loves drawing. Use pictures for fractions.') as mia_note \gset
select public.learner_note_add(null, :'enq', 1::smallint, 'admins', 'Mum prefers a call after 3pm.') as leo_note \gset
select tests.fails(format($$select public.learner_note_add(null, %L, 2::smallint, 'admins', 'x')$$, :'enq'), 'note about a learner the enquiry does not have'); -- checks the learner must be on the enquiry
select tests.fails(format($$select public.learner_note_add(null, %L, 0::smallint, 'family', 'x')$$, :'enq'), 'note seen by a group that is not offered'); -- checks the two choices
select tests.fails(format($$select public.learner_note_add(null, %L, 0::smallint, 'admins', '   ')$$, :'enq'), 'empty note'); -- checks a note needs words
select public.tutoring_enquiry_save(:'enq', 'contacted'); -- the owner calls them and marks it contacted
reset role; -- back to the test user
select tests.eq((select count(*) from public.learner_notes where enquiry_id = :'enq' and student_id is null), 2::bigint, 'notes sit on the enquiry before a profile exists'); -- checks where the notes are

select tests.claims('00000000-0000-0000-0000-0000000007c1', 'aal2'); -- acting as the Support admin
set role authenticated; -- as a signed-in person
select public.learner_note_add(null, :'enq', 0::smallint, 'admins', 'Support admin note.'); -- Support admins can add notes to enquiries too
reset role; -- back to the test user
select tests.claims('00000000-0000-0000-0000-0000000007c2', 'aal2'); -- acting as the Finance admin
set role authenticated; -- as a signed-in person
select tests.fails(format($$select public.learner_note_add(null, %L, 0::smallint, 'admins', 'x')$$, :'enq'), 'finance admin adds an enquiry note'); -- checks Finance admins cannot
select tests.eq((select count(*) from public.learner_notes), 0::bigint, 'finance admin reads no learner notes'); -- checks Finance admins see none
reset role; -- back to the test user

-- The family signs up with the same email. Nothing connects until the email is confirmed.
insert into auth.users (id, email, raw_user_meta_data) values ('00000000-0000-0000-0000-00000000e001', 'robin.family@example.com', '{"signup_as":"parent","full_name":"Robin Family"}'); -- signs up (not confirmed yet)
select tests.eq((select count(*) from public.tutoring_enquiries where id = :'enq' and account_id is null and status = 'contacted'), 1::bigint, 'not connected before the email is confirmed'); -- checks nothing connected yet
select tests.eq((select count(*) from public.welcome_emails where account_id = '00000000-0000-0000-0000-00000000e001'), 0::bigint, 'no welcome email before the email is confirmed'); -- checks no welcome email yet
update auth.users set email_confirmed_at = now() where id = '00000000-0000-0000-0000-00000000e001'; -- confirms the email
select tests.eq((select count(*) from public.tutoring_enquiries where id = :'enq' and account_id = '00000000-0000-0000-0000-00000000e001' and status = 'joined' and linked_by is null and contacted_at is not null), 1::bigint, 'enquiry connects by itself and shows Has a profile, keeping the contacted time'); -- checks the automatic status
select tests.eq((select count(*) from public.profile_follow_ups where account_id = '00000000-0000-0000-0000-00000000e001'), 0::bigint, 'no separate follow-up when an enquiry connected'); -- checks there is one place to follow up
select tests.eq((select count(*) from public.welcome_emails where account_id = '00000000-0000-0000-0000-00000000e001' and due_at > now() + interval '4 minutes'), 1::bigint, 'welcome email waits about 5 minutes'); -- checks the 5-minute wait

-- The family adds both children: the learners connect by first name, and their notes move across.
select tests.claims('00000000-0000-0000-0000-00000000e001'); -- acting as the new parent
set role authenticated; -- as a signed-in person
select public.add_my_child('Mia Family', '2016-03-01', 'SA', 'Year 5', 'Nairne Primary', '[{"subject": "Mathematics"}]') as mia \gset
select public.add_my_child('Leo Family', '2012-03-01', 'SA', 'Year 9', 'Mount Barker High', '[{"subject": "English"}]') as leo \gset
select tests.eq((select count(*) from public.learner_notes), 0::bigint, 'the family cannot read learner notes'); -- checks families never see the notes
reset role; -- back to the test user
select tests.eq((select count(*) from public.tutoring_enquiry_learners where enquiry_id = :'enq' and ((learner_index = 0 and student_id = :'mia') or (learner_index = 1 and student_id = :'leo'))), 2::bigint, 'each learner connects to the child with the same first name'); -- checks the learner connections
select tests.eq((select count(*) from public.learner_notes where from_enquiry_id = :'enq' and enquiry_id is null and student_id is not null), 3::bigint, 'the notes moved onto the children'); -- checks the notes moved

-- Stages for the enquiry list (both children need a tutor so far).
select tests.claims('00000000-0000-0000-0000-0000000007c1', 'aal2'); -- acting as the Support admin
set role authenticated; -- as a signed-in person
select tests.eq((select count(*) from public.tutoring_enquiry_stages(array[:'enq'::uuid]) where stage = 'needs_tutor'), 1::bigint, 'stage follows matching: needs a tutor'); -- checks the stage
select tests.eq((select jsonb_array_length(public.tutoring_enquiry_profile(:'enq') -> 'students'))::bigint, 2::bigint, 'enquiry page lists the profile children'); -- checks the details
select tests.eq((select count(*) from public.learner_notes where student_id in (:'mia', :'leo')), 3::bigint, 'front-desk admin reads the moved notes'); -- checks Support admins see them
reset role; -- back to the test user
select tests.claims('00000000-0000-0000-0000-0000000007c2', 'aal2'); -- acting as the Finance admin
set role authenticated; -- as a signed-in person
select tests.fails(format($$select public.tutoring_enquiry_stages(array[%L::uuid])$$, :'enq'), 'finance admin reads enquiry stages'); -- checks Finance admins cannot
reset role; -- back to the test user

-- Tutors: T1 is matched with Mia; T2 is not.
set local session_replication_role = replica; -- skips the matching checks for this one setup row (they have their own tests)
insert into public.tutor_assignments (tutor_id, student_id, subject) values ('00000000-0000-0000-0000-000000000011', :'mia', 'Mathematics'); -- matches T1 with Mia
set local session_replication_role = origin; -- turns the checks back on
select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- acting as tutor T1
set role authenticated; -- as a signed-in person
select tests.eq((select count(*) from public.learner_notes where student_id = :'mia'), 1::bigint, 'matched tutor reads only the tutors note'); -- checks T1 sees the tutors note and not the admins-only note
select tests.eq((select count(*) from public.learner_notes where student_id = :'leo'), 0::bigint, 'tutor reads nothing about a child they do not tutor'); -- checks T1 sees nothing about Leo
select public.learner_note_add(:'mia', null, null, 'tutors', 'Goal set: fractions to a B by Term 2.') as tutor_note \gset
select tests.fails(format($$select public.learner_note_add(%L, null, null, 'admins', 'x')$$, :'mia'), 'tutor adds an admins-only note'); -- checks tutors add only tutors notes
select tests.fails(format($$select public.learner_note_add(%L, null, null, 'tutors', 'x')$$, :'leo'), 'tutor adds a note for a child they do not tutor'); -- checks tutors add notes only for their own students
select tests.fails(format($$select public.learner_note_remove(%L)$$, :'mia_note'), 'tutor removes an admin note'); -- checks tutors remove only their own notes
select public.learner_note_remove(:'tutor_note'); -- T1 removes their own note
select public.learner_note_add(:'mia', null, null, 'tutors', 'Goal set: fractions to a B by Term 2.') as tutor_note \gset
select tests.fails(format($$select public.tutoring_enquiry_profile(%L)$$, :'enq'), 'tutor reads enquiry details'); -- checks tutors cannot see enquiries
reset role; -- back to the test user
select tests.claims('00000000-0000-0000-0000-000000000012', 'aal2'); -- acting as tutor T2
set role authenticated; -- as a signed-in person
select tests.eq((select count(*) from public.learner_notes), 0::bigint, 'unmatched tutor reads no learner notes'); -- checks T2 sees none
reset role; -- back to the test user

-- Admins disconnect and connect by hand.
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- acting as the owner
set role authenticated; -- as a signed-in person
select tests.fails(format($$select public.tutoring_enquiry_save(%L, 'contacted')$$, :'enq'), 'back to contacted while connected'); -- checks a connected enquiry cannot go back by hand
select public.tutoring_enquiry_disconnect(:'enq'); -- disconnects it
reset role; -- back to the test user
select tests.eq((select count(*) from public.tutoring_enquiries where id = :'enq' and account_id is null and auto_link_off and status = 'contacted'), 1::bigint, 'disconnect goes back to contacted and stops connecting by itself'); -- checks the disconnect
select tests.eq((select count(*) from public.learner_notes where enquiry_id = :'enq' and student_id is null), 3::bigint, 'enquiry notes go back onto the enquiry'); -- checks the enquiry notes moved back
select tests.eq((select count(*) from public.learner_notes where student_id = :'mia' and from_enquiry_id is null), 1::bigint, 'notes written on the profile stay on the profile'); -- checks the tutor note stayed
select tests.eq((select count(*) from public.tutoring_enquiry_learners where enquiry_id = :'enq'), 0::bigint, 'learner connections cleared'); -- checks the learner connections went
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- acting as the owner again
set role authenticated; -- as a signed-in person
select tests.fails(format($$select public.tutoring_enquiry_connect(%L, 'nobody@example.com')$$, :'enq'), 'connect to an email with no profile'); -- checks the email must be a confirmed profile
select tests.fails(format($$select public.tutoring_enquiry_connect(%L, 'owner@clg.example')$$, :'enq'), 'connect to a staff account'); -- checks staff-only accounts are not offered
select public.tutoring_enquiry_connect(:'enq', 'ROBIN.FAMILY@example.com'); -- connects by hand (any letter case)
select tests.fails(format($$select public.tutoring_enquiry_connect_learner(%L, 0::smallint, (select id from public.students where full_name = 'Cara One'))$$, :'enq'), 'connect a learner to another family''s child'); -- checks only the profile's children can be chosen
select public.tutoring_enquiry_connect_learner(:'enq', 1::smallint, null); -- disconnects Leo by hand
reset role; -- back to the test user
select tests.eq((select count(*) from public.tutoring_enquiries where id = :'enq' and status = 'joined' and linked_by = '00000000-0000-0000-0000-0000000000a0' and not auto_link_off), 1::bigint, 'connected by hand, with who did it'); -- checks the manual connection
select tests.eq((select count(*) from public.tutoring_enquiry_learners where enquiry_id = :'enq'), 1::bigint, 'only Mia stays connected'); -- checks the learner disconnect
select tests.eq((select count(*) from public.learner_notes where from_enquiry_id = :'enq' and learner_index = 1 and enquiry_id = :'enq' and student_id is null), 1::bigint, 'Leo''s note went back onto the enquiry'); -- checks the note followed

-- A profile made with no enquiry joins the follow-up list, with a notice and a welcome email.
delete from public.session_notices where title = 'New family profile'; -- starts with no such notices (so the count below is exact)
insert into auth.users (id, email, raw_user_meta_data, email_confirmed_at) values ('00000000-0000-0000-0000-00000000e002', 'solo.parent@example.com', '{"signup_as":"parent","full_name":"Sol Parent"}', now()); -- signs up and confirms
select tests.eq((select count(*) from public.profile_follow_ups where account_id = '00000000-0000-0000-0000-00000000e002' and status = 'new'), 1::bigint, 'profile with no enquiry is added to the follow-up list'); -- checks the follow-up
select tests.eq((select case when count(*) > 0 then 1 else 0 end from public.session_notices where account_id = '00000000-0000-0000-0000-0000000000a0' and title = 'New family profile')::bigint, 1::bigint, 'the owner is told'); -- checks the owner's notice
select tests.eq((select count(*) from public.session_notices where title = 'New family profile' and body like '%Sol%'), 0::bigint, 'the notice has no names in it'); -- checks no names go in notices
select tests.claims('00000000-0000-0000-0000-0000000007c1', 'aal2'); -- acting as the Support admin
set role authenticated; -- as a signed-in person
select tests.eq((select count(*) from public.profile_follow_ups_list(array['new']) where full_name = 'Sol Parent'), 1::bigint, 'support admin sees the new profile in the list'); -- checks the list
select tests.eq(((public.profile_follow_up_detail('00000000-0000-0000-0000-00000000e002') ->> 'email') = 'solo.parent@example.com')::int::bigint, 1::bigint, 'support admin sees the contact email'); -- checks the details
select public.profile_follow_up_save('00000000-0000-0000-0000-00000000e002', 'contacted'); -- marks it contacted
select tests.fails($$select public.profile_follow_up_save('00000000-0000-0000-0000-00000000e002', 'joined')$$, 'follow-up status not on the list'); -- checks the statuses
reset role; -- back to the test user
select tests.eq((select count(*) from public.profile_follow_ups where account_id = '00000000-0000-0000-0000-00000000e002' and status = 'contacted' and contacted_at is not null), 1::bigint, 'follow-up marked contacted'); -- checks the save
select tests.claims('00000000-0000-0000-0000-0000000007c2', 'aal2'); -- acting as the Finance admin
set role authenticated; -- as a signed-in person
select tests.eq((select count(*) from public.profile_follow_ups), 0::bigint, 'finance admin sees no follow-ups'); -- checks Finance admins see none
select tests.fails($$select public.profile_follow_ups_list(array['new'])$$, 'finance admin lists follow-ups'); -- checks Finance admins cannot list them
reset role; -- back to the test user

-- Welcome emails: sent once, after the wait, and without the contact promise when CLG already called.
set role service_role; -- as the email sender
select tests.eq((select count(*) from public.welcome_emails_collect(50) where email in ('robin.family@example.com', 'solo.parent@example.com')), 0::bigint, 'nothing sent before the 5 minutes are up'); -- checks the wait
reset role; -- back to the test user
update public.welcome_emails set due_at = now() - interval '1 minute' where account_id in ('00000000-0000-0000-0000-00000000e001', '00000000-0000-0000-0000-00000000e002'); -- pretends the 5 minutes have passed
set role service_role; -- as the email sender
create temp table sent_welcome as select * from public.welcome_emails_collect(50) where email in ('robin.family@example.com', 'solo.parent@example.com'); -- collects the due emails
reset role; -- back to the test user
select tests.eq((select count(*) from sent_welcome), 2::bigint, 'two welcome emails sent'); -- checks both went
select tests.eq((select count(*) from sent_welcome where email = 'robin.family@example.com' and subject = 'Welcome to CLG Tutoring' and first_name = 'Robin' and greeting = 'Hello Robin,' and body not like '%two business days%' and body like '%(please note you are not guaranteed these days and times)%' and button = 'Open my profile'), 1::bigint, 'already contacted family gets no contact promise'); -- checks the contact line is left out
select tests.eq((select count(*) from sent_welcome where email = 'solo.parent@example.com' and body like '%within two business days%' and footer like 'CLG Tutoring. ABN 61 247 841 912.%'), 1::bigint, 'new family gets the contact promise'); -- checks the contact line is there
set role service_role; -- as the email sender
select tests.eq((select count(*) from public.welcome_emails_collect(50) where email in ('robin.family@example.com', 'solo.parent@example.com')), 0::bigint, 'each welcome email is sent once'); -- checks no repeat
reset role; -- back to the test user
select tests.fails($$set local role authenticated; select public.welcome_emails_collect(50)$$, 'signed-in person collects welcome emails'); -- checks only the server can
reset role; -- back to the test user (in case the line above changed it)

-- Concerning words in learner notes are checked like other notes.
select tests.eq((select count(*) from pg_trigger where tgrelid = 'public.learner_notes'::regclass and tgname = 'watch_words_scan')::bigint, 1::bigint, 'learner notes are checked for concerning words'); -- checks the check is on

-- The nightly tidy-up keeps learner notes on profiles when an enquiry goes.
update public.tutoring_enquiries set updated_at = now() - interval '13 months' where id = :'enq'; -- pretends the enquiry has not changed for 13 months
update public.profile_follow_ups set updated_at = now() - interval '13 months' where account_id = '00000000-0000-0000-0000-00000000e002'; -- and the contacted follow-up too
update public.welcome_emails set due_at = now() - interval '31 days' where account_id = '00000000-0000-0000-0000-00000000e002'; -- and one welcome email record
select private.tutoring_enquiries_tidy(); -- runs the tidy-up
select tests.eq((select count(*) from public.tutoring_enquiries where id = :'enq'), 0::bigint, 'old enquiry deleted'); -- checks the enquiry went
select tests.eq((select count(*) from public.learner_notes where student_id = :'mia'), 3::bigint, 'notes on the profile stay after the enquiry is deleted'); -- checks Mia's notes stayed
select tests.eq((select count(*) from public.learner_notes where from_enquiry_id = :'enq' and student_id is null), 0::bigint, 'notes still on the enquiry go with it'); -- checks Leo's enquiry note went
select tests.eq((select count(*) from public.profile_follow_ups where account_id = '00000000-0000-0000-0000-00000000e002'), 0::bigint, 'old followed-up profile removed from the list'); -- checks the follow-up went
select tests.eq((select count(*) from public.welcome_emails where account_id = '00000000-0000-0000-0000-00000000e002'), 0::bigint, 'old welcome email record removed'); -- checks the record went

-- Throws away everything this test did.
rollback;
-- Says the test passed.
\echo '  enquiry profiles and learner notes: all checks passed'
