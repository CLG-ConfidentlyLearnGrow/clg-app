-- Summary: tests the 27 December 2026 file that loads Carla's review changes
-- into the stored Child Safe Policy, Staff Code of Conduct and tutor contract
-- drafts. It checks the new wording is in and still not approved, the deputy
-- is named by title only, old live wording is replaced while a page is not
-- approved, an approved page is never changed, a published contract and a
-- signed contract are never changed, and running it again changes nothing.
-- Everything is undone at the end.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
begin; -- Starts a change that is undone at the end, so nothing is left behind.

-- 1. Both pages hold the 27 December wording, still as drafts.
select tests.eq((select count(*) from public.employment_contract_documents where key = 'child_safe_policy' and body like '%which stands for Confidently Learn and Grow%' and body like '%now and in the future%' and body like '%updated · 2_ December 2026%' and approved_at is null), 1, 'the Child Safe Policy holds the 27 December wording, as a draft'); -- Checks: policy updated.
select tests.eq((select count(*) from public.employment_contract_documents where key = 'code_of_conduct' and body like '%tell the Deputy Child Safety Officer instead%' and approved_at is null), 1, 'the Code of Conduct holds the 27 December wording, as a draft'); -- Checks: code updated.

-- 2. The deputy is named by title only, and the removed words are gone.
select tests.eq((select count(*) from public.employment_contract_documents where key in ('child_safe_policy', 'code_of_conduct') and (body like '%Emma%' or body like '%Lauren%' or body like '%(including NAPLAN%' or body like '%write session summaries%' or body like '%now and in future%')), 0, 'no deputy name, NAPLAN scope note or session summaries duty'); -- Checks: Carla's 27 December removals.
select tests.eq((select count(*) from public.employment_contract_templates where status = 'draft' and contract_type in ('tutor_casual', 'tutor_permanent') and body like '%Emma%'), 0, 'no contract draft names the deputy'); -- Checks: contract drafts fixed.
select tests.eq((select count(*) from public.employment_contract_templates where status = 'draft' and contract_type = 'tutor_permanent' and body like '%Concerns about Carla go to the Deputy Child Safety Officer.%'), 1, 'the part-time draft names the deputy by title'); -- Checks: part-time fixed.

-- 3. Old wording that is not approved is replaced, as on the live app.
update public.employment_contract_documents set body = 'Old live wording that mentions Lauren and the director.', approved_at = null where key = 'child_safe_policy'; -- Puts back old, unapproved wording.
\ir ../migrations/20261227720100_child_safe_wording_27_dec.sql
select tests.eq((select count(*) from public.employment_contract_documents where key = 'child_safe_policy' and body like '%which stands for Confidently Learn and Grow%'), 1, 'old unapproved wording is replaced'); -- Checks: the live problem is fixed.

-- 4. Running it again changes nothing.
create temporary table before_run as select key, body, updated_at from public.employment_contract_documents where key in ('child_safe_policy', 'code_of_conduct'); -- Notes the pages as they are now.
\ir ../migrations/20261227720100_child_safe_wording_27_dec.sql
select tests.eq((select count(*) from public.employment_contract_documents d join before_run b on b.key = d.key where d.body = b.body and d.updated_at = b.updated_at), 2, 'running it again leaves both pages untouched'); -- Checks: nothing rewritten.
select tests.eq((select count(*) from public.employment_contract_templates where contract_type = 'tutor_permanent' and status = 'draft'), 1, 'running it again adds no second draft'); -- Checks: still one draft.

-- 5. A page the owner has approved is never changed.
update public.employment_contract_documents set body = 'The owner''s approved policy', approved_at = now() where key = 'child_safe_policy'; -- The owner approves other wording.
\ir ../migrations/20261227720100_child_safe_wording_27_dec.sql
select tests.eq((select count(*) from public.employment_contract_documents where key = 'child_safe_policy' and body = 'The owner''s approved policy' and approved_at is not null), 1, 'an approved page is left as it is'); -- Checks: not overwritten.

-- 6. A published contract is never edited; a fixed draft is made from it instead.
delete from public.employment_contract_templates where contract_type = 'tutor_casual' and status = 'draft'; -- Takes away the casual draft.
insert into public.employment_contract_templates (contract_type, version, title, body, status) values ('tutor_casual', 90, 'Casual test', 'Concerns about Carla go to Emma, the deputy Child Safety Officer.', 'published'); -- Adds a published casual contract that names the deputy.
\ir ../migrations/20261227720100_child_safe_wording_27_dec.sql
select tests.eq((select count(*) from public.employment_contract_templates where contract_type = 'tutor_casual' and status = 'published' and body like '%go to Emma%'), 1, 'the published contract is left exactly as it is'); -- Checks: published untouched.
select tests.eq((select count(*) from public.employment_contract_templates where contract_type = 'tutor_casual' and status = 'draft' and version = 91 and body = 'Concerns about Carla go to the Deputy Child Safety Officer.'), 1, 'a new fixed draft is made for the owner to publish'); -- Checks: new draft.

-- 7. A contract already signed keeps its own wording, word for word.
insert into public.employment_contracts (staff_name, staff_email, contract_type, template_version, employment, title, body, body_sha256, statements, status, sent_by_name, signed_at, signed_name) values ('Test Tutor', 'tutor@example.com', 'tutor_casual', 90, 'casual', 'Casual test', 'Concerns about Carla go to Emma, the deputy Child Safety Officer.', encode(sha256(convert_to('Concerns about Carla go to Emma, the deputy Child Safety Officer.', 'UTF8')), 'hex'), array['child_safe_policy'], 'signed', 'Test Admin', now(), 'Test Tutor'); -- Adds a signed contract that names the deputy.
\ir ../migrations/20261227720100_child_safe_wording_27_dec.sql
select tests.eq((select count(*) from public.employment_contracts where staff_email = 'tutor@example.com' and body like '%go to Emma%' and body_sha256 = encode(sha256(convert_to(body, 'UTF8')), 'hex')), 1, 'the signed contract is left exactly as it is'); -- Checks: signed contracts untouched.

rollback; -- Undoes everything this test changed.
\echo '  child safe wording (27 Dec review): all checks passed'
