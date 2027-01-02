-- Summary: tests that a Finance admin can do staff pay (test FI4, 2 Jan 2027,
-- 20270102500100_finance_sees_staff_for_pay.sql), and that the new access
-- stays narrow: Finance sees tutor and admin roles, staff emails and the
-- "pay rate not entered" list, but no family or student roles, no family
-- emails and no phone numbers. Families and tutors get none of it.
-- Reuses access_rules.test.sql people: owner (...a0), operations admin
-- (...b0, made Finance here), parent P1 (...01) and tutor T1 (...11).
-- Everything is rolled back.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- Runs the database change (an older billing file re-run by another test can reset the list, so this puts it back).
\ir ../migrations/20270102500100_finance_sees_staff_for_pay.sql
-- Runs it a second time, to check it can run twice.
\ir ../migrations/20270102500100_finance_sees_staff_for_pay.sql

select tests.claims(null); -- acts as the database itself while setting up
update public.admin_profiles set level = 'finance' where account_id = '00000000-0000-0000-0000-0000000000b0'; -- makes admin ...b0 a Finance admin (rolled back at the end)
delete from public.billing_staff_pay where account_id = '00000000-0000-0000-0000-000000000011'; -- tutor T1 has no pay rate (rolled back at the end)
select s.id as kid from public.students s where s.full_name = 'Cara One' \gset
-- (keeps child Cara's id as kid)
insert into public.sessions (student_id, tutor_id, subject, level_kind, delivery, starts_at, ends_at, status) -- a finished session:
values (:'kid', '00000000-0000-0000-0000-000000000011', 'Mathematics', 'school', 'online', -- for Cara with tutor T1, online,
        date_trunc('hour', now()) - interval '3 days', date_trunc('hour', now()) - interval '3 days' + interval '1 hour', 'completed'); -- three days ago, one hour, done

-- What the full list holds, worked out with full access, to compare against.
select count(*) as staff_roles from public.account_roles where role in ('tutor', 'admin') \gset
-- (how many tutor and admin role rows there are)
select count(distinct account_id) as staff_people from public.account_roles where role in ('tutor', 'admin') \gset
-- (how many people hold a tutor or admin role)
select tests.eq(((select count(*) from public.account_roles where role not in ('tutor', 'admin')) > 0)::int, 1, 'set-up: there are family or student roles to hide'); -- the set-up has non-staff roles

-- ---------------------------------------------------------------------------
-- Finance admin
-- ---------------------------------------------------------------------------
select tests.claims('00000000-0000-0000-0000-0000000000b0', 'aal2'); -- signs in as the Finance admin with two-step sign-in
set role authenticated; -- acts as a signed-in person, so the access rules apply
select tests.eq((select count(*) from public.account_roles where role in ('tutor', 'admin')), :staff_roles, 'finance sees every tutor and admin role'); -- the Pay rates list can show everyone
select tests.eq((select count(*) from public.account_roles where role not in ('tutor', 'admin')), 0, 'finance sees no family or student roles'); -- nothing it does not need
select tests.eq((select count(*) from public.billing_staff_emails()), :staff_people, 'finance gets every staff email'); -- for matching to Xero
select tests.eq((select count(*) from public.billing_staff_emails() where account_id = '00000000-0000-0000-0000-000000000001'), 0, 'finance gets no family email'); -- parent P1 is left out
select tests.eq((select count(*) from public.account_private), 1, 'finance still reads only its own contact details directly'); -- no phone numbers or family details
select tests.eq((select count(*) from public.billing_pay_problems where account_id = '00000000-0000-0000-0000-000000000011'), 1, 'finance sees the missing pay rate'); -- the list works for Finance
select tests.eq((select count(*) from public.sessions), 0, 'finance still cannot read sessions'); -- children's session details stay closed
reset role; -- back to the database itself

-- ---------------------------------------------------------------------------
-- Owner (unchanged)
-- ---------------------------------------------------------------------------
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- signs in as the owner with two-step sign-in
set role authenticated; -- acts as a signed-in person
select tests.eq((select count(*) from public.billing_staff_emails()), :staff_people, 'owner gets every staff email'); -- the owner still can
select tests.eq((select count(*) from public.billing_pay_problems where account_id = '00000000-0000-0000-0000-000000000011'), 1, 'owner sees the missing pay rate'); -- the owner still can
reset role; -- back to the database itself

-- ---------------------------------------------------------------------------
-- Family and tutor get none of it
-- ---------------------------------------------------------------------------
select tests.claims('00000000-0000-0000-0000-000000000001', 'aal2'); -- signs in as parent P1
set role authenticated; -- acts as a signed-in person
select tests.eq((select count(*) from public.billing_staff_emails()), 0, 'a family gets no staff emails'); -- nothing
select tests.eq((select count(*) from public.billing_pay_problems), 0, 'a family does not see the pay problems list'); -- nothing
select tests.eq((select count(*) from public.account_roles where account_id <> '00000000-0000-0000-0000-000000000001'), 0, 'a family sees no one else''s roles'); -- only their own
reset role; -- back to the database itself

select tests.claims('00000000-0000-0000-0000-000000000011', 'aal2'); -- signs in as tutor T1
set role authenticated; -- acts as a signed-in person
select tests.eq((select count(*) from public.billing_staff_emails()), 0, 'a tutor gets no staff emails'); -- nothing
select tests.eq((select count(*) from public.billing_pay_problems), 0, 'a tutor does not see the pay problems list'); -- nothing
select tests.eq((select count(*) from public.account_roles where account_id <> '00000000-0000-0000-0000-000000000011'), 0, 'a tutor sees no one else''s roles'); -- only their own
reset role; -- back to the database itself

-- Undoes everything above.
rollback;
