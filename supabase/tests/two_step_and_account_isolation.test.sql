-- Summary: tests the three privacy fixes from the 27 Dec 2026 check that a
-- family or student login only reaches its own information
-- (20261227600100_account_isolation_fixes.sql):
--   1. families no longer see the "pay rate not entered" list about their
--      child's tutor, while billing admins still do;
--   2. someone who has turned two-step sign-in on gets nothing from the
--      database (tables, functions or files) until they enter their code,
--      and everyone else carries on as before;
--   3. a new password cancels the person's private calendar links.
-- Reuses access_rules.test.sql people: owner (...a0), parent P3 (...03) and
-- tutor T3 (...13). Everything is rolled back.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- Runs the database change again (checks it can run twice).
\ir ../migrations/20261227600100_account_isolation_fixes.sql

select tests.claims(null); -- acts as the database itself while setting up
\set p3 '00000000-0000-0000-0000-000000000003'
-- (parent P3's account id)
\set t3 '00000000-0000-0000-0000-000000000013'
-- (tutor T3's account id)
\set owner '00000000-0000-0000-0000-0000000000a0'
-- (the owner's account id)

-- ---------------------------------------------------------------------------
-- 1. The pay problems list is for billing admins only
-- ---------------------------------------------------------------------------
-- P3's child, kept as kid.
select l.student_id as kid from public.parent_student_links l where l.parent_id = :'p3' limit 1 \gset
delete from public.billing_staff_pay where account_id = :'t3'; -- tutor T3 has no pay rate (rolled back at the end)
insert into public.sessions (student_id, tutor_id, subject, level_kind, delivery, starts_at, ends_at, status) -- a finished session:
values (:'kid', :'t3', 'Mathematics', 'school', 'online', -- for P3's child with tutor T3, online,
        date_trunc('hour', now()) - interval '3 days', date_trunc('hour', now()) - interval '3 days' + interval '1 hour', 'completed'); -- three days ago, one hour, done

select count(*) > 0 as has_problem from public.billing_pay_problems where account_id = :'t3' \gset
-- (whether the list has T3's missing rate when read with full access)
select tests.eq(:'has_problem'::boolean::int, 1, 'set-up: the missing pay rate is on the list'); -- the set-up worked

select tests.claims(:'p3'); -- signs in as parent P3 (password only)
set role authenticated; -- acts as a signed-in person, so access rules apply
select tests.eq((select count(*) from public.billing_pay_problems), 0, 'a family does not see the pay problems list'); -- the fix: nothing shows
reset role; -- back to the database itself

select tests.claims(:'owner', 'aal2'); -- signs in as the owner with two-step sign-in
set role authenticated; -- acts as a signed-in person
select tests.eq((select count(*) > 0 from public.billing_pay_problems where account_id = :'t3')::int, 1, 'the owner still sees the pay problems list'); -- still works for billing admins
reset role; -- back to the database itself

-- ---------------------------------------------------------------------------
-- 2. Two-step sign-in, once turned on, is needed before anything answers
-- ---------------------------------------------------------------------------
-- Without two-step sign-in turned on, a password is enough (as before).
select tests.claims(:'p3'); -- signs in as parent P3 (password only)
set role authenticated; -- acts as a signed-in person
select tests.eq(private.two_step_met()::int, 1, 'no authenticator app yet: a password is enough'); -- allowed
select public.check_two_step(); -- the gate lets the request through (an error would stop the test)
reset role; -- back to the database itself

-- A half-finished set-up does not count as turned on.
select tests.claims(null); -- acts as the database itself
insert into auth.mfa_factors (user_id, status) values (:'p3', 'unverified'); -- P3 started setting up an app but did not finish
select tests.claims(:'p3'); -- signs in as P3 (password only)
set role authenticated; -- acts as a signed-in person
select tests.eq(private.two_step_met()::int, 1, 'a half-finished set-up does not lock the person out'); -- still allowed
reset role; -- back to the database itself

-- Turned on: a password alone gets nothing.
select tests.claims(null); -- acts as the database itself
update auth.mfa_factors set status = 'verified' where user_id = :'p3'; -- P3 finished setting up the app
select tests.claims(:'p3'); -- signs in as P3 with the password only
set role authenticated; -- acts as a signed-in person
select tests.eq(private.two_step_met()::int, 0, 'two-step on, password only: not finished signing in'); -- not allowed yet
select tests.fails($$select public.check_two_step()$$, 'the gate stops every request until the code is entered'); -- the gate refuses
select tests.eq((select count(*) from storage.objects), 0, 'no stored files open before the code is entered'); -- files stay closed too
reset role; -- back to the database itself

-- The gate's refusal carries the hint the app looks for.
select tests.claims(:'p3'); -- P3 with the password only
do $$ -- a short block
declare v_hint text; -- the hint the refusal carries
begin -- starts the block
  perform public.check_two_step(); -- runs the gate (it refuses)
  raise exception 'FAIL: the gate let a password-only request through'; -- reaching here is a failure
exception when insufficient_privilege then -- the expected refusal:
  get stacked diagnostics v_hint = pg_exception_hint; -- reads its hint
  if v_hint is distinct from 'two_step_needed' then -- not the hint the app looks for:
    raise exception 'FAIL: the gate hint was %', v_hint; -- stops with what it was
  end if; -- end of the check
end; -- ends the block
$$; -- end of the block

-- With the code entered, everything works again.
select tests.claims(:'p3', 'aal2'); -- signs in as P3 with the code entered
set role authenticated; -- acts as a signed-in person
select tests.eq(private.two_step_met()::int, 1, 'code entered: signed in fully'); -- allowed
select public.check_two_step(); -- the gate lets the request through
reset role; -- back to the database itself

-- Nobody signed in (public calendar links, sign-in pages) is never stopped.
select tests.claims(null); -- nobody signed in
set role anon; -- acts as someone not signed in
select public.check_two_step(); -- the gate lets the request through
reset role; -- back to the database itself

-- ---------------------------------------------------------------------------
-- 3. A new password cancels private calendar links
-- ---------------------------------------------------------------------------
select tests.claims(:'p3', 'aal2'); -- P3, signed in fully
set role authenticated; -- acts as a signed-in person
select public.reset_family_calendar_link() is not null as made_family \gset
-- (P3 makes a family calendar link)
reset role; -- back to the database itself
select tests.claims(:'t3', 'aal2'); -- tutor T3 with two-step sign-in
set role authenticated; -- acts as a signed-in person
select public.reset_calendar_link() is not null as made_tutor \gset
-- (T3 makes a tutor calendar link)
reset role; -- back to the database itself
select tests.claims(null); -- acts as the database itself
select tests.eq((select count(*) from public.family_calendar_links where account_id = :'p3'), 1, 'set-up: P3 has a family calendar link'); -- the link exists
select tests.eq((select count(*) from public.tutor_calendar_links where tutor_id = :'t3'), 1, 'set-up: T3 has a tutor calendar link'); -- the link exists

update auth.users set last_sign_in_at = now() where id in (:'p3', :'t3'); -- a change that is not a new password
select tests.eq((select count(*) from public.family_calendar_links where account_id = :'p3'), 1, 'other account changes keep the link'); -- link kept

update auth.users set encrypted_password = md5(random()::text) where id in (:'p3', :'t3'); -- both choose a new password
select tests.eq((select count(*) from public.family_calendar_links where account_id = :'p3'), 0, 'a new password cancels the family calendar link'); -- link gone
select tests.eq((select count(*) from public.tutor_calendar_links where tutor_id = :'t3'), 0, 'a new password cancels the tutor calendar link'); -- link gone

-- Puts everything back.
rollback;
-- Prints that every check in this file passed.
\echo '  two-step sign-in and account privacy fixes: all checks passed'
