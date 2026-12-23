-- Summary: tests for the one-off clear-out of every profile except the
-- owner's (private.reset_profiles_except_owner), the kept staff records it
-- makes, who may read them, and the nightly clean-up of old copies.
-- The file name starts with "zz" so it runs last, against every profile,
-- family, session and record the earlier test files made: that checks the
-- clear-out works on a full database. It runs inside a transaction that is
-- undone at the end, so nothing it does stays.
-- Reuses the owner (...a0) and tutor T1 (...11) from access_rules.test.sql.

begin; -- Starts a transaction, so everything below is undone at the end.

select a.full_name as owner_name from public.accounts a where a.id = '00000000-0000-0000-0000-0000000000a0' \gset
-- (Keeps the owner's full name as owner_name, above.)

set session_replication_role = replica; -- Skips the usual checks for the next lines (the owner gets a learner profile directly, without the sign-up form).
insert into public.students (account_id, full_name, date_of_birth, state, year_level, school) -- Gives the owner their own learner profile (an adult learner):
values ('00000000-0000-0000-0000-0000000000a0', :'owner_name', '1990-01-01', 'SA', 'Adult learner', 'Test University') -- born 1990, in SA, an adult learner,
returning id as owner_student \gset
-- (Keeps the owner's learner profile id as owner_student, above.)
insert into public.families (name, created_by) values ('Owner family', '00000000-0000-0000-0000-0000000000a0') returning id as owner_family \gset
-- (Adds a family for the owner and keeps its id as owner_family, above.)
update public.students set family_id = :'owner_family' where id = :'owner_student'; -- Puts the owner's learner profile in that family.
insert into public.account_roles (account_id, role) values -- Gives the owner all four profiles:
  ('00000000-0000-0000-0000-0000000000a0', 'admin'), ('00000000-0000-0000-0000-0000000000a0', 'tutor'), -- admin and tutor,
  ('00000000-0000-0000-0000-0000000000a0', 'parent'), ('00000000-0000-0000-0000-0000000000a0', 'student') -- family and student,
on conflict do nothing; -- (keeping any they already have).
insert into public.billing_staff_pay (account_id, employment, started_on) values ('00000000-0000-0000-0000-000000000011', 'casual', '2026-12-07') -- Gives tutor T1 pay settings (a Fair Work employment record),
on conflict (account_id) do update set started_on = excluded.started_on; -- (or updates the start date if they have some).
set session_replication_role = origin; -- Turns the usual checks back on.

select count(*) as contracts_before from public.employment_contracts \gset
-- (Keeps how many employment contracts there are as contracts_before, above.)
select count(*) as concerns_before from public.safety_concerns \gset
-- (Keeps how many child safety concerns there are as concerns_before, above.)
select count(*) as checks_t1 from public.tutor_checks where tutor_id = '00000000-0000-0000-0000-000000000011' \gset
-- (Keeps how many checks tutor T1 has as checks_t1, above.)

-- ---------------------------------------------------------------------------
-- Who may run it, and the safety stops
-- ---------------------------------------------------------------------------
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- Signs in as the owner with two-step sign-in.
set role authenticated; -- Acts as a signed-in user, the way the app does.
select tests.fails($$select * from private.reset_profiles_except_owner('x')$$, 'the app cannot run the clear-out, even as the owner'); -- Checks: refused from the app.
select tests.fails($$insert into public.kept_staff_records (former_account_id, full_name, reason, records) values (gen_random_uuid(), 'X', 'test', '{}')$$, 'nobody in the app can add kept records'); -- Checks: the app cannot add kept records.
reset role; -- Goes back to the database's own admin user (as in the Supabase SQL editor).

select tests.fails_with($$select * from private.reset_profiles_except_owner('Not The Owner')$$, 'No single owner', 'a wrong name changes nothing'); -- Checks: a name that is not the owner's is refused.
insert into public.retention_holds (account_id, reason) values ('00000000-0000-0000-0000-000000000011', 'Open complaint'); -- Puts a records hold on tutor T1.
select tests.fails_with(format('select * from private.reset_profiles_except_owner(%L)', :'owner_name'), 'have a hold', 'a records hold stops the clear-out'); -- Checks: the hold stops everything.
select tests.eq((select count(*) from public.accounts where id = '00000000-0000-0000-0000-000000000011'), 1, 'nothing changed while a hold is in place'); -- Checks: T1 is still there.
update public.retention_holds set released_at = now() where released_at is null; -- Releases every hold (as Carla would, after checking them).

-- ---------------------------------------------------------------------------
-- The clear-out itself
-- ---------------------------------------------------------------------------
create temporary table reset_result as select * from private.reset_profiles_except_owner(' ' || :'owner_name' || ' '); -- Runs it, with spaces around the name (they are ignored), and keeps what it reports.

select tests.eq((select count(*) from public.accounts), 1, 'only one profile is left'); -- Checks: one login is left,
select tests.eq((select count(*) from public.accounts where id = '00000000-0000-0000-0000-0000000000a0'), 1, 'the one left is the owner'); -- and it is the owner.
select tests.eq((select count(*) from auth.users), 1, 'no other sign-ins are left'); -- Checks: no other sign-in is left either.
select tests.eq((select count(*) from public.account_roles where account_id = '00000000-0000-0000-0000-0000000000a0'), 4, 'the owner keeps all four profiles'); -- Checks: admin, tutor, family and student stay.
select tests.eq((select count(*) from public.students), 1, 'only one student record is left'); -- Checks: one student record is left,
select tests.eq((select count(*) from public.students where id = :'owner_student'), 1, 'it is the owner''s own learner profile'); -- and it is the owner's own.
select tests.eq((select count(*) from public.families), 1, 'only the owner''s family is left'); -- Checks: one family is left,
select tests.eq((select count(*) from public.families where id = :'owner_family'), 1, 'it is the owner''s family'); -- and it is the owner's.
select tests.eq((select count(*) from public.parent_student_links), 0, 'no child is linked to anyone'); -- Checks: no child links are left (no test child).
select tests.eq((select count(*) from public.invitations where accepted_at is null), 0, 'unused invites are gone, so staff can be invited again'); -- Checks: no open invites.
select tests.eq((select count(*) from reset_result), 5, 'the report has five lines'); -- Checks: the report has all five lines.
select tests.eq((select how_many from reset_result where step like 'Staff whose%'), (select count(*) from public.kept_staff_records), 'the report counts the kept staff records'); -- Checks: the kept count matches the kept rows.

-- What the law says to keep stays.
select tests.eq((select count(*) from public.employment_contracts), :'contracts_before', 'signed employment contracts are kept'); -- Checks: every contract is still there,
select tests.eq((select count(*) from public.employment_contracts where staff_name is null), 0, 'each kept contract still names the person'); -- each still naming the person.
select tests.eq((select count(*) from public.safety_concerns), :'concerns_before', 'child safety concerns are kept'); -- Checks: every child safety concern is still there.
select tests.eq((select count(*) from public.kept_staff_records where former_account_id = '00000000-0000-0000-0000-000000000011'), 1, 'tutor T1''s records were kept'); -- Checks: T1 has a kept record,
select tests.eq((select jsonb_array_length(records -> 'tutor_checks') from public.kept_staff_records where former_account_id = '00000000-0000-0000-0000-000000000011'), :'checks_t1', 'with every check they had'); -- with all their checks,
select tests.eq((select jsonb_array_length(records -> 'pay_settings') from public.kept_staff_records where former_account_id = '00000000-0000-0000-0000-000000000011'), 1, 'and their pay settings'); -- and their pay settings.
select tests.eq((select count(*) from public.kept_staff_records where 'tutor' = any(roles) or 'admin' = any(roles)), (select count(*) from public.kept_staff_records), 'kept rows are for staff (or people in safety records)'); -- Checks: every kept row is staff (sanity check on roles listed).
select tests.eq((select count(*) from public.kept_staff_records where keep_until = (current_date + interval '7 years')::date), (select count(*) from public.kept_staff_records), 'kept for 7 years'); -- Checks: each copy is kept for 7 years.
select tests.eq((select count(*) from public.kept_staff_records where former_account_id = '00000000-0000-0000-0000-000000000001'), 0, 'nothing is kept for a family profile'); -- Checks: parent P1 (a family) has no kept copy.

-- ---------------------------------------------------------------------------
-- Who can read the kept records
-- ---------------------------------------------------------------------------
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal1'); -- Signs in as the owner, one-step sign-in.
set role authenticated; -- Acts as a signed-in user.
select tests.eq((select count(*) from public.kept_staff_records), 0, 'owner without two-step sign-in sees none'); -- Checks: nothing without two-step sign-in.
reset role; -- Back to the database's own admin user.
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- Signs in as the owner, two-step sign-in.
set role authenticated; -- Acts as a signed-in user.
select tests.eq((select count(*) from public.kept_staff_records where former_account_id = '00000000-0000-0000-0000-000000000011'), 1, 'owner with two-step sign-in sees them'); -- Checks: the owner sees T1's kept record.
select tests.fails($$delete from public.kept_staff_records$$, 'even the owner cannot delete kept records in the app'); -- Checks: the owner cannot remove them early.
reset role; -- Back to the database's own admin user.
set role anon; -- Acts as someone not signed in.
select tests.eq((select count(*) from public.kept_staff_records), 0, 'someone not signed in sees none'); -- Checks: nothing for people not signed in.
reset role; -- Back to the database's own admin user.

-- ---------------------------------------------------------------------------
-- The nightly clean-up after 7 years
-- ---------------------------------------------------------------------------
update public.kept_staff_records set keep_until = current_date - 1 where former_account_id = '00000000-0000-0000-0000-000000000011'; -- Pretends T1's 7 years ended yesterday.
select tests.eq(private.purge_kept_staff_records(), 1, 'the clean-up removes one copy past its day'); -- Checks: exactly one copy is removed,
select tests.eq((select count(*) from public.kept_staff_records where former_account_id = '00000000-0000-0000-0000-000000000011'), 0, 'and it was T1''s'); -- and it was T1's.

rollback; -- Undoes everything above, so the test leaves the database as it found it.
