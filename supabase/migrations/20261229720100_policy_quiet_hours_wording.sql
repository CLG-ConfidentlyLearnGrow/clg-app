-- Summary: updates the quiet hours line in the app's stored Child Safe Policy
-- and Staff Code of Conduct (Carla, 29 December 2026). Quiet hours are now
-- off by default and each person can turn them on. They only delay pop-up
-- and email alerts: messages still arrive in the app straight away, and
-- urgent child safety alerts are never delayed.
--
-- Only changes a page while it is not approved, so an approved page is
-- never changed; a notice says so. Safe to run more than once.
-- Run after 20261229100100_no_home_state_check.sql. Do not run the
-- 28 December file again after this one, because it would bring back the old line.

do $do$ -- a one-off block
declare -- the words used below:
  v_new text := 'Each person can turn on quiet hours in the CLG app, in their own local time (10pm to 5am is suggested). Quiet hours only delay pop-up and email alerts. Messages still arrive in the app straight away, and urgent child safety alerts are never delayed.'; -- the new line (the same in both pages)
  v_old_policy text := 'Quiet hours are 10pm to 5am in the family''s local time by default. Messages sent to a family during quiet hours are held by the app and delivered at 5am.'; -- the old line in the policy
  v_old_code text := 'Quiet hours are 10pm to 5am in the family''s local time by default. Messages to families sent during quiet hours are held by the app and delivered at 5am.'; -- the old line in the Code of Conduct
begin -- start
  update public.employment_contract_documents -- the policy pages table
  set body = replace(body, v_old_policy, v_new), updated_at = now() -- puts in the new line
  where key = 'child_safe_policy' and approved_at is null and position(v_old_policy in body) > 0; -- only the unapproved policy that still has the old line
  update public.employment_contract_documents -- the policy pages table
  set body = replace(body, v_old_code, v_new), updated_at = now() -- puts in the new line
  where key = 'code_of_conduct' and approved_at is null and position(v_old_code in body) > 0; -- only the unapproved Code of Conduct that still has the old line
  if exists (select 1 from public.employment_contract_documents -- a page that
             where approved_at is not null -- is already approved
               and ((key = 'child_safe_policy' and position(v_old_policy in body) > 0) -- and still has the old policy line,
                 or (key = 'code_of_conduct' and position(v_old_code in body) > 0))) then -- or the old Code of Conduct line:
    raise notice 'A page is already approved, so it was left as it is. Untick Approved and run this file again to change it.'; -- says so
  end if; -- end of the check
end; -- finish
$do$; -- end of the block
