-- Summary: tests the 27 Dec 2026 change to clause 1.5 of the tutor
-- contracts (the introductory period is always the first 3 months). It
-- checks the drafts hold the new wording, a published contract and a signed
-- contract are never changed, a fixed draft is made from a published one,
-- and running it again changes nothing. Everything is undone at the end.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
begin; -- Starts a change that is undone at the end, so nothing is left behind.

-- 1. No tutor contract draft keeps the old clause.
select tests.eq((select count(*) from public.employment_contract_templates where status = 'draft' and contract_type in ('tutor_casual', 'tutor_permanent') and body like '%your first 30 sessions%'), 0, 'no draft keeps the 30 sessions wording'); -- Checks: drafts fixed.

-- 2. A published contract is never edited; a fixed draft is made from it.
delete from public.employment_contract_templates where contract_type = 'tutor_casual' and status = 'draft'; -- Takes away the casual draft.
insert into public.employment_contract_templates (contract_type, version, title, body, status) values ('tutor_casual', 90, 'Casual test', '1.5 Introductory period: your first 3 months or your first 30 sessions, whichever comes first.', 'published'); -- Adds a published casual contract with the old clause.
\ir ../migrations/20261227800200_contract_introductory_three_months.sql
select tests.eq((select count(*) from public.employment_contract_templates where contract_type = 'tutor_casual' and status = 'published' and body like '%your first 30 sessions%'), 1, 'the published contract is left exactly as it is'); -- Checks: published untouched.
select tests.eq((select count(*) from public.employment_contract_templates where contract_type = 'tutor_casual' and status = 'draft' and version = 91 and body = '1.5 Introductory period: your first 3 months of employment, however many sessions you teach in that time.'), 1, 'a new fixed draft is made for the owner to publish'); -- Checks: new draft.

-- 3. Running it again changes nothing.
\ir ../migrations/20261227800200_contract_introductory_three_months.sql
select tests.eq((select count(*) from public.employment_contract_templates where contract_type = 'tutor_casual' and status = 'draft'), 1, 'running it again adds no second draft'); -- Checks: still one draft.

-- 4. A contract already signed keeps its own wording, word for word.
insert into public.employment_contracts (staff_name, staff_email, contract_type, template_version, employment, title, body, body_sha256, statements, status, sent_by_name, signed_at, signed_name) values ('Test Tutor', 'tutor@example.com', 'tutor_casual', 90, 'casual', 'Casual test', 'your first 3 months or your first 30 sessions, whichever comes first.', encode(sha256(convert_to('your first 3 months or your first 30 sessions, whichever comes first.', 'UTF8')), 'hex'), array['child_safe_policy'], 'signed', 'Test Admin', now(), 'Test Tutor'); -- Adds a signed contract with the old clause.
\ir ../migrations/20261227800200_contract_introductory_three_months.sql
select tests.eq((select count(*) from public.employment_contracts where staff_email = 'tutor@example.com' and body like '%your first 30 sessions%'), 1, 'the signed contract is left exactly as it is'); -- Checks: signed contracts untouched.

rollback; -- Undoes everything this test changed.
