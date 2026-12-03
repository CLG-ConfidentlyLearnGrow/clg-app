-- Summary: dashboard measures from Carla's notes (3 Dec 2026), plan approved
-- by Carla on 4 Dec 2026. Two additions to the Reports module:
--
--   1. A "Sessions" part in every report (for any dates):
--        * moved sessions (Move this session): in total, per student and per
--          tutor, and who asked (the family or the tutor);
--        * no-shows and late cancels (family cancels under 2 hours before):
--          in total and per student, plus tutor late cancels in total;
--        * summaries written on time (within 24 hours of the session ending)
--          and plans for the next session saved with them, per tutor.
--      Reports made before this update do not have this part; the page says
--      so.
--   2. A "Right now" card at the top of Reports (report_right_now):
--        * students with sessions booked in the next 4 weeks;
--        * Student Success Program places used and left;
--        * tutor capacity: hours a week booked now against each tutor's most
--          hours (or the hours they are available, if no most is set);
--        * families with overdue payments, for the owner and Finance only
--          (money stays with them).
--
-- Drafting hours against caps, package hours and add-on sales are added
-- later, with the features that hold them.
--
-- This module only reads other modules' tables. Safe to run more than once.

-- ===========================================================================
-- 1. The Sessions part of a report
-- ===========================================================================
create or replace function private.report_session_figures(p_from date, p_to date) -- first and last day to report on
returns jsonb -- the figures, as one bundle
language sql stable security definer -- reads other modules' tables with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the code
  with b as ( -- the period's start and end as times, Adelaide time
    select p_from::timestamp at time zone 'Australia/Adelaide' as t0, -- the very start of the first day
           (p_to + 1)::timestamp at time zone 'Australia/Adelaide' as t1 -- the very start of the day after the last day
  ), moves as ( -- each session moved in the period
    select o.student_id, o.tutor_id, o.offered_by_role -- the student, tutor and who asked
    from public.session_move_offers o, b -- the move offers (scheduling's table; only read here)
    where o.status = 'moved' and o.answered_at >= b.t0 and o.answered_at < b.t1 -- agreed during the period
  ), missed as ( -- each session in the period that was missed or cancelled late
    select se.student_id, -- the student
           (se.status = 'no_show') as no_show, -- a no-show
           (se.status = 'cancelled' and se.cancelled_by_role = 'family' and se.cancelled_at > se.starts_at - interval '2 hours') as family_late, -- the family cancelled under 2 hours before
           (se.status = 'cancelled' and se.cancelled_by_role = 'tutor' and se.cancelled_at > se.starts_at - interval '2 hours') as tutor_late -- the tutor cancelled under 2 hours before
    from public.sessions se, b -- the sessions (scheduling's table; only read here)
    where se.starts_at >= b.t0 and se.starts_at < b.t1 -- booked to start during the period
      and se.status in ('no_show', 'cancelled') -- missed or cancelled
  ), done as ( -- each session in the period that went ahead, once its summary is due
    select se.tutor_id, -- the tutor
           (sn.id is not null and sn.created_at <= se.ends_at + interval '24 hours') as summary_on_time, -- summary written within 24 hours
           (sn.id is not null and sn.created_at > se.ends_at + interval '24 hours') as summary_late, -- summary written later
           (sn.id is null) as summary_missing, -- no summary yet
           exists (select 1 from public.session_plans sp where sp.note_id = sn.id -- a next-session plan saved with the summary
                   and sp.created_at <= se.ends_at + interval '24 hours') as plan_on_time -- within 24 hours
    from public.sessions se -- the sessions
    cross join b -- (with the period's times)
    left join lateral ( -- its summary (the first, if more than one)
      select n.id, n.created_at from public.session_notes n -- summaries (progress's table; only read here)
      where n.session_id = se.id order by n.created_at limit 1 -- for this session
    ) sn on true -- (it may have none)
    where se.starts_at >= b.t0 and se.starts_at < b.t1 -- in the period
      and se.status = 'completed' -- that went ahead
      and se.ends_at + interval '24 hours' <= now() -- and whose 24 hours are up (so a summary is due)
  )
  select jsonb_build_object( -- everything together:
    'moves', jsonb_build_object( -- moved sessions:
      'total', (select count(*) from moves), -- how many
      'asked_by_family', (select count(*) from moves where offered_by_role = 'family'), -- asked for by the family
      'asked_by_tutor', (select count(*) from moves where offered_by_role = 'tutor'), -- asked for by the tutor
      'students', coalesce((select jsonb_agg(jsonb_build_object( -- one entry per student:
            'name', x.name, 'total', x.total, 'by_family', x.by_family, 'by_tutor', x.by_tutor) -- their name and counts
            order by x.total desc, x.name) -- most moves first
          from (select st.full_name as name, count(*) as total, -- each student's name and moves
                       count(*) filter (where m.offered_by_role = 'family') as by_family, -- asked by the family
                       count(*) filter (where m.offered_by_role = 'tutor') as by_tutor -- asked by the tutor
                from moves m join public.students st on st.id = m.student_id -- with the student's name
                group by st.full_name) x), '[]'::jsonb), -- (none gives an empty list)
      'tutors', coalesce((select jsonb_agg(jsonb_build_object( -- one entry per tutor:
            'name', x.name, 'total', x.total, 'by_family', x.by_family, 'by_tutor', x.by_tutor) -- their name and counts
            order by x.total desc, x.name) -- most moves first
          from (select a.full_name as name, count(*) as total, -- each tutor's name and moves
                       count(*) filter (where m.offered_by_role = 'family') as by_family, -- asked by the family
                       count(*) filter (where m.offered_by_role = 'tutor') as by_tutor -- asked by the tutor
                from moves m join public.accounts a on a.id = m.tutor_id -- with the tutor's name
                group by a.full_name) x), '[]'::jsonb)), -- (none gives an empty list)
    'missed', jsonb_build_object( -- missed and late-cancelled sessions:
      'no_shows', (select count(*) from missed where no_show), -- no-shows
      'late_cancels', (select count(*) from missed where family_late), -- family cancels under 2 hours before
      'tutor_late_cancels', (select count(*) from missed where tutor_late), -- tutor cancels under 2 hours before
      'students', coalesce((select jsonb_agg(jsonb_build_object( -- one entry per student:
            'name', x.name, 'no_shows', x.no_shows, 'late_cancels', x.late_cancels) -- their name and counts
            order by x.no_shows + x.late_cancels desc, x.name) -- most first
          from (select st.full_name as name, -- each student's name
                       count(*) filter (where m.no_show) as no_shows, -- their no-shows
                       count(*) filter (where m.family_late) as late_cancels -- their late cancels
                from missed m join public.students st on st.id = m.student_id -- with the student's name
                where m.no_show or m.family_late -- only those that count
                group by st.full_name) x), '[]'::jsonb)), -- (none gives an empty list)
    'summaries', jsonb_build_object( -- summaries and plans:
      'sessions', (select count(*) from done), -- sessions that went ahead (with their summary due)
      'on_time', (select count(*) from done where summary_on_time), -- summary within 24 hours
      'late', (select count(*) from done where summary_late), -- summary later
      'missing', (select count(*) from done where summary_missing), -- no summary yet
      'plans_on_time', (select count(*) from done where plan_on_time), -- next-session plan within 24 hours
      'tutors', coalesce((select jsonb_agg(jsonb_build_object( -- one entry per tutor:
            'name', x.name, 'sessions', x.sessions, 'on_time', x.on_time, 'late', x.late, 'missing', x.missing, 'plans_on_time', x.plans) -- their name and counts
            order by x.missing desc, x.late desc, x.name) -- most to follow up first
          from (select coalesce(a.full_name, 'Tutor') as name, count(*) as sessions, -- each tutor's name and sessions
                       count(*) filter (where d.summary_on_time) as on_time, -- on time
                       count(*) filter (where d.summary_late) as late, -- late
                       count(*) filter (where d.summary_missing) as missing, -- missing
                       count(*) filter (where d.plan_on_time) as plans -- plans on time
                from done d left join public.accounts a on a.id = d.tutor_id -- with the tutor's name
                group by a.full_name) x), '[]'::jsonb)) -- (none gives an empty list)
  ) -- end of the bundle
  from b; -- (one row)
$$; -- end of the function
revoke all on function private.report_session_figures(date, date) from public, anon, authenticated; -- only used inside the database

-- Adds the Sessions part to every report. Changes only the last line of the
-- report figures, so it is safe to run again.
do $$ -- a one-off block
declare -- working values:
  v_def text; -- the function's current code
  v_old text := '''money'', v_money); -- money'; -- the line to change
  v_new text := '''money'', v_money, -- money' || chr(10) -- what it becomes: the money part,
    || '    ''sessions'', private.report_session_figures(p_from, p_to)); -- moved, missed and summaries (Carla, 3 Dec 2026)'; -- then the Sessions part
begin -- start
  select pg_get_functiondef('private.report_figures(date, date)'::regprocedure) into v_def; -- reads the current code
  if strpos(v_def, 'report_session_figures') > 0 then return; end if; -- already changed: nothing to do
  if strpos(v_def, v_old) = 0 then -- the line is not there as expected:
    raise exception 'The report figures have changed since this update was written. Ask for an updated file.'; -- stops, so nothing half-changes
  end if; -- end of the check
  execute replace(v_def, v_old, v_new); -- saves the changed function
end; -- finish
$$; -- end of the block

-- ===========================================================================
-- 2. Right now
-- ===========================================================================
-- The live numbers for the top of Reports. The owner and Operations admins
-- see it; the overdue payments part is only filled in for the owner and
-- Finance admins.
create or replace function public.report_right_now() -- no inputs
returns jsonb -- the numbers, as one bundle
language plpgsql stable security definer -- reads other modules' tables with the owner's rights; checks who is asking first
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the code
declare -- working values:
  v_today date := (now() at time zone 'Australia/Adelaide')::date; -- today in Adelaide
  v_out jsonb; -- the bundle
begin -- start
  if not private.is_admin() then -- only admins
    raise exception 'Only admins can see these figures' using errcode = '42501'; -- plain message for anyone else
  end if; -- end of the check
  with t as ( -- each tutor's hours
    select a.full_name as name, -- their name
           coalesce(nullif(ws.max_weekly_hours::numeric, 0), -- the most hours a week they want, or
             (select round(coalesce(sum(extract(epoch from av.ends_at - av.starts_at)) / 3600.0, 0)::numeric, 1) -- the hours a week they are available
                from public.tutor_availability av where av.tutor_id = tp.account_id)) as limit_hours, -- (their limit)
           (select round(coalesce(sum(bk.minutes), 0) / 60.0, 1) from public.bookings bk -- hours a week booked now
              where bk.tutor_id = tp.account_id and bk.status = 'confirmed' -- confirmed bookings
                and bk.first_date <= v_today + 28 and bk.last_date >= v_today) as booked_hours -- running now or starting within 4 weeks
    from public.tutor_profiles tp -- every tutor
    join public.accounts a on a.id = tp.account_id -- for their name
    left join public.tutor_work_settings ws on ws.tutor_id = tp.account_id -- for their most hours
    where not exists (select 1 from public.leaving_records lr where lr.who = 'tutor' and lr.tutor_id = tp.account_id and lr.left_on <= v_today) -- not tutors who have left
  )
  select jsonb_build_object( -- the bundle:
    'as_at', v_today, -- the day counted
    'students_with_sessions', (select count(distinct se.student_id) from public.sessions se -- students with
      where se.status = 'scheduled' and se.starts_at >= now() and se.starts_at < now() + interval '28 days'), -- a session booked in the next 4 weeks
    'ssp', (select jsonb_build_object( -- Student Success Program places:
              'spaces', s.spaces, -- places in total
              'used', (select count(*) from public.ssp_enrolments e where e.status in ('approved', 'secured', 'enrolled')), -- places held, secured or in the program
              'waiting', (select count(*) from public.ssp_enrolments e where e.status = 'requested')) -- requests waiting
            from public.ssp_settings s limit 1), -- (the one settings row)
    'tutors', coalesce((select jsonb_agg(jsonb_build_object( -- one entry per tutor:
                'name', t.name, 'booked_hours', t.booked_hours, 'limit_hours', t.limit_hours, -- their name, booked hours and limit
                'room_hours', greatest(coalesce(t.limit_hours, 0) - t.booked_hours, 0)) -- and hours still free
              order by t.booked_hours desc, t.name) from t), '[]'::jsonb), -- fullest first
    'booked_hours', (select coalesce(sum(t.booked_hours), 0) from t), -- all tutors' booked hours a week
    'limit_hours', (select coalesce(sum(t.limit_hours), 0) from t), -- all tutors' limits added up
    'overdue', case when private.is_owner() or private.is_pay_admin() then ( -- the owner and Finance only:
      select jsonb_build_object( -- overdue payments:
        'families_on_hold', (select count(*) from public.billing_accounts ba where ba.paused), -- families on hold
        'invoices', count(*), -- unpaid invoices past their due date
        'cents', coalesce(sum(i.total_cents - private.billing_invoice_paid(i.id)), 0)) -- still owed on them
      from public.billing_invoices i -- from the invoices (billing's table; only read here)
      where i.status = 'open' and i.due_on < v_today) -- unpaid and past due
      else null end) -- (nothing for anyone else)
  into v_out; -- keeps the bundle
  return v_out; -- gives it back
end; -- end of the code
$$; -- end of the function
revoke all on function public.report_right_now() from public, anon; -- not for signed-out visitors
grant execute on function public.report_right_now() to authenticated; -- signed-in people (the check is inside)
