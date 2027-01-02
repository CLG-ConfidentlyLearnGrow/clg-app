-- Summary: tests the fixes in
-- 20270102600100_adelaide_time_and_billing_plan_reads.sql (testing, 2 Jan 2027),
-- section by section. Among them:
-- the database works in Adelaide time, so "today" is Adelaide's date, and
-- admins can read when a family's billing plan was chosen, and subjects
-- written in different ways still match tutors, reports count a learner
-- with no subject as waiting, and an agreed make-up on a holiday is kept.
-- (Named to run after the scheduling tests, whose people and bookings it uses.)
-- Reuses access_rules.test.sql people: owner (...a0) and operations admin
-- (...b0, made Finance here), and parent P2 (...02). Everything is rolled back.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- billing.test.sql re-runs the first billing file, which puts back the
-- original invoice builder; this puts back the live one first, so the
-- changes below are checked against what the live app really runs.
\ir ../migrations/20261125300100_plan_fees_rate_changes_payment_reminders.sql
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

-- ---------------------------------------------------------------------------
-- 5. Make-up sessions on holidays are kept, not silently dropped
-- ---------------------------------------------------------------------------
select tests.claims(null); -- acts as the database itself while setting up
select id as sam from public.students where full_name = 'Sam Three' \gset
-- (keeps Sam's student id as sam; Sam lives in South Australia)
select id as bk from public.bookings limit 1 \gset
-- (keeps any booking's id as bk, to stand in for Sam's weekly booking)
update public.bookings set skip_public_holidays = true where id = :'bk'; -- the booking skips public holidays (rolled back at the end)
select (current_date + 30) as hol \gset
-- (a day a month from now, kept as hol, made a public holiday for this test)
insert into public.public_holidays (state, holiday_on, name) values ('SA', :'hol', 'Test holiday') on conflict (state, holiday_on) do nothing; -- a South Australian public holiday that day
insert into public.sessions (student_id, tutor_id, subject, level_kind, delivery, starts_at, ends_at) values -- a session a few days before, to be made up (outside the booking, so no holiday rule can drop it):
  (:'sam', '00000000-0000-0000-0000-000000000013', 'Makeup Test Maths', 'school', 'online', ((:'hol'::date - 2) + time '10:00') at time zone 'Australia/Adelaide', ((:'hol'::date - 2) + time '11:00') at time zone 'Australia/Adelaide') -- online, 10 to 11 am (it stands in for the cancelled one)
  returning id as gone \gset
-- (keeps the cancelled session's id as gone)
insert into public.sessions (student_id, tutor_id, booking_id, subject, level_kind, delivery, starts_at, ends_at) values -- the booking's own weekly session on the holiday:
  (:'sam', '00000000-0000-0000-0000-000000000013', :'bk', 'Weekly Test Maths', 'school', 'online', (:'hol'::date + time '10:00') at time zone 'Australia/Adelaide', (:'hol'::date + time '11:00') at time zone 'Australia/Adelaide'); -- 10 to 11 am on the holiday
select tests.eq((select count(*) from public.sessions where subject = 'Weekly Test Maths'), 0, 'a weekly session on a skipped holiday is still left out'); -- unchanged rule
insert into public.sessions (student_id, tutor_id, booking_id, subject, level_kind, delivery, starts_at, ends_at, makeup_for) values -- the agreed make-up on the holiday:
  (:'sam', '00000000-0000-0000-0000-000000000013', :'bk', 'Makeup Test Maths', 'school', 'online', (:'hol'::date + time '12:00') at time zone 'Australia/Adelaide', (:'hol'::date + time '13:00') at time zone 'Australia/Adelaide', :'gone'); -- noon to 1 pm on the holiday, making up the cancelled one
select tests.eq((select count(*) from public.sessions where makeup_for = :'gone'), 1, 'an agreed make-up on a public holiday is kept'); -- the finding: it used to vanish
select tests.eq((select count(*) from pg_proc where proname = 'book_makeup' and (length(prosrc) - length(replace(prosrc, 'if v_new is null then', ''))) = length('if v_new is null then')), 1, 'booking a make-up checks the session was made (once, even after two runs)'); -- no silent "booked"
select tests.eq((select count(*) from pg_proc where proname = 'makeup_time_problem' and (length(prosrc) - length(replace(prosrc, 'The library is closed on', ''))) = length('The library is closed on')), 1, 'offering a make-up checks the library is open (once, even after two runs)'); -- closed libraries refused when offered

-- ---------------------------------------------------------------------------
-- 7. Times in database messages are written "3:01am", like the rest of the app
-- ---------------------------------------------------------------------------
select tests.eq((select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname in ('public', 'private') and p.prosrc like '%FMHH12:MI am%'), 0, 'no database message writes a time with a space before am or pm'); -- all changed
select tests.eq((to_char(timestamptz '2027-01-02 16:31:00+00' at time zone 'Australia/Adelaide', 'FMHH12:MIam') = '3:01am')::int, 1, 'the format writes 3:01am'); -- the new format gives the app's usual wording

-- ---------------------------------------------------------------------------
-- 8 to 10. Notices: menu names, reasons and adult learners' blocks
-- ---------------------------------------------------------------------------
select tests.eq((select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname in ('public', 'private') and p.prosrc like '%Schedule >%'), 0, 'no notice points to a Schedule menu (it is called Sessions)'); -- menu names
select tests.eq((select count(*) from pg_proc where proname = 'notice_on_cancel' and prosrc like '%rtrim(new.cancel_reason%'), 1, 'a cancel reason in brackets does not end with ".).'); -- no double full stop
select tests.eq((select count(*) from pg_proc where proname = 'block_match' and prosrc like '%'' has blocked ''%'), 1, 'an adult learner who blocks a tutor is named, not "their family"'); -- adult learner wording

-- ---------------------------------------------------------------------------
-- 11. Adult learners do not need a school
-- ---------------------------------------------------------------------------
select tests.eq((select count(*) from pg_proc where proname = 'add_me_as_learner' and prosrc like '%is distinct from ''Adult learner''%'), 1, 'an adult learner can add their own profile without a school'); -- the change is in place

-- ---------------------------------------------------------------------------
-- 12. No DELETE or UPDATE without WHERE (Supabase refuses them from the app)
-- ---------------------------------------------------------------------------
select tests.eq((select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace, regexp_matches(p.prosrc, '((?:delete from|update)\s+[a-z_.]+\s*(?:set\s+[^;]*)?;)', 'gi') m where n.nspname in ('public', 'private') and m[1] !~* '\mwhere\M'), 0, 'every DELETE and UPDATE in CLG functions has a WHERE, so Supabase runs them'); -- checks every function, so a new one cannot bring the problem back

-- ---------------------------------------------------------------------------
-- 13. Billing admins see each family's students and parents; nobody else does
-- ---------------------------------------------------------------------------
select tests.claims(null); -- acts as the database itself while setting up
update public.admin_profiles set level = 'finance' where account_id = '00000000-0000-0000-0000-0000000000b0'; -- makes admin ...b0 a Finance admin (rolled back at the end)
select count(*) as links from public.parent_student_links l join public.students s on s.id = l.student_id where s.family_id is not null \gset
-- (keeps how many parent links there are, as links, read as the database itself)
select tests.claims('00000000-0000-0000-0000-0000000000b0', 'aal2'); -- signs in as that Finance admin
set role authenticated; -- with the access rules on
select tests.eq((select (count(*) > 0)::int from public.billing_family_people()), 1, 'Finance sees each family''s students and parents for billing'); -- the finding: Finance saw none
select tests.eq((select count(*) from public.billing_family_people() where parent_id is not null), :links, 'Finance sees every parent who can be a bill payer'); -- the Bill payer list is complete
reset role; -- back to the test user
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- signs in as the owner admin
set role authenticated; -- with the access rules on
select tests.eq((select (count(*) > 0)::int from public.billing_family_people()), 1, 'the owner sees each family''s students for billing'); -- the owner gets rows
reset role; -- back to the test user
select tests.claims('00000000-0000-0000-0000-000000000003', 'aal2'); -- signs in as a parent
set role authenticated; -- with the access rules on
select tests.eq((select count(*) from public.billing_family_people()), 0, 'a parent gets nothing from the billing people list'); -- families get nothing
reset role; -- back to the test user
select tests.claims('00000000-0000-0000-0000-000000000013', 'aal2'); -- signs in as a tutor
set role authenticated; -- with the access rules on
select tests.eq((select count(*) from public.billing_family_people()), 0, 'a tutor gets nothing from the billing people list'); -- tutors get nothing
reset role; -- back to the test user
select tests.claims(null); -- signs out

-- ---------------------------------------------------------------------------
-- 14. A late cancellation made before the invoice is built is still billed
-- ---------------------------------------------------------------------------
select tests.claims(null); -- acts as the database itself while setting up
select id as cal, family_id as fam2 from public.students where full_name = 'Cal Two' \gset
-- (keeps Cal's student id as cal and his family id as fam2)
insert into public.billing_accounts (family_id, bill_payer_id, plan) values (:'fam2', '00000000-0000-0000-0000-000000000002', 'monthly') -- monthly billing for Cal's family, paid by parent P2,
on conflict (family_id) do update set bill_payer_id = excluded.bill_payer_id, plan = excluded.plan; -- (or updated if already set up)
select (private.billing_today() + 200) as lday \gset
-- (a day about 200 days away, kept as lday, far from every other test's sessions)
insert into public.sessions (student_id, tutor_id, family_id, subject, level_kind, delivery, starts_at, ends_at) values -- a session cancelled 1 hr before by the family:
  (:'cal', '00000000-0000-0000-0000-000000000011', :'fam2', 'Late Cancel Maths', 'school', 'online', (:'lday'::date + time '09:00') at time zone 'Australia/Adelaide', (:'lday'::date + time '10:00') at time zone 'Australia/Adelaide') -- 9 to 10 am
  returning id as late1 \gset
-- (keeps its id as late1)
insert into public.sessions (student_id, tutor_id, family_id, subject, level_kind, delivery, starts_at, ends_at) values -- a session cancelled 3 days before by the family:
  (:'cal', '00000000-0000-0000-0000-000000000011', :'fam2', 'Early Cancel Maths', 'school', 'online', (:'lday'::date + time '11:00') at time zone 'Australia/Adelaide', (:'lday'::date + time '12:00') at time zone 'Australia/Adelaide') -- 11 am to noon
  returning id as early1 \gset
-- (keeps its id as early1)
update public.sessions set status = 'cancelled', cancelled_by_role = 'family', cancel_reason = 'Test', cancelled_at = starts_at - interval '1 hour' where id = :'late1'; -- cancelled 1 hr before (no credit)
update public.sessions set status = 'cancelled', cancelled_by_role = 'family', cancel_reason = 'Test', cancelled_at = starts_at - interval '3 days' where id = :'early1'; -- cancelled 3 days before (full credit)
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- signs in as the owner admin
set role authenticated; -- with the access rules on
select public.billing_build_invoice(:'fam2', :'lday', :'lday') as linv \gset
-- (builds the invoice for that day, kept as linv)
reset role; -- back to the test user
select tests.eq((select count(*) from public.billing_invoice_lines where session_id = :'late1' and active), 1, 'a session cancelled under 2 hr before is billed, even when the invoice is built afterwards'); -- the finding: it was left off
select tests.eq((select count(*) from public.billing_invoice_lines where session_id = :'early1'), 0, 'a session cancelled more than 24 hr before is still left off'); -- full credit: nothing to bill

-- ---------------------------------------------------------------------------
-- 15. A shared payer must be linked to every child on the invoice
-- ---------------------------------------------------------------------------
select tests.claims(null); -- acts as the database itself while setting up
insert into public.students (family_id, full_name, date_of_birth, state, year_level, school) values (:'fam2', 'Dee Two', current_date - interval '9 years', 'SA', 'Year 4', 'Test School') returning id as dee \gset
-- (adds Cal's sister Dee, kept as dee)
insert into public.parent_student_links (parent_id, student_id) values ('00000000-0000-0000-0000-000000000001', :'cal') on conflict do nothing; -- parent P1 is linked to Cal only
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- signs in as the owner admin
set role authenticated; -- with the access rules on
select tests.fails_with(format($$select public.billing_set_split(%L, '00000000-0000-0000-0000-000000000001', 40)$$, :'fam2'), 'not linked to every child', 'a parent linked to only some of the children cannot share the invoice'); -- the finding: they saw Dee's sessions
reset role; -- back to the test user
insert into public.billing_payers (family_id, account_id, share_percent) values (:'fam2', '00000000-0000-0000-0000-000000000001', 30) on conflict (family_id, account_id) do nothing; -- a share saved before the rule, for P1 (not linked to Dee)
\ir ../migrations/20270102600100_adelaide_time_and_billing_plan_reads.sql
select tests.eq((select count(*) from public.billing_payers where family_id = :'fam2' and account_id = '00000000-0000-0000-0000-000000000001'), 0, 'a share saved before the rule, for someone not linked to every child, is removed'); -- existing shares cleaned up
insert into public.parent_student_links (parent_id, student_id) select '00000000-0000-0000-0000-000000000001', id from public.students where family_id = :'fam2' on conflict do nothing; -- now P1 is linked to every child in the family, Dee included
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- signs in as the owner admin again
set role authenticated; -- with the access rules on
select public.billing_set_split(:'fam2', '00000000-0000-0000-0000-000000000001', 40); -- sharing now works
reset role; -- back to the test user
select tests.eq((select count(*) from public.billing_payers where family_id = :'fam2' and account_id = '00000000-0000-0000-0000-000000000001'), 1, 'a parent linked to every child can share the invoice'); -- allowed
select tests.claims(null); -- signs out

-- Undoes everything above.
rollback;
