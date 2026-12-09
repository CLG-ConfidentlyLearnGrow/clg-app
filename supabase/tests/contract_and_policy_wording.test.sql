-- Summary: tests the 9 Dec 2026 file that puts the part-time and full-time
-- contract into the app as a draft template, and the Child Safe Policy and
-- Staff Code of Conduct into their policy pages as drafts (Carla, 9 Dec
-- 2026). It checks nothing is published or approved by the file, that the
-- old private links are gone, that running it again changes nothing, and
-- that the owner's own wording is never overwritten. Everything is undone
-- at the end.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
begin; -- Starts a change that is undone at the end, so nothing is left behind.

-- 1. The contract draft holds the version 1 wording, and nothing is published.
select tests.eq((select count(*) from public.employment_contract_templates where contract_type = 'tutor_permanent' and status = 'draft' and body like '%| 1 | 18 November 2026 |%' and body like '%## Schedule C: agreed weekly pattern%'), 1, 'the part-time and full-time draft holds the version 1 wording'); -- Checks: loaded.
select tests.eq((select count(*) from public.employment_contract_templates where contract_type = 'tutor_permanent' and status = 'published' and body like '%18 November 2026%'), 0, 'the contract is not published by the file'); -- Checks: the owner still publishes.
select tests.eq((select count(*) from public.employment_contract_templates where status = 'draft' and (body like '%WJfZfxVdnXjNj7hHAdWquS%' or body like '%KdNCmEibUVrk4VjR7PfrN7%' or body like '%****%')), 0, 'no private Claude links or broken bold marks in the drafts'); -- Checks: clean.

-- 2. The gaps: with the app's own values, only the gaps an admin types are left.
select tests.eq((select count(*) from public.employment_contract_templates t, private.contract_fill(t.body, '{"tutor_name": "Test Tutor", "tutor_email": "t@example.com", "full_time_or_part_time": "Part-time"}'::jsonb) f where t.contract_type = 'tutor_permanent' and t.status = 'draft' and 'Start date' = any (f.missing) and not ('Tutor name' = any (f.missing))), 1, 'the start date still needs typing and the name fills itself'); -- Checks: the gaps work.

-- 3. Both policies have wording, are not approved, and match Carla's decisions.
select tests.eq((select count(*) from public.employment_contract_documents where key = 'child_safe_policy' and body like '%## 1. Our commitment%' and approved_at is null), 1, 'the Child Safe Policy wording is in, as a draft'); -- Checks: policy loaded.
select tests.eq((select count(*) from public.employment_contract_documents where key = 'code_of_conduct' and body like '%## 10. Agreement%' and approved_at is null), 1, 'the Code of Conduct wording is in, as a draft'); -- Checks: code loaded.
select tests.eq((select count(*) from public.employment_contract_documents where key in ('child_safe_policy', 'code_of_conduct') and (body like '%8pm%' or body like '%police check issued%' or body like '%Open questions%' or body like '%About this draft%' or body like '%Still to decide%')), 0, 'no draft notes, 8pm rule or required police check'); -- Checks: tidy and up to date.

-- 4. Running it again changes nothing.
\ir ../migrations/20261209500100_load_contract_and_policy_wording.sql
select tests.eq((select count(*) from public.employment_contract_templates where contract_type = 'tutor_permanent' and body like '%| 1 | 18 November 2026 |%'), 1, 'running it again adds no second copy'); -- Checks: still one copy.

-- 5. The owner's own wording is never overwritten.
update public.employment_contract_templates set body = 'The owner''s own edits' where contract_type = 'tutor_permanent' and status = 'draft'; -- The owner edits the contract draft.
update public.employment_contract_documents set body = 'The owner''s own policy', approved_at = now() where key = 'child_safe_policy'; -- The owner writes and approves the policy.
\ir ../migrations/20261209500100_load_contract_and_policy_wording.sql
select tests.eq((select count(*) from public.employment_contract_templates where contract_type = 'tutor_permanent' and status = 'draft' and body = 'The owner''s own edits'), 1, 'an edited contract draft is left as it is'); -- Checks: contract not overwritten.
select tests.eq((select count(*) from public.employment_contract_documents where key = 'child_safe_policy' and body = 'The owner''s own policy' and approved_at is not null), 1, 'an approved policy is left as it is'); -- Checks: policy not overwritten.

-- 6. A starter contract draft is replaced.
update public.employment_contract_templates set body = 'Starter. The owner pastes the final wording here before publishing.' where contract_type = 'tutor_permanent' and status = 'draft'; -- Puts the starter wording back.
\ir ../migrations/20261209500100_load_contract_and_policy_wording.sql
select tests.eq((select count(*) from public.employment_contract_templates where contract_type = 'tutor_permanent' and status = 'draft' and body like '%| 1 | 18 November 2026 |%'), 1, 'a starter draft gets the version 1 wording'); -- Checks: replaced.

rollback; -- Undoes everything this test changed.
\echo '  contract and policy wording: all checks passed'
