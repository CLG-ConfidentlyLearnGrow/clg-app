-- Summary: tests the 28 December 2026 file that loads Carla's section 6
-- changes into the stored Child Safe Policy and Staff Code of Conduct: one
-- row for every child safety check and training by state or territory, no
-- rule about the state a worker works from, and the same wording
-- Australia-wide. Checks the pages stay drafts, an approved page is never
-- changed, and running it again changes nothing. Everything is undone at
-- the end.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
begin; -- Starts a change that is undone at the end, so nothing is left behind.

-- 1. Both pages hold the 28 December wording, still as drafts.
select tests.eq((select count(*) from public.employment_contract_documents where key = 'child_safe_policy' and body like '%All child safety checks and training required by the state or territory where each of the worker''s students lives%' and body like '%If any required child safety check or training is barred, suspended, cancelled or expires%' and body like '%updated · 28 December 2026%' and approved_at is null), 1, 'the Child Safe Policy holds the 28 December wording, as a draft'); -- Checks: policy updated.
select tests.eq((select count(*) from public.employment_contract_documents where key = 'code_of_conduct' and body like '%Hold every child safety check and training required by the state or territory of every student you work with.%' and approved_at is null), 1, 'the Code of Conduct holds the 28 December wording, as a draft'); -- Checks: code updated.

-- 2. The old WWCC-only and home-state wording is gone.
select tests.eq((select count(*) from public.employment_contract_documents where key in ('child_safe_policy', 'code_of_conduct') and (body like '%the state the worker works from%' or body like '%plus the state you work from%' or body like '%If a WWCC is barred%' or body like '%| WWCC |%' or body like '%Job ad and%' or body like '%NAPLAN%')), 0, 'no home-state rule, WWCC-only row or old wording'); -- Checks: Carla's 28 December changes.

-- 3. Running it again changes nothing.
-- Runs it once first, because a later file (29 December quiet hours) has changed the pages since.
\ir ../migrations/20261228730100_child_safe_wording_28_dec.sql
create temporary table before_run as select key, body, updated_at from public.employment_contract_documents where key in ('child_safe_policy', 'code_of_conduct'); -- Notes the pages as they are now.
\ir ../migrations/20261228730100_child_safe_wording_28_dec.sql
select tests.eq((select count(*) from public.employment_contract_documents d join before_run b on b.key = d.key where d.body = b.body and d.updated_at = b.updated_at), 2, 'running it again leaves both pages untouched'); -- Checks: nothing rewritten.

-- 4. A page the owner has approved is never changed.
update public.employment_contract_documents set body = 'The owner''s approved code', approved_at = now() where key = 'code_of_conduct'; -- The owner approves other wording.
\ir ../migrations/20261228730100_child_safe_wording_28_dec.sql
select tests.eq((select count(*) from public.employment_contract_documents where key = 'code_of_conduct' and body = 'The owner''s approved code' and approved_at is not null), 1, 'an approved page is left as it is'); -- Checks: not overwritten.

rollback; -- Undoes everything this test changed.
\echo '  child safe wording (28 Dec review): all checks passed'
