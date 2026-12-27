-- Summary: tests the 24 Dec 2026 file that brings the stored Child Safe
-- Policy, Staff Code of Conduct and tutor contract drafts up to date with
-- Carla's notes of 21 Dec 2026. It checks the new wording is in and still
-- not approved, the old wording is gone, a published contract and a sent
-- contract are never changed, wording the owner typed in the app is never
-- overwritten, and running it again changes nothing. Everything is undone at
-- the end.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
begin; -- Starts a change that is undone at the end, so nothing is left behind.

-- 1. Both policy pages hold the new wording, still as drafts.
select tests.eq((select count(*) from public.employment_contract_documents where key = 'child_safe_policy' and body like '%Deputy Child Safety Officer%' and body like '%CLG Tutoring (CLG%' and approved_at is null), 1, 'the Child Safe Policy holds the new wording, as a draft'); -- Checks: policy updated.
select tests.eq((select count(*) from public.employment_contract_documents where key = 'code_of_conduct' and body like '%Deputy Child Safety Officer%' and body like '%## 10. Agreement%' and approved_at is null), 1, 'the Code of Conduct holds the new wording, as a draft'); -- Checks: code updated.

-- 2. The old wording is gone from both pages.
select tests.eq((select count(*) from public.employment_contract_documents where key in ('child_safe_policy', 'code_of_conduct') and (body like '%Lauren%' or body ~* 'in person' or body like '%Teams team%' or body ~* '(the|a) director|director \(|directors,' or body like '%Confidently Learn Grow%' or body like '%claude.ai/artifact%' or body like '%Open questions%' or body like '%Still to decide%')), 0, 'no old names, Teams team, director, private links or draft lists'); -- Checks: tidy.
select tests.eq((select count(*) from public.employment_contract_documents where key in ('child_safe_policy', 'code_of_conduct') and body ~* '\m(do|does|did|is|are|was|were|can|could|would|should|must|has|have|had|wo)n''t\M'), 0, 'no contractions in either page'); -- Checks: Carla's no-contractions rule.

-- 3. The contract drafts hold the fixes, and the old wording is gone.
select tests.eq((select count(*) from public.employment_contract_templates where status = 'draft' and contract_type in ('tutor_casual', 'tutor_permanent') and (body like '%Director%' or body like '%CLG''s Teams%' or body like '%9pm to 5am%' or body like '%$100%' or body like '%claude.ai/artifact/X9PAk2dXuhFKpcwsPn1cpC%' or body like '%claude.ai/artifact/JFWkbD2CVWMp49UCg8s7Kz%')), 0, 'no contract draft keeps the old wording'); -- Checks: drafts fixed.
select tests.eq((select count(*) from public.employment_contract_templates where status = 'draft' and contract_type = 'tutor_permanent' and body like '%Carla Gore (owner and Child Safety Officer)%' and body like '%worth up to $200%'), 1, 'the part-time draft names the owner and the $200 gift limit'); -- Checks: part-time fixed.

-- 4. Running it again changes nothing.
create temporary table before_run as select key, body, updated_at from public.employment_contract_documents where key in ('child_safe_policy', 'code_of_conduct'); -- Notes the pages as they are now.
\ir ../migrations/20261224720100_child_safe_wording_21_dec.sql
select tests.eq((select count(*) from public.employment_contract_documents d join before_run b on b.key = d.key where d.body = b.body and d.updated_at = b.updated_at), 2, 'running it again leaves both pages untouched'); -- Checks: nothing rewritten.
select tests.eq((select count(*) from public.employment_contract_templates where contract_type = 'tutor_permanent' and status = 'draft'), 1, 'running it again adds no second draft'); -- Checks: still one draft.

-- 5. Wording the owner typed in the app is never overwritten.
update public.employment_contract_documents set body = 'The owner''s own policy', approved_at = now() where key = 'child_safe_policy'; -- The owner writes and approves the policy.
\ir ../migrations/20261224720100_child_safe_wording_21_dec.sql
select tests.eq((select count(*) from public.employment_contract_documents where key = 'child_safe_policy' and body = 'The owner''s own policy' and approved_at is not null), 1, 'the owner''s own policy is left as it is'); -- Checks: not overwritten.

-- 6. A published contract is never edited; a fixed draft is made from it instead.
delete from public.employment_contract_templates where contract_type = 'tutor_casual' and status = 'draft'; -- Takes away the casual draft.
insert into public.employment_contract_templates (contract_type, version, title, body, status) values ('tutor_casual', 90, 'Casual test', 'You report to Carla Gore (Director and Child Safety Officer).', 'published'); -- Adds a published casual contract with old wording (no other casual is published in a fresh database).
\ir ../migrations/20261224720100_child_safe_wording_21_dec.sql
select tests.eq((select count(*) from public.employment_contract_templates where contract_type = 'tutor_casual' and status = 'published' and body like '%(Director and Child Safety Officer)%'), 1, 'the published contract is left exactly as it is'); -- Checks: published untouched.
select tests.eq((select count(*) from public.employment_contract_templates where contract_type = 'tutor_casual' and status = 'draft' and version = 91 and body like '%(owner and Child Safety Officer)%'), 1, 'a new fixed draft is made for the owner to publish'); -- Checks: new draft.

-- 7. A contract already signed keeps its own wording, word for word.
insert into public.employment_contracts (staff_name, staff_email, contract_type, template_version, employment, title, body, body_sha256, statements, status, sent_by_name, signed_at, signed_name) values ('Test Tutor', 'tutor@example.com', 'tutor_casual', 90, 'casual', 'Casual test', 'You report to Carla Gore (Director and Child Safety Officer).', encode(sha256(convert_to('You report to Carla Gore (Director and Child Safety Officer).', 'UTF8')), 'hex'), array['child_safe_policy'], 'signed', 'Test Admin', now(), 'Test Tutor'); -- Adds a signed contract with the old wording.
\ir ../migrations/20261224720100_child_safe_wording_21_dec.sql
select tests.eq((select count(*) from public.employment_contracts where staff_email = 'tutor@example.com' and body = 'You report to Carla Gore (Director and Child Safety Officer).' and body_sha256 = encode(sha256(convert_to(body, 'UTF8')), 'hex')), 1, 'the signed contract is left exactly as it is'); -- Checks: signed contracts untouched.

rollback; -- Undoes everything this test changed.
\echo '  child safe wording (21 Dec notes): all checks passed'
