-- Summary: fixes two saves that the database refused (found by the whole
-- app test, 2 Jan 2027).
--
-- 1. Training setup: saving any module failed with "permission denied for
--    table training_modules". The 1 Jan 2027 update added the "Only for
--    tutors of children" tick (children_only) but did not let signed-in
--    people change that column, and the save always sends it. Admins can
--    now change it. The access rules on training_modules still decide who
--    may save a module at all (owner and operations admins only).
-- 2. Billing: when an admin chose a plan for a family with no billing
--    account yet, the save also clears any booked plan change
--    (pending_plan, pending_plan_at, pending_plan_by). Those columns could
--    be changed but not filled in on a new account, so the save was
--    refused. They can now be filled in too (the access rules still apply).
--
-- Found by checking every table whose columns are granted one by one
-- against what the app saves. Safe to run more than once.

grant update (children_only) on public.training_modules to authenticated; -- lets admins save the "Only for tutors of children" tick (the access rules still apply)
grant insert (pending_plan, pending_plan_at, pending_plan_by) on public.billing_accounts to authenticated; -- lets a new billing account be saved with no booked plan change (the access rules still apply)
grant update (pending_plan, pending_plan_at, pending_plan_by) on public.billing_accounts to authenticated; -- (already given on 23 Nov 2026; repeated so this file stands on its own)
