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
-- 3. Training on a working day: a casual could train on a day with "admin
--    work" logged, but tutors log their work outside lessons as tutoring
--    work, so a tutor with no lesson that day could never train. Any work
--    they logged for the day (waiting or approved, not declined) now counts,
--    the same working day the casual 2-hour minimum uses. Logging training
--    itself does not count, so nobody can unlock training with training.
--
-- Found by checking every table whose columns are granted one by one
-- against what the app saves. Safe to run more than once.

grant update (children_only) on public.training_modules to authenticated; -- lets admins save the "Only for tutors of children" tick (the access rules still apply)
grant insert (pending_plan, pending_plan_at, pending_plan_by) on public.billing_accounts to authenticated; -- lets a new billing account be saved with no booked plan change (the access rules still apply)
grant update (pending_plan, pending_plan_at, pending_plan_by) on public.billing_accounts to authenticated; -- (already given on 23 Nov 2026; repeated so this file stands on its own)

-- ---------------------------------------------------------------------------
-- 3. Any work logged for the day makes it a working day for training.
-- ---------------------------------------------------------------------------
create or replace function public.training_allowed_today() -- no inputs: the signed-in person, now
returns boolean language sql stable security definer -- true or false; reads with the owner's rights (only about the person asking)
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the answer:
  select case when private.training_new_casual_tutor((select auth.uid())) then -- a new casual tutor (no session has happened yet):
    exists (select 1 from public.training_blocks tb where tb.account_id = (select auth.uid()) -- only with a block
      and tb.starts_at <= now() and (tb.starts_at at time zone 'Australia/Adelaide')::date = private.training_today()) -- that has started, today,
    or exists (select 1 from public.billing_hour_logs h -- or with other work logged for today (a working day)
      where h.account_id = (select auth.uid()) and h.work_date = private.training_today() -- theirs, for today,
        and h.source = 'staff' and h.status in ('submitted', 'approved') and coalesce(h.work_category, '') <> 'training') -- work they logged, waiting or approved (not declined, and not training itself)
  else -- everyone else (30 Dec 2026 rule):
    private.is_owner() -- the owner (not an employee): always,
    or coalesce((select p.employment in ('part_time', 'full_time') from public.billing_staff_pay p where p.account_id = (select auth.uid())), false) -- part-time or full-time staff: always,
    or exists ( -- casual staff: only with a lesson booked today,
      select 1 from public.sessions se -- from the sessions
      cross join (select coalesce((select half_credit_hours from public.billing_settings limit 1), 2) as hrs) b -- with the "late notice" hours (2 unless set)
      where se.tutor_id = (select auth.uid()) -- their own sessions,
        and (se.starts_at at time zone 'Australia/Adelaide')::date = private.training_today() -- starting today (Adelaide),
        and (se.status::text in ('scheduled', 'completed', 'no_show') -- booked, done, or the student did not come,
             or (se.status::text = 'cancelled' and se.cancelled_by_role in ('family', 'admin') -- or cancelled by the family or CLG
                 and se.starts_at - private.counts_from(se.cancelled_at) < make_interval(hours => b.hrs)))) -- with under 2 hours' notice (still paid)
    or exists ( -- or other work logged for today (tutoring admin or office admin)
      select 1 from public.billing_hour_logs h -- from the hours entries
      where h.account_id = (select auth.uid()) and h.work_date = private.training_today() -- theirs, for today,
        and h.source = 'staff' and h.status in ('submitted', 'approved') and coalesce(h.work_category, '') <> 'training') -- work they logged, waiting or approved (not declined, and not training itself)
  end -- end of the choice
$$; -- end of the function
revoke all on function public.training_allowed_today() from public, anon; -- not for signed-out visitors
grant execute on function public.training_allowed_today() to authenticated; -- signed-in staff (it only answers about themselves)
