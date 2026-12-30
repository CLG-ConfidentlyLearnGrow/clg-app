-- Summary: the casual 2-hour daily top-up is always on, and the casual
-- tutor contract draft with the "2 hours each day" wording is published
-- (Carla, 30 Dec 2026): "I do not need to be clicking top-up every week
-- when that is legally required" and "Please post the new draft casual
-- contract into the app yourself".
--
-- What it changes:
--   1. Billing: the casual minimum is switched on, and new settings start
--      with it on. The tick box that turned it off is removed from the app,
--      so the top-up is a fixed rule.
--   2. Employment contracts: the casual tutor contract draft becomes the
--      version in use, and the version it replaces is retired, exactly as
--      the owner's Publish button does. Contracts already sent or signed
--      keep their own wording. If there is no casual draft (for example it
--      was already published), or no owner account yet, nothing changes.
--
-- Safe to run more than once. Run after 20261229800100_casual_daily_minimum_warnings.sql
-- and after the other 30 Dec 2026 changes (it is numbered to run last).

-- ---------------------------------------------------------------------------
-- 1. The casual 2-hour top-up is always on
-- ---------------------------------------------------------------------------
alter table public.billing_settings alter column casual_min_enabled set default true; -- new settings start with the top-up on
update public.billing_settings set casual_min_enabled = true where not casual_min_enabled; -- turns it on now (only if it is off)

-- ---------------------------------------------------------------------------
-- 2. Publish the casual tutor contract draft
-- ---------------------------------------------------------------------------
do $do$ -- a one-off block
declare -- working values
  v_draft public.employment_contract_templates; -- the casual draft, if any
  v_owner uuid; -- the owner's account, noted as the publisher
begin -- start
  select ar.account_id into v_owner from public.account_roles ar left join public.admin_profiles ap on ap.account_id = ar.account_id -- the owner's account:
  where ar.role = 'admin' and coalesce(ap.level::text, 'owner') = 'owner' order by ar.account_id limit 1; -- (an admin at owner level)
  if v_owner is null then return; end if; -- no owner yet (a brand new database): nothing is published
  select * into v_draft from public.employment_contract_templates where contract_type = 'tutor_casual' and status = 'draft' and body like '%2.3 At least 2 hours each day you work%' for update; -- the casual draft with the daily wording (never a later draft), held while it changes
  if v_draft.id is null then return; end if; -- no draft: nothing to publish
  update public.employment_contract_templates set status = 'retired', updated_at = now() -- retires
  where contract_type = 'tutor_casual' and status = 'published'; -- the casual version in use now
  update public.employment_contract_templates set status = 'published', published_at = now(), -- puts the draft in use, from now,
    published_by = v_owner, -- noted as published by the owner
    updated_at = now() -- and records when it changed
  where id = v_draft.id; -- (this draft only)
  raise notice 'The casual tutor contract (version %) is now published.', v_draft.version; -- says so
end; -- finish
$do$; -- end of the block
