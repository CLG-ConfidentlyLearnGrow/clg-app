-- Tutoring enquiries (with Carla's 30 Dec 2026 form changes): only the app's server can save an enquiry (so the
-- public form's spam checks cannot be skipped), each learner is checked,
-- spam limits work, only front-desk admins (owner, Operations, Support,
-- with two-step login) see and update enquiries, owner and Operations
-- admins get a notice with no names in it, and the nightly tidy-up deletes
-- old enquiries and clears scrambled addresses. Reuses people from
-- access_rules.test.sql: owner (...a0), operations admin (...b0), tutor T1
-- (...11), parent (...01); and the support admin (...7c1) and finance admin
-- (...7c2) from staff_levels.test.sql. Everything is rolled back.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- Runs the tutoring enquiries database change again (checks it can run twice).
\ir ../migrations/20261212400100_tutoring_enquiries.sql
-- Runs the 30 Dec 2026 form changes again too (they replace the save function, so they always come after).
\ir ../migrations/20261230400100_interest_form_changes.sql
-- Runs the plain "Tutoring" choice change again too (30 Dec 2026).
\ir ../migrations/20261230950100_interest_tutoring_choice.sql

-- Makes sure the two staff_levels.test.sql admins are at the levels this test needs (later tests may change them).
insert into public.account_roles (account_id, role) values ('00000000-0000-0000-0000-0000000007c1', 'admin'), ('00000000-0000-0000-0000-0000000007c2', 'admin') on conflict do nothing; -- both hold the admin role
insert into public.admin_profiles (account_id, level) values ('00000000-0000-0000-0000-0000000007c1', 'support'), ('00000000-0000-0000-0000-0000000007c2', 'finance') -- Dee is Support, the other is Finance
on conflict (account_id) do update set level = excluded.level; -- (resets them if a later test changed them)

-- A complete, valid enquiry from a parent with two children, kept in a psql variable for reuse below.
\set enq '{"enquirer":"parent","first_name":"Jo","last_name":"Parent","email":"Jo.Parent@example.com","phone":"0400 000 000","state":"SA","suburb":"Mount Barker","learners":[{"first_name":"Mia","year_level":"Year 5","subjects":["maths"],"other_subjects":"","goals":"More confidence with times tables.","extra":"not kept"},{"first_name":"Leo","year_level":"Year 9","subjects":["maths","english"],"other_subjects":"","goals":"Lift English from a C to a B."}],"start_when":"next_term","interested_in":"tutoring","preferred_times":"Weekdays after 4pm","message":"","heard_from":"referral","referred_by":"Sam Friend","source":"Facebook","declared":true,"marketing_ok":false,"privacy_version":"2026-12-12"}'
-- A scrambled internet address for the spam limits (64 hex characters).
\set ip 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'

-- ---------------------------------------------------------------------------
-- Only the app's server can save an enquiry.
-- ---------------------------------------------------------------------------
set role anon; -- as someone not signed in, using the public key
select tests.fails(format($$select public.tutoring_enquiry_submit(%L, %L)$$, :'enq', :'ip'), 'public key saves an enquiry'); -- checks this is refused (spam checks cannot be skipped)
select tests.fails($$select count(*) from public.tutoring_enquiries$$, 'public key reads enquiries'); -- checks enquiries cannot be read without signing in
reset role; -- back to the test user (access rules off)
select tests.claims('00000000-0000-0000-0000-000000000001'); -- acting as a parent
set role authenticated; -- as a signed-in person
select tests.fails(format($$select public.tutoring_enquiry_submit(%L, %L)$$, :'enq', :'ip'), 'signed-in person saves an enquiry directly'); -- checks this is refused too
select tests.fails($$insert into public.tutoring_enquiries (enquirer, first_name, last_name, email, phone, state, suburb, learners, delivery, start_when, interested_in, declared, privacy_version) values ('parent', 'A', 'B', 'a@example.com', '0400000000', 'SA', 'X', '[{}]', 'online', 'asap', 'weekly', true, 'x')$$, 'signed-in person writes the table'); -- checks the table cannot be written directly
reset role; -- back to the test user

-- The server saves enquiries.
delete from public.session_notices where title = 'New tutoring enquiry'; -- starts with no enquiry notices (so the count below is exact)
set role service_role; -- as the app's server
-- Saves the first enquiry, keeping its id as enq1.
select public.tutoring_enquiry_submit(:'enq', :'ip') as enq1 \gset
reset role; -- back to the test user
select tests.eq((select count(*) from public.tutoring_enquiries where email = 'jo.parent@example.com' and source = 'facebook' and jsonb_array_length(learners) = 2), 1::bigint, 'enquiry saved with the email and source in lower case and two learners'); -- checks it saved
select tests.eq((select count(*) from public.tutoring_enquiries where id = :'enq1' and learners -> 0 ? 'extra'), 0::bigint, 'only the expected learner details are kept'); -- checks extra answers are dropped
select tests.eq((select count(*) from public.tutoring_enquiries where id = :'enq1' and learners -> 1 ->> 'other_subjects' is null and referred_by = 'Sam Friend'), 1::bigint, 'a blank answer is kept as nothing, and the referrer is kept'); -- checks blanks are tidied and the referral name saved
select tests.eq((select case when count(*) > 0 then 1 else 0 end from public.session_notices where account_id = '00000000-0000-0000-0000-0000000000a0' and title = 'New tutoring enquiry')::bigint, 1::bigint, 'the owner is told'); -- checks the owner's notice
select tests.eq((select count(*) from public.session_notices where title = 'New tutoring enquiry' and (body like '%Jo%' or body like '%Mia%')), 0::bigint, 'the notice has no names in it'); -- checks no names go in notices

set role service_role; -- as the app's server again
select tests.fails(format($$select public.tutoring_enquiry_submit(%L, %L)$$, jsonb_set(:'enq'::jsonb, '{declared}', 'false'), :'ip'), 'declaration not ticked'); -- checks the declaration is needed
select tests.fails(format($$select public.tutoring_enquiry_submit(%L, %L)$$, jsonb_set(:'enq'::jsonb, '{learners}', '[]'), :'ip'), 'no learners'); -- checks at least one learner
select tests.fails(format($$select public.tutoring_enquiry_submit(%L, %L)$$, jsonb_set(:'enq'::jsonb, '{learners}', '[{"first_name":"A","year_level":"Year 1","subjects":["maths"],"goals":"g"},{"first_name":"B","year_level":"Year 1","subjects":["maths"],"goals":"g"},{"first_name":"C","year_level":"Year 1","subjects":["maths"],"goals":"g"},{"first_name":"D","year_level":"Year 1","subjects":["maths"],"goals":"g"},{"first_name":"E","year_level":"Year 1","subjects":["maths"],"goals":"g"}]'), :'ip'), 'five learners'); -- checks at most four learners
select tests.fails(format($$select public.tutoring_enquiry_submit(%L, %L)$$, jsonb_set(:'enq'::jsonb, '{learners,0,year_level}', '"Year 13"'), :'ip'), 'unknown year level'); -- checks the year level list
select tests.fails(format($$select public.tutoring_enquiry_submit(%L, %L)$$, jsonb_set(:'enq'::jsonb, '{learners,0,subjects}', '[]'), :'ip'), 'no subjects'); -- checks at least one subject
select tests.fails(format($$select public.tutoring_enquiry_submit(%L, %L)$$, jsonb_set(:'enq'::jsonb, '{learners,0,subjects}', '["chess"]'), :'ip'), 'subject not on the list'); -- checks only listed subjects
select tests.fails(format($$select public.tutoring_enquiry_submit(%L, %L)$$, jsonb_set(:'enq'::jsonb, '{learners,0,first_name}', '""'), :'ip'), 'learner with no first name'); -- checks a first name is needed
select tests.fails(format($$select public.tutoring_enquiry_submit(%L, %L)$$, jsonb_set(:'enq'::jsonb, '{enquirer}', '"learner"'), :'ip'), 'learner writing for two learners'); -- checks a learner writes only for themselves
select tests.fails(format($$select public.tutoring_enquiry_submit(%L, %L)$$, jsonb_set(:'enq'::jsonb, '{interested_in}', '"not_sure"'), :'ip'), 'interest no longer offered'); -- checks the new list of choices
select tests.fails(format($$select public.tutoring_enquiry_submit(%L, %L)$$, jsonb_set(:'enq'::jsonb, '{interested_in}', '"weekly"'), :'ip'), 'payment method choice no longer offered'); -- checks "Tutoring" replaced paid per week and per term
select tests.fails(format($$select public.tutoring_enquiry_submit(%L, %L)$$, jsonb_set(:'enq'::jsonb, '{start_when}', '"term_1"'), :'ip'), 'old Term 1 start choice'); -- checks "next term" replaced "Term 1"
select tests.fails(format($$select public.tutoring_enquiry_submit(%L, %L)$$, jsonb_set(:'enq'::jsonb, '{heard_from}', '"a friend"'), :'ip'), 'how they heard not on the list'); -- checks the drop-down list
select tests.fails(format($$select public.tutoring_enquiry_submit(%L, %L)$$, jsonb_set(:'enq'::jsonb, '{referred_by}', '""'), :'ip'), 'referral with no name'); -- checks a referral needs the person's name
select tests.fails(format($$select public.tutoring_enquiry_submit(%L, %L)$$, jsonb_set(:'enq'::jsonb, '{learners,0,goals}', '""'), :'ip'), 'learner with no educational goal'); -- checks the goal is required
select tests.fails(format($$select public.tutoring_enquiry_submit(%L, %L)$$, jsonb_set(:'enq'::jsonb, '{learners,0,subjects}', '["other"]'), :'ip'), 'Something else with no subject typed'); -- checks the other subject is required
select tests.fails(format($$select public.tutoring_enquiry_submit(%L, %L)$$, jsonb_set(:'enq'::jsonb, '{source}', '"bad source!"'), :'ip'), 'source with odd characters'); -- checks the source is a short tag
select public.tutoring_enquiry_submit(jsonb_set(jsonb_set(jsonb_set(:'enq'::jsonb, '{heard_from}', '"instagram"'), '{enquirer}', '"learner"'), '{learners}', '[{"first_name":"Sam","year_level":"University or TAFE","subjects":["engineering","other"],"other_subjects":"Statistics","goals":"Pass second-year engineering maths."}]'), :'ip'); -- a learner writing for themselves (the second from this connection)
select public.tutoring_enquiry_submit(jsonb_set(:'enq'::jsonb, '{email}', '"two@example.com"'), :'ip'); -- a third from this connection
select tests.fails(format($$select public.tutoring_enquiry_submit(%L, %L)$$, :'enq', :'ip'), 'fourth enquiry from one connection in a day'); -- checks the daily limit per connection
select public.tutoring_enquiry_submit(:'enq', repeat('b', 64)); -- a different connection is fine
reset role; -- back to the test user
select tests.eq((select count(*) from public.tutoring_enquiries), 4::bigint, 'four enquiries saved'); -- checks the count
select tests.eq((select count(*) from public.tutoring_enquiries where heard_from = 'instagram' and referred_by is null and learners -> 0 ->> 'other_subjects' = 'Statistics'), 1::bigint, 'referrer name only kept for a referral; other subject kept'); -- checks a stray referrer name is dropped

-- ---------------------------------------------------------------------------
-- Who can see and update enquiries.
-- ---------------------------------------------------------------------------
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- acting as the owner
set role authenticated; -- as a signed-in person
select tests.eq((select count(*) from public.tutoring_enquiries), 4::bigint, 'owner sees enquiries'); -- checks the owner sees them
reset role; -- back to the test user

select tests.claims('00000000-0000-0000-0000-0000000000b0', 'aal2'); -- acting as the operations admin
set role authenticated; -- as a signed-in person
select tests.eq((select count(*) from public.tutoring_enquiries), 4::bigint, 'operations admin sees enquiries'); -- checks Operations admins see them
reset role; -- back to the test user

-- Runs the 30 Dec 2026 profile connections and learner notes change again (it replaces the save function, so it comes after the files above).
\ir ../migrations/20261230970100_enquiries_follow_profiles_and_learner_notes.sql

select tests.claims('00000000-0000-0000-0000-0000000007c1', 'aal2'); -- acting as the support admin
set role authenticated; -- as a signed-in person
select tests.eq((select count(*) from public.tutoring_enquiries), 4::bigint, 'support admin sees enquiries'); -- checks Support admins (front desk) see them
select public.tutoring_enquiry_save(:'enq1', 'contacted'); -- marks it contacted
reset role; -- back to the test user
select tests.eq((select count(*) from public.tutoring_enquiries where id = :'enq1' and status = 'contacted' and contacted_at is not null and reviewed_by = '00000000-0000-0000-0000-0000000007c1'), 1::bigint, 'contacted saved with when and who'); -- checks the save

select tests.claims('00000000-0000-0000-0000-0000000007c1', 'aal1'); -- the same admin without two-step login
set role authenticated; -- as a signed-in person
select tests.eq((select count(*) from public.tutoring_enquiries), 0::bigint, 'admin without two-step login sees nothing'); -- checks two-step login is needed
select tests.fails(format($$select public.tutoring_enquiry_save(%L, 'closed')$$, :'enq1'), 'admin without two-step login updates'); -- checks they cannot update
reset role; -- back to the test user

select tests.claims('00000000-0000-0000-0000-0000000007c2', 'aal2'); -- acting as the finance admin
set role authenticated; -- as a signed-in person
select tests.eq((select count(*) from public.tutoring_enquiries), 0::bigint, 'finance admin sees nothing'); -- checks Finance admins do not see enquiries
select tests.fails(format($$select public.tutoring_enquiry_save(%L, 'closed')$$, :'enq1'), 'finance admin updates'); -- checks they cannot update
reset role; -- back to the test user

select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- acting as tutor T1
set role authenticated; -- as a signed-in person
select tests.eq((select count(*) from public.tutoring_enquiries), 0::bigint, 'tutor sees nothing'); -- checks tutors cannot see enquiries
select tests.fails(format($$select public.tutoring_enquiry_save(%L, 'closed')$$, :'enq1'), 'tutor updates'); -- checks tutors cannot update
reset role; -- back to the test user

select tests.claims('00000000-0000-0000-0000-000000000001'); -- acting as a parent
set role authenticated; -- as a signed-in person
select tests.eq((select count(*) from public.tutoring_enquiries), 0::bigint, 'parent sees nothing'); -- checks parents cannot see enquiries
reset role; -- back to the test user

-- Status rules.
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- acting as the owner
set role authenticated; -- as a signed-in person
select tests.fails(format($$select public.tutoring_enquiry_save(%L, 'won')$$, :'enq1'), 'status not on the list'); -- checks only listed statuses
select tests.fails($$select public.tutoring_enquiry_save('00000000-0000-0000-0000-000000000999', 'closed')$$, 'enquiry that does not exist'); -- checks a missing enquiry is reported
select tests.fails(format($$select public.tutoring_enquiry_save(%L, 'joined')$$, :'enq1'), 'has a profile chosen by hand with no profile connected'); -- checks "Has a profile" only comes from connecting a profile
select public.tutoring_enquiry_save(:'enq1', 'closed'); -- marks it closed
reset role; -- back to the test user
select tests.eq((select count(*) from public.tutoring_enquiries where id = :'enq1' and status = 'closed' and contacted_at is not null), 1::bigint, 'closed keeps the first contacted time'); -- checks the save

-- ---------------------------------------------------------------------------
-- The nightly tidy-up.
-- ---------------------------------------------------------------------------
select tests.fails($$set local role authenticated; select private.tutoring_enquiries_tidy()$$, 'signed-in person runs the tidy-up'); -- checks only the database runs it
reset role; -- back to the test user (in case the line above changed it)
update public.tutoring_enquiries set created_at = now() - interval '40 days' where email = 'two@example.com'; -- pretends one was sent 40 days ago
update public.tutoring_enquiries set updated_at = now() - interval '13 months' where id = :'enq1'; -- pretends one has not changed for 13 months
select private.tutoring_enquiries_tidy(); -- runs the tidy-up
select tests.eq((select count(*) from public.tutoring_enquiries where id = :'enq1'), 0::bigint, 'enquiry untouched for 12 months deleted'); -- checks the old one went
select tests.eq((select count(*) from public.tutoring_enquiries where email = 'two@example.com' and ip_hash is null), 1::bigint, 'old scrambled address cleared, enquiry kept'); -- checks the address was cleared
select tests.eq((select count(*) from public.tutoring_enquiries where ip_hash is not null), 2::bigint, 'recent scrambled addresses kept'); -- checks recent ones stay

-- Throws away everything this test did.
rollback;
-- Says the test passed.
\echo '  tutoring enquiries: all checks passed'
