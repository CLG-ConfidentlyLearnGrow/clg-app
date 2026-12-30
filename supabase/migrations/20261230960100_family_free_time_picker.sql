-- Summary: families choose a different time from their tutor's real free
-- times (Carla, 30 Dec 2026: "Maybe when a family requests a different
-- time, they can choose from the tutors availability - if they are wanting
-- to reschedule in-person then the tutor availability will need to show if
-- it is online only or in-person availability").
--
-- Module: scheduling (it owns sessions, availability, away dates and
-- session requests). Run after 20261230900100_away_online_ask_families.sql.
-- Safe to run more than once.
--
-- What this adds:
--   1. public.tutor_free_times: the tutor's free start times for one
--      student, each marked online and/or in person. It follows the
--      tutor's weekly availability (and, during time off, only their online
--      times), 15-minute starts, the tutor's and the student's away dates,
--      the student's state's public holidays, clashes with booked sessions
--      and booking requests, the tutor's weekly maximum hours, and the
--      tutor's checks (none at all when checks have lapsed or the pair is
--      blocked). It gives times only: never why a tutor is busy or who else
--      they teach. Only the student's family, CLG's front desk and admins
--      can ask, and only for a tutor linked to that student.
--   2. session_requests.wanted_times: the times a family picked (up to 3),
--      each with "online" or "in person". public.add_request_wanted_times
--      saves them on the family's own open request, checking each one is
--      still free and allowed in that place. The tutor or CLG still offers
--      a time and the family approves it, as before.
--   3. public.list_session_requests also gives the picked times.
--   4. public.session_free_times: the same free times for one of the
--      family's sessions, to ask for another time once it is cancelled.

-- ===========================================================================
-- 1. Is a tutor linked to a student? (so free times are never shown for
--    any other tutor)
-- ===========================================================================
create or replace function private.tutor_linked_to_student(p_tutor uuid, p_student uuid) -- takes the tutor and the student
returns boolean -- yes when the tutor works with (or is about to work with) the student
language sql stable security definer -- reads matches and sessions whoever asks
set search_path = '' -- only fully named tables, for safety
as $$ -- the check
  select exists ( -- a current or future match:
      select 1 from public.tutor_assignments a -- the matches
      where a.tutor_id = p_tutor and a.student_id = p_student -- for this pair
        and (a.ends_on is null or a.ends_on >= current_date)) -- not ended
    or exists ( -- a change to this tutor waiting for confirmation:
      select 1 from public.tutor_change_offers o -- the changes
      where o.to_tutor = p_tutor and o.student_id = p_student and o.status = 'waiting') -- waiting, to this tutor, for this student
    or exists ( -- a session together in the last 60 days or still to come:
      select 1 from public.sessions x -- the sessions
      where x.tutor_id = p_tutor and x.student_id = p_student -- for this pair
        and x.starts_at > now() - interval '60 days') -- recent or still to come
$$; -- end of the function
revoke all on function private.tutor_linked_to_student(uuid, uuid) from public; -- only used inside other functions

-- ===========================================================================
-- 2. The tutor's free times for one student
-- ===========================================================================
create or replace function public.tutor_free_times( -- takes:
  p_student uuid, -- the student,
  p_tutor uuid, -- the tutor (empty: the student's current tutor for p_subject),
  p_subject text, -- the subject (used only to find the tutor),
  p_minutes integer, -- how long the session would be,
  p_from date, -- the first day to look at (tomorrow at the earliest),
  p_to date, -- the last day (up to 28 days after the first),
  p_ignore_session uuid default null -- a session to leave out of the clash check (the one being moved)
) returns table ( -- one row per free start time:
  starts_at timestamptz, -- when it would start,
  online boolean, -- whether it can be online,
  in_person boolean -- and whether it can be in person
)
language plpgsql stable security definer -- reads the tutor's times past the access rules; checks who is asking below
set search_path = '' -- only fully named tables, for safety
as $$ -- the steps (the next line makes table columns win over the same-named outputs below)
#variable_conflict use_column
declare -- working values
  v_tutor uuid := p_tutor; -- the tutor
  v_tz text; -- the student's time zone
  v_state public.au_state; -- the student's state (for public holidays)
  v_from date; -- the first day, after the limits
  v_to date; -- the last day, after the limits
  v_max numeric; -- the tutor's weekly maximum hours (if set)
begin -- start
  if not (private.is_family_of(p_student) or private.can_book_for(p_student) or private.is_front_desk() or private.is_admin()) then -- not their family or CLG:
    raise exception 'Student not found.' using errcode = '42501'; -- plain message (does not say whether it exists)
  end if; -- end of the check
  if p_minutes is null or p_minutes < 30 or p_minutes > 240 then -- an odd length:
    raise exception 'Sessions are 30 minutes to 4 hours long.' using errcode = '22023'; -- plain message
  end if; -- end of the check
  if v_tutor is null then -- no tutor given: the current tutor for the subject
    select a.tutor_id into v_tutor -- the tutor
    from public.tutor_assignments a -- from the matches
    where a.student_id = p_student and lower(a.subject) = lower(trim(coalesce(p_subject, ''))) -- for this student and subject
      and private.assignment_is_current(a.starts_on, a.ends_on) -- current
    order by a.starts_on desc limit 1; -- the newest
  end if; -- end of finding the tutor
  if v_tutor is null or not private.tutor_linked_to_student(v_tutor, p_student) then -- no tutor, or not this student's:
    return; -- no times
  end if; -- end of the check
  if not exists (select 1 from public.tutor_profiles t where t.account_id = v_tutor and t.active) -- the tutor is not active,
     or not private.tutor_cleared_for_student(v_tutor, p_student) -- or their checks have lapsed for the student's state,
     or private.blocked_pair(v_tutor, p_student) then -- or they may not be matched:
    return; -- no times
  end if; -- end of the check

  select coalesce(private.state_timezone(s.state), 'Australia/Adelaide'), s.state into v_tz, v_state -- the student's time zone and state
  from public.students s where s.id = p_student; -- for this student
  v_tz := coalesce(v_tz, 'Australia/Adelaide'); -- Adelaide if missing
  v_from := greatest(coalesce(p_from, current_date + 1), current_date + 1); -- from tomorrow at the earliest
  v_to := least(coalesce(p_to, v_from + 27), v_from + 28); -- up to 28 days after the first day (4 weeks when not given)
  select w.max_weekly_hours into v_max from public.tutor_work_settings w where w.tutor_id = v_tutor; -- the weekly maximum (if set)

  return query -- hands back:
  with days as ( -- each day to look at:
    select g::date as d from generate_series(v_from, v_to, interval '1 day') g -- from the first to the last day
  ), windows as ( -- the tutor's windows on those days:
    select dy.d, av.starts_at as w0, av.ends_at as w1, av.online as w_online, (av.in_person or av.home_visits) as w_in_person -- their usual weekly times,
    from days dy join public.tutor_availability av on av.tutor_id = v_tutor and av.weekday = extract(isodow from dy.d)::smallint -- on that day of the week
    union all -- plus
    select dy.d, ot.starts_at, ot.ends_at, true, false -- the different online times during time off (online only),
    from days dy -- on those days
    join public.away_dates a on a.tutor_id = v_tutor and dy.d between a.from_date and a.to_date and a.online_ok and a.online_hours = 'different' -- with time off and different online times,
    join public.away_online_times ot on ot.away_id = a.id and ot.weekday = extract(isodow from dy.d)::smallint -- on that day of the week
  ), starts as ( -- every quarter-hour start that fits a window:
    select w.d, make_interval(mins => 15 * q) as st, bool_or(w.w_online) as can_online, bool_or(w.w_in_person) as can_in_person -- the start, and the places
    from windows w cross join generate_series(0, 95) q -- each quarter hour of the day
    where make_interval(mins => 15 * q) >= w.w0::interval -- at or after the window opens,
      and make_interval(mins => 15 * q + p_minutes) <= w.w1::interval -- and finishing by the time it closes
    group by w.d, make_interval(mins => 15 * q) -- one row per day and start
  ), placed as ( -- the places allowed once away dates are counted:
    select s.d, s.st, (s.d + s.st) at time zone v_tz as at_utc, -- the day, start, and the moment
      s.can_online and not private.away_blocks(v_tutor, p_student, s.d, (time '00:00' + s.st), p_minutes, 'online') as ok_online, -- online, unless away dates stop it,
      s.can_in_person and not private.away_blocks(v_tutor, p_student, s.d, (time '00:00' + s.st), p_minutes, 'library') as ok_in_person -- in person, unless away dates stop it
    from starts s -- from the starts
  ) -- end of the steps
  select p.at_utc, p.ok_online, p.ok_in_person -- each free time and its places
  from placed p -- from the placed starts
  where (p.ok_online or p.ok_in_person) -- possible somewhere,
    and p.at_utc > now() + interval '2 hours' -- not too soon,
    and not exists (select 1 from public.public_holidays h where h.state = v_state and h.holiday_on = p.d) -- not a public holiday in the student's state,
    and not exists ( -- no clash with a booked session:
      select 1 from public.sessions x -- the sessions
      where x.status = 'scheduled' and (x.tutor_id = v_tutor or x.student_id = p_student) -- the tutor's or the student's, still booked,
        and x.id is distinct from p_ignore_session -- (not the one being moved)
        and x.starts_at < p.at_utc + make_interval(mins => p_minutes) and x.ends_at > p.at_utc) -- overlapping
    and not exists ( -- no clash with a booking still being asked for:
      select 1 from public.bookings b -- the bookings
      where private.booking_is_live(b.status, b.tutor_reply_by) and b.status = 'requested' -- still waiting for an answer,
        and (b.tutor_id = v_tutor or b.student_id = p_student) -- the tutor's or the student's,
        and b.weekday = extract(isodow from p.d)::smallint and p.d between b.first_date and b.last_date -- on that day,
        and b.start_time::interval < p.st + make_interval(mins => p_minutes) and b.start_time::interval + make_interval(mins => b.minutes) > p.st) -- overlapping
    and (v_max is null or ( -- and room under the tutor's weekly maximum:
      select coalesce(sum(extract(epoch from x.ends_at - x.starts_at) / 60), 0) -- the minutes already booked
      from public.sessions x -- from the sessions
      where x.tutor_id = v_tutor and x.status = 'scheduled' -- the tutor's booked sessions
        and x.id is distinct from p_ignore_session -- (not the one being moved)
        and date_trunc('week', x.starts_at at time zone v_tz) = date_trunc('week', p.d::timestamp) -- in the same week (Monday to Sunday)
    ) + p_minutes <= v_max * 60) -- plus this one, within the maximum
  order by p.at_utc -- earliest first
  limit 300; -- (plenty to choose from)
end; -- finish
$$; -- end of the function
revoke all on function public.tutor_free_times(uuid, uuid, text, integer, date, date, uuid) from public, anon; -- not for signed-out visitors
grant execute on function public.tutor_free_times(uuid, uuid, text, integer, date, date, uuid) to authenticated; -- signed-in people (the checks inside limit it)

-- ===========================================================================
-- 2b. Free times for one of the family's sessions, to ask for a different
--     time when it is cancelled (same tutor, or the new tutor when a change
--     of tutor was waiting). Same length as the session, next 4 weeks.
-- ===========================================================================
create or replace function public.session_free_times( -- takes:
  p_session uuid, -- the session,
  p_for text -- 'same_tutor' or 'new_tutor'
) returns table (starts_at timestamptz, online boolean, in_person boolean) -- the same rows as tutor_free_times
language plpgsql stable security definer -- reads the session past the access rules; checks who is asking below
set search_path = '' -- only fully named tables, for safety
as $$ -- the steps
declare -- working values
  x public.sessions; -- the session
  v_tutor uuid; -- the tutor to look at
begin -- start
  select * into x from public.sessions where id = p_session; -- the session
  if x.id is null or not (private.is_family_of(x.student_id) or private.can_book_for(x.student_id) or private.is_front_desk() or private.is_admin()) then -- missing, or not their family or CLG:
    raise exception 'Session not found.' using errcode = '42501'; -- plain message (does not say whether it exists)
  end if; -- end of the check
  v_tutor := x.tutor_id; -- the session's own tutor, to start
  if p_for = 'new_tutor' then -- the new tutor in a waiting change:
    select c.to_tutor into v_tutor from public.change_cancelled_sessions c where c.session_id = x.id; -- from the cancelled-while-waiting record
  elsif p_for is distinct from 'same_tutor' then -- anything else:
    raise exception 'Choose what the times are for.' using errcode = '22023'; -- plain message
  end if; -- end of choosing the tutor
  if v_tutor is null then return; end if; -- no tutor: no times
  return query select f.starts_at, f.online, f.in_person -- the free times
  from public.tutor_free_times(x.student_id, v_tutor, x.subject, -- for this student and tutor,
    greatest(30, least(240, (extract(epoch from x.ends_at - x.starts_at) / 60)::int)), -- the session's length,
    null, null, -- from tomorrow, for 4 weeks,
    x.id) f; -- leaving the session itself out of the clash check
end; -- end of the steps
$$; -- end of the function
revoke all on function public.session_free_times(uuid, text) from public, anon; -- not for signed-out visitors
grant execute on function public.session_free_times(uuid, text) to authenticated; -- signed-in people (the checks inside limit it)

-- ===========================================================================
-- 3. The times a family picked, on their request
-- ===========================================================================
alter table public.session_requests add column if not exists wanted_times jsonb; -- the picked times: [{"starts_at": ..., "place": "online" or "in_person", "minutes": 60}]
alter table public.session_requests drop constraint if exists session_requests_wanted_times_list; -- removes the rule if it is already there (so this file can run twice)
alter table public.session_requests add constraint session_requests_wanted_times_list -- the rule:
  check (wanted_times is null or (jsonb_typeof(wanted_times) = 'array' and jsonb_array_length(wanted_times) between 1 and 3)); -- a list of 1 to 3 times, or none

-- Saves up to 3 picked times on the family's own open request, after
-- checking each is still free and allowed in the place picked.
create or replace function public.add_request_wanted_times( -- takes:
  p_request uuid, -- the request,
  p_wanted jsonb, -- the picked times: [{"starts_at": "...", "place": "online" or "in_person"}]
  p_minutes integer -- how long the session would be
) returns integer -- how many times were saved
language plpgsql security definer -- saves past the access rules; checks who is asking below
set search_path = '' -- only fully named tables, for safety
as $$ -- the steps
declare -- working values
  r public.session_requests; -- the request
  v_item jsonb; -- one picked time
  v_at timestamptz; -- its start
  v_place text; -- its place
  v_clean jsonb := '[]'::jsonb; -- the checked times
begin -- start
  select * into r from public.session_requests where id = p_request for update; -- the request, held
  if r.id is null or r.created_by is distinct from (select auth.uid()) or not (private.is_family_of(r.student_id) or private.can_book_for(r.student_id)) then -- not their own request:
    raise exception 'Request not found.' using errcode = '42501'; -- plain message
  end if; -- end of the check
  if r.status <> 'open' or r.wanted_times is not null then -- already offered, closed, or times already picked:
    raise exception 'Times can no longer be added to this request.' using errcode = '22023'; -- plain message
  end if; -- end of the check
  if (case when jsonb_typeof(p_wanted) is distinct from 'array' then true else jsonb_array_length(p_wanted) not between 1 and 3 end) then -- not a list of 1 to 3:
    raise exception 'Choose one to three times.' using errcode = '22023'; -- plain message
  end if; -- end of the check
  for v_item in select value from jsonb_array_elements(p_wanted) loop -- each picked time:
    begin -- (catches values that cannot be read)
      v_at := (v_item ->> 'starts_at')::timestamptz; -- its start
    exception when others then -- not a time:
      raise exception 'One of the times could not be read. Please choose again.' using errcode = '22023'; -- plain message
    end; -- end of the catch
    v_place := v_item ->> 'place'; -- its place
    if v_place is null or v_place not in ('online', 'in_person') then -- no place:
      raise exception 'Choose online or in person for each time.' using errcode = '22023'; -- plain message
    end if; -- end of the check
    if not exists ( -- not one of the tutor's free times in that place:
      select 1 from public.tutor_free_times(r.student_id, r.tutor_id, r.subject, p_minutes, -- the tutor's free times
        (v_at at time zone 'Australia/Adelaide')::date - 1, (v_at at time zone 'Australia/Adelaide')::date + 1) f -- around that day
      where f.starts_at = v_at and case when v_place = 'online' then f.online else f.in_person end -- at that time, in that place
    ) then -- (end of the condition)
      raise exception '% is no longer free %. Please choose another time.', private.when_text(v_at), case when v_place = 'online' then 'online' else 'in person' end using errcode = '23514'; -- plain message
    end if; -- end of the check
    v_clean := v_clean || jsonb_build_array(jsonb_build_object('starts_at', v_at, 'place', v_place, 'minutes', p_minutes)); -- adds the checked time
  end loop; -- next time
  update public.session_requests set wanted_times = v_clean where id = r.id; -- saves them
  return jsonb_array_length(v_clean); -- how many
end; -- finish
$$; -- end of the function
revoke all on function public.add_request_wanted_times(uuid, jsonb, integer) from public, anon; -- not for signed-out visitors
grant execute on function public.add_request_wanted_times(uuid, jsonb, integer) to authenticated; -- signed-in people (the checks inside limit it)

-- ===========================================================================
-- 4. The Requests list also gives the picked times
-- ===========================================================================
drop function if exists public.list_session_requests(); -- removes the old version (its columns change)
create or replace function public.list_session_requests() -- no inputs
returns table ( -- one row per request:
  id uuid, student_id uuid, student_name text, kind text, subject text, tutor_id uuid, tutor_name text, -- the request, student, kind, subject and tutor,
  event_on date, event_label text, wants text, note text, status text, staff_note text, -- the date, label, what they want, notes and status,
  created_at timestamptz, offered_booking_id uuid, offered_status public.booking_status, -- when, and any time offered,
  wanted_times jsonb -- and the times the family picked
)
language sql stable security definer -- reads past the access rules, only what the person may see
set search_path = '' -- only fully named tables, for safety
as $$ -- the list
  select r.id, r.student_id, s.full_name, r.kind, r.subject, r.tutor_id, a.full_name, -- each request's details,
         r.event_on, r.event_label, r.wants, r.note, r.status, r.staff_note, -- (more details)
         r.created_at, r.offered_booking_id, b.status, r.wanted_times -- (and the rest)
  from public.session_requests r -- from the requests
  join public.students s on s.id = r.student_id -- with their students
  left join public.accounts a on a.id = r.tutor_id -- and tutors
  left join public.bookings b on b.id = r.offered_booking_id -- and any booking offered
  where private.is_admin() -- CLG admins see all,
     or private.can_book_for(r.student_id) -- families see their own,
     or (r.tutor_id = (select auth.uid()) and private.has_role('tutor') and private.has_aal2() and private.is_tutor_of(r.student_id)) -- and tutors see their own students'
  order by r.status not in ('open', 'offered'), r.created_at -- open ones first, oldest first
$$; -- end of the function
revoke all on function public.list_session_requests() from public, anon; -- not for signed-out visitors
grant execute on function public.list_session_requests() to authenticated; -- signed-in people (the rules inside limit it)
