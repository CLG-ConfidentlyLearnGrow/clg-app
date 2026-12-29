-- Summary: tests the 29 December 2026 file that updates the quiet hours line
-- in the stored Child Safe Policy and Code of Conduct, only while each page
-- is not approved. Everything is undone at the end.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
begin; -- Starts a change that is undone at the end, so nothing is left behind.

-- 1. Both draft pages have the new line and not the old one.
select tests.eq((select count(*) from public.employment_contract_documents where key in ('child_safe_policy', 'code_of_conduct') and approved_at is null and body like '%Each person can turn on quiet hours in the CLG app%' and body like '%urgent child safety alerts are never delayed%' and body not like '%delivered at 5am%'), 2, 'both draft pages have the new quiet hours line'); -- Checks: wording changed in both.

-- 2. An approved page is never changed.
update public.employment_contract_documents set body = 'Quiet hours are 10pm to 5am in the family''s local time by default. Messages to families sent during quiet hours are held by the app and delivered at 5am.', approved_at = now() where key = 'code_of_conduct'; -- The owner approves wording with the old line.
\ir ../migrations/20261229720100_policy_quiet_hours_wording.sql
select tests.eq((select count(*) from public.employment_contract_documents where key = 'code_of_conduct' and body like '%delivered at 5am%' and approved_at is not null), 1, 'an approved page is left as it is'); -- Checks: not changed.

-- 3. Unapproved old words are changed, and a second run changes nothing more.
update public.employment_contract_documents set approved_at = null where key = 'code_of_conduct'; -- Unticks Approved.
\ir ../migrations/20261229720100_policy_quiet_hours_wording.sql
\ir ../migrations/20261229720100_policy_quiet_hours_wording.sql
select tests.eq((select count(*) from public.employment_contract_documents where key = 'code_of_conduct' and body = 'Each person can turn on quiet hours in the CLG app, in their own local time (10pm to 5am is suggested). Quiet hours only delay pop-up and email alerts. Messages still arrive in the app straight away, and urgent child safety alerts are never delayed.'), 1, 'unapproved old words are changed once'); -- Checks: changed, safe to rerun.

rollback; -- Undoes everything this test changed.
\echo '  policy quiet hours wording: all checks passed'
