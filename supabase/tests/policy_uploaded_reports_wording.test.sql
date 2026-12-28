-- Summary: tests the 28 December 2026 file that changes "Uploaded work and
-- NAPLAN reports" to "Uploaded work and reports" in the stored Child Safe
-- Policy, only while the policy is not approved. Everything is undone at the
-- end.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
begin; -- Starts a change that is undone at the end, so nothing is left behind.

-- 1. The draft policy has the new words and not the old ones.
select tests.eq((select count(*) from public.employment_contract_documents where key = 'child_safe_policy' and body like '%Uploaded work and reports are seen%' and body not like '%NAPLAN%' and approved_at is null), 1, 'the draft policy says uploaded work and reports'); -- Checks: wording changed.

-- 2. An approved policy is never changed.
update public.employment_contract_documents set body = 'Uploaded work and NAPLAN reports are seen by the family.', approved_at = now() where key = 'child_safe_policy'; -- The owner approves wording with the old words.
\ir ../migrations/20261228720100_policy_uploaded_reports_wording.sql
select tests.eq((select count(*) from public.employment_contract_documents where key = 'child_safe_policy' and body like '%NAPLAN reports%' and approved_at is not null), 1, 'an approved policy is left as it is'); -- Checks: not changed.

-- 3. Unapproved old words are changed, and a second run changes nothing more.
update public.employment_contract_documents set approved_at = null where key = 'child_safe_policy'; -- Unticks Approved.
\ir ../migrations/20261228720100_policy_uploaded_reports_wording.sql
\ir ../migrations/20261228720100_policy_uploaded_reports_wording.sql
select tests.eq((select count(*) from public.employment_contract_documents where key = 'child_safe_policy' and body = 'Uploaded work and reports are seen by the family.'), 1, 'unapproved old words are changed once'); -- Checks: changed, safe to rerun.

rollback; -- Undoes everything this test changed.
\echo '  policy uploaded reports wording: all checks passed'
