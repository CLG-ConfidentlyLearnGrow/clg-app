-- Summary: training finished during a paid no-show or late-cancelled
-- session is not paid twice (27 Dec 2026).
--
-- When a student does not come, or a family or CLG cancels with under 2
-- hours' notice, the tutor is paid for the whole session and works on set
-- work, which includes training modules still to do. Compulsory and
-- assigned modules are also paid by themselves when finished (an hours
-- entry for their set time). A module finished during that session would
-- be paid twice: once in the session pay and again as training.
--
-- Now, when a paid module is finished during such a session, the time from
-- the session's start to when it was finished (up to the module's set time)
-- is taken off the training hours, as it is already paid. Anything left is
-- still added. If nothing is left, no training hours are added. The entry's
-- note says so, so the approver can see why.
--
-- Billing module: only reads sessions and training completions, and writes
-- its own hours entries. Safe to run more than once. Run after every
-- earlier file.

-- ===========================================================================
-- 1. Minutes of a completion already paid as session time
-- ===========================================================================
create or replace function private.billing_training_paid_in_session(p_account uuid, p_done_at timestamptz, p_minutes int) -- takes the person, when they finished, and the module's set time
returns int language sql stable security definer -- gives back the minutes already paid; reads with the owner's rights
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the minutes:
  select coalesce(max(least(p_minutes, -- no more than the module's set time,
           greatest(0, round(extract(epoch from p_done_at - se.starts_at) / 60)::int))), 0) -- the minutes from the session's start to finishing
  from public.sessions se -- from the sessions
  cross join (select coalesce((select half_credit_hours from public.billing_settings limit 1), 2) as hrs) b -- with the "late notice" hours (2 unless set)
  where se.tutor_id = p_account -- the person's own sessions,
    and p_done_at > se.starts_at and p_done_at <= se.ends_at -- finished during the session,
    and (se.status::text = 'no_show' -- where the student did not come,
         or (se.status::text = 'cancelled' and se.cancelled_by_role in ('family', 'admin') and se.cancelled_by is not null -- or a person at the family or CLG cancelled
             and se.starts_at - private.counts_from(se.cancelled_at) < make_interval(hours => b.hrs))) -- with less than 2 hours' notice (paid in full)
$$; -- end of the function
revoke all on function private.billing_training_paid_in_session(uuid, timestamptz, int) from public; -- only used inside billing

-- ===========================================================================
-- 2. Training hours leave out time already paid
-- ===========================================================================
create or replace function public.billing_build_training_hours(p_from date, p_to date) -- the first and last day to look at
returns int language plpgsql security definer -- gives back a count; runs with the owner's rights (checks below)
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the steps:
declare -- working values:
  r record; -- one completion at a time
  v_id uuid; -- the new entry's id
  v_paid int; -- minutes already paid as session time
  n int := 0; -- how many were added
begin -- start of the steps
  if not (private.is_backend() or private.is_pay_admin()) then -- only the daily run, the owner or Finance
    raise exception 'Only the owner or a Finance admin can work out pay' using errcode = '42501'; -- plain message for anyone else
  end if; -- end of that check
  if p_to < p_from or p_to - p_from > 62 then -- same limit as working out session pay
    raise exception 'Choose up to about two months at a time' using errcode = '22023'; -- plain message
  end if; -- end of that check
  for r in -- each paid completion in the range not yet added:
    select c.id, c.account_id, c.completed_on, c.completed_at, c.minutes, c.module_title, c.audience -- its details
    from public.training_completions c -- training completions belong to training; billing only reads them
    where c.paid and c.completed_on between p_from and p_to -- paid ones, in the days asked for
      and not exists (select 1 from public.billing_hour_logs h where h.training_completion_id = c.id) -- not added already
  loop -- for each one:
    v_paid := private.billing_training_paid_in_session(r.account_id, r.completed_at, r.minutes); -- minutes already paid in a no-show or late-cancelled session
    if r.minutes - v_paid <= 0 then continue; end if; -- all of it already paid: adds nothing
    v_id := null; -- no entry yet
    insert into public.billing_hour_logs (account_id, work_date, minutes, note, work_type, source, training_completion_id) -- adds an hours entry
    values (r.account_id, r.completed_on, r.minutes - v_paid, -- who, the day, and the set time less any already paid,
            left(r.module_title || case when v_paid > 0 then format(' (%s min already paid as session time)', v_paid) else '' end, 300), -- which module, and any time already paid
            private.billing_training_work_type(r.account_id, r.audience), 'training', r.id) -- at the right rate, marked as training, for this completion
    on conflict do nothing -- (already there: nothing happens)
    returning id into v_id; -- keeps the new entry's id
    if v_id is not null then -- it was added:
      update public.billing_hour_logs set logged_late = false where id = v_id; -- the app added it, so it's never "late"
      n := n + 1; -- counts it
    end if; -- end of that case
  end loop; -- end of the completions
  return n; -- how many were added
end; -- end of the steps
$$; -- end of the function
revoke all on function public.billing_build_training_hours(date, date) from public, anon; -- not for signed-out visitors
grant execute on function public.billing_build_training_hours(date, date) to authenticated, service_role; -- signed-in admins (checked inside) and the daily run
