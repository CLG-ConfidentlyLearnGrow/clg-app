-- Summary: tests the three fixes in
-- 20270102600100_adelaide_time_and_billing_plan_reads.sql (testing, 2 Jan 2027):
-- the database works in Adelaide time, so "today" is Adelaide's date, and
-- admins can read when a family's billing plan was chosen, and subjects
-- written in different ways still match tutors.
-- Reuses access_rules.test.sql people: owner (...a0) and operations admin
-- (...b0, made Finance here), and parent P2 (...02). Everything is rolled back.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- Runs the database change again (checks it can run twice).
\ir ../migrations/20270102600100_adelaide_time_and_billing_plan_reads.sql

-- ---------------------------------------------------------------------------
-- 1. Adelaide time
-- ---------------------------------------------------------------------------
-- This test started a new connection after the change, so the saved setting applies.
select tests.eq((current_setting('timezone') = 'Australia/Adelaide')::int, 1, 'the database clock is set to Adelaide'); -- the saved setting
select tests.eq((current_date = (now() at time zone 'Australia/Adelaide')::date)::int, 1, 'today is Adelaide''s date'); -- even between midnight and 10:30 am
select tests.eq((now()::date = (now() at time zone 'Australia/Adelaide')::date)::int, 1, 'a time turned into a date gives Adelaide''s date'); -- same for dates worked out from times
select tests.eq((((date '2027-01-03' + time '01:30')::timestamptz) = (timestamptz '2027-01-02 15:00:00+00'))::int, 1, 'a day and time without a zone are read as Adelaide time'); -- 1:30 am in Adelaide in summer is 3 pm UTC the day before

-- ---------------------------------------------------------------------------
-- 2. Reading when a billing plan was chosen
-- ---------------------------------------------------------------------------
select tests.claims(null); -- acts as the database itself while setting up
update public.admin_profiles set level = 'finance' where account_id = '00000000-0000-0000-0000-0000000000b0'; -- makes admin ...b0 a Finance admin (rolled back at the end)
insert into public.billing_accounts (family_id) select f.id from public.families f on conflict (family_id) do nothing; -- every family has a billing record (rolled back at the end)
update public.billing_accounts set plan_chosen_at = now(), plan_chosen_by = '00000000-0000-0000-0000-000000000002'; -- and has chosen a plan (rolled back at the end)

select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- signs in as the owner
set role authenticated; -- acts as a signed-in person, so the access rules apply
select tests.eq((select count(*) > 0 from public.billing_accounts where plan_chosen_at is not null)::int, 1, 'the owner reads when plans were chosen'); -- the Family billing list works
reset role; -- back to the database itself

select tests.claims('00000000-0000-0000-0000-0000000000b0', 'aal2'); -- signs in as the Finance admin
set role authenticated; -- acts as a signed-in person
select tests.eq((select count(*) > 0 from public.billing_accounts where plan_chosen_by is not null)::int, 1, 'finance reads when plans were chosen'); -- the Family billing list works for Finance
reset role; -- back to the database itself

select tests.claims('00000000-0000-0000-0000-000000000002', 'aal2'); -- signs in as parent P2
set role authenticated; -- acts as a signed-in person
select tests.eq((select count(*) >= 0 from public.billing_accounts where plan_chosen_at is not null)::int, 1, 'a family can read its own plan date without an error'); -- the family billing page works too
reset role; -- back to the database itself

-- ---------------------------------------------------------------------------
-- 3. Subjects written in different ways still match
-- ---------------------------------------------------------------------------
select tests.claims(null); -- acts as the database itself while setting up
insert into public.tutor_teaching (tutor_id, subject, from_level, to_level) -- tutor T1 types their subject their own way:
values ('00000000-0000-0000-0000-000000000011', 'Essential Mathematics', 'Year 11', 'Year 12'); -- "Essential Mathematics", Years 11 and 12
select tests.eq(private.tutor_teaches('00000000-0000-0000-0000-000000000011', 'Mathematics: Essential', 'Year 11')::int, 1, 'a tutor matches the same subject written another way'); -- the Gaps finding
select tests.eq(private.tutor_teaches('00000000-0000-0000-0000-000000000011', 'Mathematics: Specialist', 'Year 11')::int, 0, 'a different subject still does not match'); -- no false matches
select tests.eq(private.tutor_teaches('00000000-0000-0000-0000-000000000011', 'Mathematics: Essential', 'Year 9')::int, 0, 'the year levels still count'); -- outside the tutor's range

-- ---------------------------------------------------------------------------
-- 4. Reports: a learner with no subject yet counts as still waiting
-- ---------------------------------------------------------------------------
select tests.eq((pg_get_functiondef('private.report_figures'::regproc) like '%not exists (select 1 from public.student_subjects ss0 where ss0.student_id = s.id) or exists%')::int, 1, 'reports count a learner with no subject as waiting'); -- the change is in place
select tests.eq((private.report_figures((now() - interval '40 days')::date, now()::date) is not null)::int, 1, 'the report figures still run'); -- no error

-- Undoes everything above.
rollback;
