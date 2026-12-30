-- Summary: tests that the casual 2-hour top-up is always on and that the
-- casual tutor contract draft is published (30 Dec 2026; migration
-- 20261230998100_casual_minimum_always_on.sql). Everything is rolled back.
-- Checks: the top-up is on and starts on by default; a casual draft with
-- the "2 hours each day" wording becomes the version in use, and the old
-- version is retired; running again never publishes a later draft.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Starts a transaction so nothing here is kept.
begin; -- (nothing is kept)
-- Acts as the database itself, to set up.
select tests.claims(null); -- signs out, so the test user acts as the database
-- The top-up starts switched off, as it was before this change.
update public.billing_settings set casual_min_enabled = false; -- off
-- A published casual contract and a casual draft with the daily wording.
delete from public.employment_contract_templates where contract_type = 'tutor_casual' and status in ('draft', 'published'); -- clears any casual draft or version in use (only inside this test)
insert into public.employment_contract_templates (id, contract_type, version, title, body, status) values -- the two versions:
  ('40000000-0000-0000-0000-0000000000e1', 'tutor_casual', 901, 'Casual contract', '2.3 Minimum pay each time you attend.', 'published'), -- the old one in use
  ('40000000-0000-0000-0000-0000000000e2', 'tutor_casual', 902, 'Casual contract', '**2.3 At least 2 hours each day you work.**', 'draft'); -- the new draft

-- Runs the change twice (checks it can run more than once).
\ir ../migrations/20261230998100_casual_minimum_always_on.sql
\ir ../migrations/20261230998100_casual_minimum_always_on.sql

select tests.eq((select count(*) from public.billing_settings where casual_min_enabled), 1::bigint, 'the casual top-up is on'); -- Checks it is on.
select tests.eq((select count(*) from information_schema.columns where table_schema = 'public' and table_name = 'billing_settings' and column_name = 'casual_min_enabled' and column_default = 'true'), 1::bigint, 'new settings start with it on'); -- Checks the default.
select tests.eq((select count(*) from public.employment_contract_templates where id = '40000000-0000-0000-0000-0000000000e2' and status = 'published' and published_at is not null and published_by is not null), 1::bigint, 'the casual draft is now in use, with when and by whom'); -- Checks the draft was published.
select tests.eq((select count(*) from public.employment_contract_templates where id = '40000000-0000-0000-0000-0000000000e1' and status = 'retired'), 1::bigint, 'the old version is retired'); -- Checks the old one.
select tests.eq((select count(*) from public.employment_contract_templates where contract_type = 'tutor_casual' and status = 'published'), 1::bigint, 'only one casual version is in use'); -- Checks only one.

-- A later casual draft (without the daily wording) is never published by running the file again.
insert into public.employment_contract_templates (id, contract_type, version, title, body, status) values ('40000000-0000-0000-0000-0000000000e3', 'tutor_casual', 903, 'Casual contract', 'A later draft the owner is still writing.', 'draft'); -- a newer draft
\ir ../migrations/20261230998100_casual_minimum_always_on.sql
select tests.eq((select count(*) from public.employment_contract_templates where id = '40000000-0000-0000-0000-0000000000e3' and status = 'draft'), 1::bigint, 'a later draft stays a draft'); -- Checks it was left alone.

-- Undoes everything this file did.
rollback; -- (puts everything back)

-- Prints that every check in this file passed.
\echo '  casual top-up always on and casual contract published: all checks passed'
