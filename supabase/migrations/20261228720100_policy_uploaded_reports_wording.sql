-- Summary: one wording change in the app's stored Child Safe Policy (Carla,
-- 28 December 2026). "Uploaded work and NAPLAN reports" becomes "Uploaded
-- work and reports", because families upload school reports too, so NAPLAN
-- does not need to be singled out.
--
-- Only changes the page while it is not approved, so an approved policy is
-- never changed; a notice says so. Safe to run more than once.
-- Run after 20261227720100_child_safe_wording_27_dec.sql.

do $do$ -- a one-off block
begin -- start
  update public.employment_contract_documents -- the policy pages table
  set body = replace(body, 'Uploaded work and NAPLAN reports are seen', 'Uploaded work and reports are seen'), updated_at = now() -- the new wording
  where key = 'child_safe_policy' and approved_at is null and body like '%Uploaded work and NAPLAN reports are seen%'; -- only the unapproved policy that still has the old words
  if exists (select 1 from public.employment_contract_documents where key = 'child_safe_policy' and approved_at is not null and body like '%Uploaded work and NAPLAN reports are seen%') then -- the approved policy still has the old words:
    raise notice 'The Child Safe Policy is already approved, so it was left as it is. Untick Approved and run this file again to change it.'; -- says so
  end if; -- end of the check
end; -- finish
$do$; -- end of the block
