-- Summary: training hours are paid for the time really spent (Carla, 29 Dec
-- 2026). Replaces the step that turned each paid training completion into
-- an hours entry for the module's set time.
--
-- Now each entry is for:
--   * the time the person changed it to, with their reason, or
--   * the time the app recorded while they were on the module, or
--   * the module's guide time, when no time was recorded (for example a
--     module started before 29 Dec 2026, or finished before then).
-- A completion with a recorded time waits until the person has checked the
-- time, or the day they can check it has ended (the end of the day they
-- finished, unless Training setup allows more days), so they have the
-- chance to correct it.
--
-- Kept as before: time already paid in a no-show or late-cancelled session
-- is taken off (27 Dec 2026); entries still wait for approval; they still
-- count towards agreed weekly hours; training entries can be under 15
-- minutes. The note on each entry says where its time came from, and starts
-- "Please check:" when the time was changed, or is more than twice the guide
-- time and at least 15 minutes over it, so the approver looks closely.
--
-- Billing module: only reads training completions, and writes its own hours
-- entries. Safe to run more than once. Run after 20261229400100.

create or replace function public.billing_build_training_hours(p_from date, p_to date) -- the first and last day to look at
returns int language plpgsql security definer -- gives back a count; runs with the owner's rights (checks below)
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the steps:
declare -- working values:
  r record; -- one completion at a time
  v_id uuid; -- the new entry's id
  v_pay int; -- the minutes to pay for the module
  v_paid int; -- minutes already paid as session time
  v_from text; -- words saying where the time came from
  v_check boolean; -- whether the approver should look closely
  n int := 0; -- how many were added
begin -- start of the steps
  if not (private.is_backend() or private.is_pay_admin()) then -- only the daily run, the owner or Finance
    raise exception 'Only the owner or a Finance admin can work out pay' using errcode = '42501'; -- plain message for anyone else
  end if; -- end of that check
  if p_to < p_from or p_to - p_from > 62 then -- same limit as working out session pay
    raise exception 'Choose up to about two months at a time' using errcode = '22023'; -- plain message
  end if; -- end of that check
  for r in -- each paid completion in the range not yet added:
    select c.id, c.account_id, c.completed_on, c.completed_at, c.minutes, c.module_title, c.audience, -- its details,
           c.recorded_minutes, c.claimed_minutes, c.claim_reason -- and its recorded and changed time
    from public.training_completions c -- training completions belong to training; billing only reads them
    where c.paid and c.completed_on between p_from and p_to -- paid ones, in the days asked for
      and (c.recorded_minutes is null or c.time_confirmed_at is not null or not private.training_time_check_open(c.completed_on)) -- time from before 29 Dec, checked by the person, or the day to check it has ended
      and not exists (select 1 from public.billing_hour_logs h where h.training_completion_id = c.id) -- not added already
  loop -- for each one:
    v_pay := private.training_pay_minutes(r.claimed_minutes, r.recorded_minutes, r.minutes); -- changed time, else recorded time, else the guide time
    v_from := case -- where the time came from:
      when r.claimed_minutes is not null then format('recorded %s min, changed by the person to %s min: %s', r.recorded_minutes, r.claimed_minutes, r.claim_reason) -- changed, with the reason
      when coalesce(r.recorded_minutes, 0) > 0 then format('recorded time %s min', r.recorded_minutes) -- the recorded time
      else format('no time recorded, so the guide time of %s min is used', r.minutes) -- nothing recorded: the guide time
    end; -- end of the choice
    v_check := r.claimed_minutes is not null or (v_pay > 2 * r.minutes and v_pay - r.minutes >= 15); -- changed by the person, or much longer than the guide time
    v_paid := private.billing_training_paid_in_session(r.account_id, r.completed_at, v_pay); -- minutes already paid in a no-show or late-cancelled session
    if v_pay - v_paid <= 0 then continue; end if; -- all of it already paid: adds nothing
    v_id := null; -- no entry yet
    insert into public.billing_hour_logs (account_id, work_date, minutes, note, work_type, source, training_completion_id) -- adds an hours entry
    values (r.account_id, r.completed_on, v_pay - v_paid, -- who, the day, and the time less any already paid,
            left(case when v_check then 'Please check: ' else '' end -- a warning first, when it needs a closer look,
                 || r.module_title || ' (' || v_from -- which module, and where its time came from,
                 || case when v_check and r.claimed_minutes is null then format('; guide time %s min', r.minutes) else '' end -- the guide time, when it is much longer,
                 || case when v_paid > 0 then format('; %s min already paid as session time', v_paid) else '' end || ')', 300), -- and any time already paid
            private.billing_training_work_type(r.account_id, r.audience), 'training', r.id) -- at the right rate, marked as training, for this completion
    on conflict do nothing -- (already there: nothing happens)
    returning id into v_id; -- keeps the new entry's id
    if v_id is not null then -- it was added:
      update public.billing_hour_logs set logged_late = false where id = v_id; -- the app added it, so it is never "late"
      n := n + 1; -- counts it
    end if; -- end of that case
  end loop; -- end of the completions
  return n; -- how many were added
end; -- end of the steps
$$; -- end of the function
revoke all on function public.billing_build_training_hours(date, date) from public, anon; -- not for signed-out visitors
grant execute on function public.billing_build_training_hours(date, date) to authenticated, service_role; -- signed-in admins (checked inside) and the daily run
