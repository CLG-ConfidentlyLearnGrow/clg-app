-- Summary: session summaries are due before the next session with that
-- student, or within 24 hours, whichever comes first; and the 15 minutes of
-- summary and planning time no longer blocks bookings (Carla, 27 Dec 2026).
--
-- Carla: summaries are due "before next session with that student, or within
-- 24 hours, whichever is first". And: "tutor availability is only taken up
-- with the actual tutoring session time, and the planning and session
-- summary 15 minutes after each session can be done after ... Just want to
-- make sure session summary times are not a roadblock for booking more times
-- in with particular tutors."
--
-- Before: a summary was due 6 hours after the session (the tutor reminded at
-- 6 hours, admins told at 12 hours), and new bookings left a 15-minute gap
-- after each of the tutor's sessions.
-- Now:
--   1. private.note_due_at gives each session's due time: 24 hours after it
--      ends, or the start of the student's next session if that is sooner.
--   2. The tutor is reminded 2 hours before it is due (or 6 hours after the
--      session, if that is sooner), and admins are told once it is overdue.
--   3. list_notes_due_at hands back the due times, for the tutor and admin lists.
--   4. "Noted on time" on Admin > Progress means by the due time.
--   5. private.summary_gap is always 0, so no booking check leaves a gap.
--      The 15 minutes are still paid (the summary_minutes setting is kept).
--   6. Plan reminders use the same due time as the summary.
-- Families are still promised the summary within 48 hours.
--
-- Progress and scheduling each change only their own functions. Safe to run
-- more than once. Run after every earlier file.

-- ===========================================================================
-- 1. When a session's summary is due
-- ===========================================================================
create or replace function private.note_due_at(p_session uuid) -- takes the session
returns timestamptz -- when its summary is due
language sql stable security definer -- reads sessions whoever asks (it is only used inside other functions)
set search_path = '' -- only fully named tables, for safety
as $$ -- the rule
  select least( -- the sooner of:
    se.ends_at + interval '24 hours', -- 24 hours after the session ends,
    (select min(x.starts_at) from public.sessions x -- and the start of the student's next session
     where x.student_id = se.student_id -- (the same student,
       and x.starts_at >= se.ends_at -- starting after this one ends,
       and x.status::text in ('scheduled', 'completed', 'no_show'))) -- and not cancelled)
  from public.sessions se -- the session
  where se.id = p_session -- this one
$$; -- end of the function
revoke all on function private.note_due_at(uuid) from public; -- only used inside other functions

-- ===========================================================================
-- 2. Reminders: the tutor before it is due, admins once it is overdue
-- ===========================================================================
create or replace function private.queue_note_reminders() -- run every hour
returns integer -- how many notices were added
language plpgsql security definer -- writes notices
set search_path = '' -- only fully named tables, for safety
as $$ -- the steps
declare -- working values:
  v_count integer := 0; -- how many notices were added
  v_rows integer; -- how many one step added
begin -- start
  insert into public.progress_notices (account_id, student_id, session_id, kind, title, body, deliver_at) -- the tutor's reminder:
  select se.tutor_id, se.student_id, se.id, 'note_reminder', -- to the tutor, about this session,
         'Session summary due', -- the title,
         left(format('Please write the summary for %s''s session on %s. It is due by %s (before the next session with them, or within 24 hr, whichever is first).', -- the message:
                     st.full_name, private.when_text(se.starts_at), private.when_text(d.due_at)), 1000), -- the student, session and due time,
         private.outside_quiet_hours(now()) -- now (or after quiet hours)
  from public.sessions se -- the sessions
  join public.students st on st.id = se.student_id -- with their students
  cross join lateral (select private.note_due_at(se.id) as due_at) d -- and when each is due
  where private.session_needs_note(se.status, se.ends_at) -- a session that needs a summary,
    and se.ends_at <= now() -- that has ended,
    and now() >= least(d.due_at - interval '2 hours', se.ends_at + interval '6 hours') -- 2 hours before it is due (or 6 hours after the session, if sooner),
    and se.ends_at > now() - interval '7 days' -- in the last week,
    and private.session_note_written_at(se.id) is null -- with no summary yet
  on conflict do nothing; -- each tutor hears once per session
  get diagnostics v_rows = row_count; -- how many were added
  v_count := v_count + v_rows; -- adds them to the total

  insert into public.progress_notices (account_id, student_id, session_id, kind, title, body, deliver_at) -- the admins' notice:
  select r.account_id, se.student_id, se.id, 'note_overdue', -- to each admin, about this session,
         'Session summary overdue', -- the title,
         left(format('%s has not written the summary for %s''s session on %s. It was due by %s and the tutor has been reminded. Families must have it within 48 hr.', -- the message:
                     coalesce(a.full_name, 'The tutor'), st.full_name, private.when_text(se.starts_at), private.when_text(d.due_at)), 1000), -- the tutor, student, session and due time,
         private.outside_quiet_hours(now()) -- now (or after quiet hours)
  from public.sessions se -- the sessions
  join public.students st on st.id = se.student_id -- with their students
  left join public.accounts a on a.id = se.tutor_id -- and their tutors
  cross join lateral (select private.note_due_at(se.id) as due_at) d -- and when each is due
  cross join (select distinct account_id from public.account_roles where role = 'admin') r -- for each admin
  where private.session_needs_note(se.status, se.ends_at) -- a session that needs a summary,
    and now() >= d.due_at -- now overdue,
    and se.ends_at > now() - interval '7 days' -- in the last week,
    and private.session_note_written_at(se.id) is null -- with no summary yet
  on conflict do nothing; -- each admin hears once per session
  get diagnostics v_rows = row_count; -- how many were added
  return v_count + v_rows; -- hands back the total
end; -- finish
$$; -- end of the function
revoke all on function private.queue_note_reminders() from public; -- only the scheduled job uses it

-- ===========================================================================
-- 3. The list of summaries still to write, with when each is due
-- ===========================================================================
-- A separate list (list_notes_due itself is unchanged, so older files that
-- set it up can still run): the same sessions, with when each is due.
create or replace function public.list_notes_due_at() -- the due time of each summary still to write
returns table (session_id uuid, due_at timestamptz) -- the session and when its summary is due
language sql stable security definer -- reads sessions with the same checks as list_notes_due
set search_path = '' -- only fully named tables, for safety
as $$ -- the list
  select d.session_id, private.note_due_at(d.session_id) -- each session and when it is due
  from public.list_notes_due() d -- from the summaries this person can see as still to write
$$; -- end of the function
revoke all on function public.list_notes_due_at() from public, anon; -- not for visitors
grant execute on function public.list_notes_due_at() to authenticated; -- signed-in people (the checks inside limit it)

-- ===========================================================================
-- 4. "Noted on time" means by the due time (edits progress_measures in place)
-- ===========================================================================
do $$ -- a one-off block
declare -- working values:
  v_def text; -- the function's current code
  v_old_1 text := 'select se.tutor_id, se.ends_at, private.session_note_written_at(se.id) as noted_at'; -- the "held" sessions' columns
  v_old_2 text := 'h\.noted_at <= h\.ends_at \+ interval ''[0-9]+ hours'''; -- the old "on time" rule (6 hours on the live database; older files used other hours)
begin -- start
  v_def := replace(pg_get_functiondef('public.progress_measures(date, date)'::regprocedure), chr(13), ''); -- reads its current code
  if strpos(v_def, 'note_due_at') > 0 then return; end if; -- already changed: nothing to do
  if strpos(v_def, v_old_1) = 0 or v_def !~ v_old_2 then -- the code has changed since this was written:
    raise exception 'public.progress_measures has changed since this update was written. Ask for an updated file.'; -- stops, so nothing half-changes
  end if; -- end of the check
  v_def := replace(v_def, v_old_1, 'select se.tutor_id, se.ends_at, private.session_note_written_at(se.id) as noted_at, private.note_due_at(se.id) as due_at'); -- adds the due time
  v_def := regexp_replace(v_def, v_old_2, 'h.noted_at <= h.due_at'); -- on time means by the due time
  execute v_def; -- saves the new code
end; -- finish
$$; -- end of the block

-- ===========================================================================
-- 5. No gap after sessions for summary time
-- ===========================================================================
-- Every booking check adds private.summary_gap after the tutor's sessions.
-- It now gives no gap, so a session can be booked straight after another.
-- The summary_minutes setting still sets the paid summary time.
create or replace function private.summary_gap(p_same_tutor boolean default true) -- takes whether it is the same tutor (kept so callers do not change)
returns interval -- the gap to leave
language sql stable security definer -- (no table reads now, kept as before)
set search_path = '' -- only fully named tables, for safety
as $$ -- the value
  select interval '0' -- no gap (Carla, 27 Dec 2026: summary time is done later and never blocks a booking)
$$; -- end of the function
revoke all on function private.summary_gap(boolean) from public; -- only used inside other functions

-- ===========================================================================
-- 6. Plan reminders follow the same due time as the summary
-- ===========================================================================
-- The plan for the next session is written in the same form as the summary,
-- so it is due at the same time. Before: the tutor was reminded 6 hours
-- after the session and admins told at 12 hours. Now: the tutor is reminded
-- 2 hours before it is due (or 6 hours after the session, if sooner), and
-- admins are told once it is overdue. The list of missing plans
-- (private.sessions_missing_plan) is unchanged: 0 hours asks for every
-- session that has ended, and the due time is checked here.
create or replace function private.queue_plan_reminders() -- run every hour
returns integer language plpgsql security definer -- adds notices with the owner's rights
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the code
declare -- working values
  v_count integer := 0; -- how many notices were added
  v_rows integer; -- how many one step added
begin -- start
  insert into public.progress_notices (account_id, student_id, session_id, kind, title, body, deliver_at) -- the tutor's reminder:
  select m.tutor_id, m.student_id, m.session_id, 'plan_reminder', -- to the tutor, about this session,
         'Plan for the next session due', -- the title,
         left(format('Please add your plan for %s''s next session (from the session on %s). It is due by %s. Open the student''s Progress page and choose "Plan for the next session".', -- the message:
                     m.student_name, private.when_text(m.starts_at), private.when_text(d.due_at)), 1000), -- the student, the session and the due time,
         now() -- now (quiet hours are applied by the notices table)
  from private.sessions_missing_plan(0) m -- every ended session with its plan missing
  join public.sessions se on se.id = m.session_id -- with the session itself (for its end time)
  cross join lateral (select private.note_due_at(m.session_id) as due_at) d -- and when it is due
  where m.tutor_id is not null -- (a tutor to remind)
    and now() >= least(d.due_at - interval '2 hours', se.ends_at + interval '6 hours') -- 2 hours before it is due (or 6 hours after the session, if sooner)
  on conflict do nothing; -- each tutor hears once per session
  get diagnostics v_rows = row_count; -- how many were added
  v_count := v_count + v_rows; -- adds them to the total

  insert into public.progress_notices (account_id, student_id, session_id, kind, title, body, deliver_at) -- the admins' notice:
  select r.account_id, m.student_id, m.session_id, 'plan_overdue', -- to each admin, about this session,
         'Plan for the next session missing', -- the title,
         left(format('%s has not added the plan for %s''s next session (from the session on %s). It was due by %s. The summary is in, and the tutor has been reminded.', -- the message:
                     coalesce(m.tutor_name, 'The tutor'), m.student_name, private.when_text(m.starts_at), private.when_text(d.due_at)), 1000), -- the tutor, student, session and due time,
         now() -- now (quiet hours are applied by the notices table)
  from private.sessions_missing_plan(0) m -- every ended session with its plan missing
  cross join lateral (select private.note_due_at(m.session_id) as due_at) d -- and when it is due
  cross join ( -- for each owner and Operations admin:
    select distinct ar.account_id -- their account
    from public.account_roles ar -- from the roles
    left join public.admin_profiles ap on ap.account_id = ar.account_id -- with their admin level
    where ar.role = 'admin' and coalesce(ap.level, 'owner') in ('owner', 'operations') -- owner and Operations only
  ) r -- (end of the admins)
  where now() >= d.due_at -- now overdue
  on conflict do nothing; -- each admin hears once per session
  get diagnostics v_rows = row_count; -- how many were added
  return v_count + v_rows; -- hands back the total
end; -- end of the code
$$; -- end of the function
revoke all on function private.queue_plan_reminders() from public; -- only run by the hourly job
