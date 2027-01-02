-- Summary: checks that the columns the app saves can be saved by signed-in
-- people (the access rules then decide who). Added 2 Jan 2027 after two
-- saves were refused: Training setup (children_only) and a new family's
-- billing account (pending_plan columns). Also checks that any work a
-- tutor logs for today makes it a working day for training. Everything is
-- rolled back.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin;
-- Runs the change again (checks it can run twice).
\ir ../migrations/20270102100100_training_setup_save_permissions.sql

-- Every column Training setup saves on a module can be changed.
select tests.eq((select count(*) from unnest(array['title', 'summary', 'audience', 'stage', 'required', 'holds_matching', 'counts_toward_certified', 'minutes', 'renew_months', 'status', 'position', 'in_order', 'needed_for', 'practice_task', 'children_only']) c -- the columns the save sends
  where not has_column_privilege('authenticated', 'public.training_modules', c, 'UPDATE')), 0::bigint, 'Training setup can save every module column'); -- none refused
-- The booked plan change columns can be filled in on a new billing account, and changed on an existing one.
-- (billing.test.sql re-runs the first billing file outside a transaction, which resets older grants in the test copy, so only this file's columns are checked here.)
select tests.eq((select count(*) from unnest(array['family_id', 'plan', 'bill_payer_id', 'pending_plan', 'pending_plan_at', 'pending_plan_by']) c -- the columns the save sends
  where not has_column_privilege('authenticated', 'public.billing_accounts', c, 'INSERT')), 0::bigint, 'a new billing account can be saved'); -- none refused
select tests.eq((select count(*) from unnest(array['pending_plan', 'pending_plan_at', 'pending_plan_by']) c -- the columns the save sends
  where not has_column_privilege('authenticated', 'public.billing_accounts', c, 'UPDATE')), 0::bigint, 'an existing billing account can be saved'); -- none refused

-- The owner really can save the tick on a module (with the access rules on).
insert into public.training_modules (id, title, audience, stage, required, minutes, status, position) values ('47000000-0000-0000-0000-000000000001', 'Save test module', 'tutor', 'ongoing', false, 10, 'draft', 990); -- a draft module
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- acting as the owner
set role authenticated; -- as a signed-in person
update public.training_modules set title = 'Save test module', children_only = true where id = '47000000-0000-0000-0000-000000000001'; -- saves it, as Training setup does
reset role; -- back to the database itself
select tests.eq((select children_only::int from public.training_modules where id = '47000000-0000-0000-0000-000000000001'), 1, 'owner saved the tick'); -- checks it saved
-- Quiz answers stay hidden: signed-in people still cannot read them.
select tests.eq((has_column_privilege('authenticated', 'public.training_questions', 'correct_option', 'SELECT'))::int, 0, 'quiz answers stay hidden'); -- checks the answers

-- A casual tutor with no lesson today can train once they log tutoring work for today (not training itself).
insert into public.billing_staff_pay (account_id, employment) values ('00000000-0000-0000-0000-000000000013', 'casual') on conflict (account_id) do update set employment = 'casual'; -- T3 is casual
delete from public.sessions where tutor_id = '00000000-0000-0000-0000-000000000013' and (starts_at at time zone 'Australia/Adelaide')::date = private.training_today(); -- no lesson today
delete from public.training_blocks where account_id = '00000000-0000-0000-0000-000000000013'; -- and no training block (a block today would also allow training)
delete from public.billing_hour_logs where account_id = '00000000-0000-0000-0000-000000000013' and work_date = private.training_today(); -- no work logged today yet
insert into public.billing_hour_logs (account_id, work_date, minutes, note, work_type, source, work_category) values ('00000000-0000-0000-0000-000000000013', private.training_today(), 30, 'Logged training', 'tutoring', 'staff', 'training'); -- only training logged
select tests.claims('00000000-0000-0000-0000-000000000013', 'aal2'); -- acting as tutor T3
set role authenticated; -- as a signed-in person
select tests.eq(public.training_allowed_today()::int, 0, 'logging training alone does not make a working day'); -- not allowed
reset role; -- back to the database itself
insert into public.billing_hour_logs (account_id, work_date, minutes, note, work_type, source, work_category) values ('00000000-0000-0000-0000-000000000013', private.training_today(), 30, 'Made resources', 'tutoring', 'staff', 'materials'); -- tutoring work logged
set role authenticated; -- as a signed-in person
select tests.eq(public.training_allowed_today()::int, 1, 'tutoring work logged makes a working day'); -- allowed
reset role; -- back to the database itself

-- Throws away everything this test did.
rollback;
-- Says this file passed.
\echo '  training setup save permissions: all checks passed'
