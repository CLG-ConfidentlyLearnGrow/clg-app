-- Summary: the tutor contract drafts now say the introductory period is
-- always the first 3 months, however many sessions are taught in that time
-- (Carla, 27 Dec 2026). Before this, clause 1.5 said "your first 3 months or
-- your first 30 sessions, whichever comes first". Module: employment
-- contracts. It matches the staff probation change in
-- 20261227800100_probation_three_months_only.sql.
--
-- What it changes, and what it never touches:
--   * A tutor contract draft with the old clause is fixed in place.
--   * A published tutor contract with the old clause (and no draft) gets a
--     new fixed draft, for the owner to check under Contracts > Templates
--     and publish. The published version itself is never edited.
--   * Contracts already sent or signed keep their own wording, word for
--     word, because they are what the tutor agreed to.
--
-- Changes only this module's own table. Safe to run more than once.
-- Run after 20261227800100_probation_three_months_only.sql.

do $do$ -- a one-off block
declare -- working values
  v_old text := 'your first 3 months or your first 30 sessions, whichever comes first.'; -- the old clause 1.5 wording
  v_new text := 'your first 3 months of employment, however many sessions you teach in that time.'; -- the new clause 1.5 wording
  v_type text; -- each kind of tutor contract, in turn
  v_draft public.employment_contract_templates; -- that kind's draft, if any
  v_live public.employment_contract_templates; -- that kind's published version, if any
begin -- start
  foreach v_type in array array['tutor_casual', 'tutor_permanent'] loop -- each kind of tutor contract
    v_draft := null; -- forgets the last kind's draft
    v_live := null; -- and the last kind's published version
    select * into v_draft from public.employment_contract_templates where contract_type = v_type and status = 'draft'; -- this kind's draft, if any
    if v_draft.id is not null then -- there is a draft:
      if strpos(v_draft.body, v_old) > 0 then -- and it still has the old clause:
        update public.employment_contract_templates set body = replace(body, v_old, v_new), updated_at = now() where id = v_draft.id; -- fixes it in place
      end if; -- end of the draft check
    else -- no draft:
      select * into v_live from public.employment_contract_templates where contract_type = v_type and status = 'published'; -- this kind's published version, if any
      if v_live.id is not null and strpos(v_live.body, v_old) > 0 then -- it has the old clause:
        insert into public.employment_contract_templates (contract_type, version, title, body, status) -- adds a new draft for the owner to check:
        values (v_type, coalesce((select max(version) from public.employment_contract_templates where contract_type = v_type), 0) + 1, -- this kind, the next version number,
                v_live.title, replace(v_live.body, v_old, v_new), 'draft'); -- the same title, the fixed clause, as a draft
        raise notice 'A new % contract draft was made with the 3-month introductory period. Check it under Contracts > Templates and publish it.', v_type; -- says so
      end if; -- end of the published check
    end if; -- end of the choices for this kind
  end loop; -- next kind
end; -- finish
$do$; -- end of the block
