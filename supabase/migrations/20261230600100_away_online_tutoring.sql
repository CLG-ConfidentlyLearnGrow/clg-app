-- Summary: a tutor's time off can be full time off, or time off from
-- in-person sessions while still tutoring online (Carla, 30 Dec 2026: "When
-- tutors take time off, they need to tick if it is complete all time off,
-- or if they are still available to do online tutoring during that time -
-- can either be with the same availability or different availability to
-- their usual").
--
-- Module: scheduling (it owns away_dates, sessions and the session checks).
-- What changes:
--   1. away_dates gets two new details for a tutor's own entry: whether
--      they are still available online (online_ok), and whether that is in
--      their usual online times or in different times (online_hours).
--   2. A new table, away_online_times, keeps the different times (day of
--      the week, start and end). Only the tutor and CLG's admins can see
--      them, and they are only written through add_away_dates.
--   3. private.away_online_fits says whether one session fits a tutor's
--      online offer (online, and inside the right hours). private.away_blocks
--      says whether anyone's away dates stop a session at a given time.
--   4. Every check that used to treat any away date as "nobody can have a
--      session that day" now uses away_blocks: making weekly sessions,
--      one-off sessions, make-up times and moved sessions. The tutor's free
--      times for a make-up also include their different online hours.
--   5. After the tutor's 2 hours to fix a mistake, CLG is told only about
--      sessions that do not fit (in-person sessions, or online sessions
--      outside the hours). Online sessions that fit stay booked and are not
--      listed under Sessions > Away dates.
--
-- Safe to run more than once. Run after every earlier scheduling file.

-- ===========================================================================
-- 1. New details on away_dates
-- ===========================================================================
alter table public.away_dates add column if not exists online_ok boolean not null default false; -- true when the tutor can still tutor online during the time off
alter table public.away_dates add column if not exists online_hours text; -- 'usual' (their usual online times) or 'different' (the times in away_online_times)
alter table public.away_dates drop constraint if exists away_dates_online_hours_check; -- removes the rule below if it is already there (so this file can run twice)
alter table public.away_dates add constraint away_dates_online_hours_check -- the rule for the new details:
  check ( -- (the condition)
    (online_ok and tutor_id is not null and online_hours in ('usual', 'different')) -- online during time off is only for a tutor, with the kind of hours chosen,
    or (not online_ok and online_hours is null) -- and full time off has no hours.
  ); -- end of the rule

-- ===========================================================================
-- 2. The different online times
-- ===========================================================================
create table if not exists public.away_online_times ( -- one weekly time the tutor can tutor online during their time off:
  id uuid primary key default gen_random_uuid(), -- its own id
  away_id uuid not null references public.away_dates (id) on delete cascade, -- the time off it belongs to (removed with it)
  weekday smallint not null check (weekday between 1 and 7), -- the day of the week (1 Monday to 7 Sunday)
  starts_at time not null, -- the start time (Adelaide time, like the rest of Sessions)
  ends_at time not null, -- the end time
  check (ends_at > starts_at) -- it must end after it starts
); -- end of the table
create index if not exists away_online_times_away on public.away_online_times (away_id, weekday); -- finds one entry's times for a day quickly

alter table public.away_online_times enable row level security; -- access rules switched on
revoke all on public.away_online_times from anon; -- signed-out visitors get nothing
revoke insert, update, delete, truncate on public.away_online_times from authenticated; -- only written through add_away_dates
grant select on public.away_online_times to authenticated; -- signed-in people may read (the rule below limits which rows)

drop trigger if exists audit on public.away_online_times; -- removes the history trigger if it is already there (so this file can run twice)
create trigger audit after insert or update or delete on public.away_online_times -- keeps a history of every change,
  for each row execute function private.audit_change(); -- like every other table

-- Whoever can see the time off can see its online times. The check runs the
-- away_dates rule for them, so a tutor sees their own and admins see all.
drop policy if exists "see online times of visible time off" on public.away_online_times; -- removes the rule if it is already there
create policy "see online times of visible time off" on public.away_online_times -- the reading rule:
  for select to authenticated using ( -- signed-in people see a row when
    exists (select 1 from public.away_dates a where a.id = away_id) -- they can see the time off it belongs to.
  ); -- end of the rule

-- ===========================================================================
-- 3. Does a session fit the tutor's online offer? Does anything block it?
-- ===========================================================================
-- True when a session on p_day from p_start for p_minutes, delivered as
-- p_delivery, is allowed during one tutor time off entry: the entry says
-- the tutor is still tutoring online, the session is online, it ends on the
-- same day, and it sits inside the tutor's usual online times or inside
-- the different times they entered.
create or replace function private.away_online_fits( -- takes:
  p_away uuid, -- the time off entry,
  p_day date, -- the session's day (the student's local date),
  p_start time, -- the start time (the student's local time),
  p_minutes integer, -- how long it is,
  p_delivery public.session_delivery -- and where it happens
) returns boolean -- hands back yes or no
language sql stable security definer -- reads the entry and the tutor's times whoever asks
set search_path = '' -- only fully named tables, for safety
as $$ -- the check
  select coalesce(( -- no entry found counts as no:
    select a.online_ok -- the tutor is still tutoring online,
      and p_delivery = 'online' -- the session is online,
      and p_start::interval + make_interval(mins => p_minutes) <= interval '24 hours' -- it ends on the same day,
      and case a.online_hours -- and it fits the hours:
        when 'usual' then exists ( -- their usual online times:
          select 1 from public.tutor_availability av -- any usual available time
          where av.tutor_id = a.tutor_id -- of this tutor,
            and av.online -- that is for online sessions,
            and av.weekday = extract(isodow from p_day)::smallint -- on that day of the week,
            and av.starts_at <= p_start -- starting at or before the session,
            and av.ends_at >= p_start + make_interval(mins => p_minutes)) -- and ending at or after it.
        when 'different' then exists ( -- or the different times they entered:
          select 1 from public.away_online_times t -- any of those times
          where t.away_id = a.id -- for this entry,
            and t.weekday = extract(isodow from p_day)::smallint -- on that day of the week,
            and t.starts_at <= p_start -- starting at or before the session,
            and t.ends_at >= p_start + make_interval(mins => p_minutes)) -- and ending at or after it.
        else false end -- (anything else does not fit)
    from public.away_dates a -- from the time off entries
    where a.id = p_away -- this one
  ), false) -- (end of the check)
$$; -- end of the function
revoke all on function private.away_online_fits(uuid, date, time, integer, public.session_delivery) from public; -- only used inside other functions
grant execute on function private.away_online_fits(uuid, date, time, integer, public.session_delivery) to authenticated, service_role; -- to_do_counts runs as the caller, so it needs this

-- True when away dates stop a session: the student is away that day, or
-- the tutor has time off that day and the session does not fit their
-- online offer.
create or replace function private.away_blocks( -- takes:
  p_tutor uuid, -- the tutor,
  p_student uuid, -- the student,
  p_day date, -- the session's day (the student's local date),
  p_start time, -- the start time (the student's local time),
  p_minutes integer, -- how long it is,
  p_delivery public.session_delivery -- and where it happens
) returns boolean -- hands back yes or no
language sql stable security definer -- reads everyone's away dates whoever asks
set search_path = '' -- only fully named tables, for safety
as $$ -- the check
  select exists ( -- any away entry that stops it:
    select 1 from public.away_dates a -- the away entries
    where p_day between a.from_date and a.to_date -- covering that day,
      and (a.student_id = p_student -- for the student (always stops it),
           or (a.tutor_id = p_tutor -- or for the tutor,
               and not private.away_online_fits(a.id, p_day, p_start, p_minutes, p_delivery))) -- unless the session fits their online offer.
  ) -- end of the check
$$; -- end of the function
revoke all on function private.away_blocks(uuid, uuid, date, time, integer, public.session_delivery) from public; -- only used inside other functions

-- The tutor's online offer in words, for notices and lists, such as
-- "Still tutoring online in their usual online times" or
-- "Still tutoring online: Mon 4:00pm to 6:00pm; Wed 3:30pm to 5:00pm".
-- Nothing for full time off.
create or replace function private.away_online_text(p_away uuid) -- takes the time off entry
returns text -- hands back the words (or nothing)
language sql stable security definer -- reads the entry and its times whoever asks
set search_path = '' -- only fully named tables, for safety
as $$ -- the words
  select case -- depends on the kind of time off:
    when not a.online_ok then null -- full time off: no words
    when a.online_hours = 'usual' then 'Still tutoring online in their usual online times' -- their usual online times
    else 'Still tutoring online: ' || coalesce(( -- the different times, listed:
      select string_agg( -- joins each time:
        (array['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'])[t.weekday] -- the short day name,
        || ' ' || lower(to_char(t.starts_at, 'FMHH12:MIam')) -- the start time,
        || ' to ' || lower(to_char(t.ends_at, 'FMHH12:MIam')), -- and the end time,
        '; ' order by t.weekday, t.starts_at) -- separated by semicolons, Monday first
      from public.away_online_times t where t.away_id = a.id), 'no times entered') -- from this entry's times
    end -- end of the choice
  from public.away_dates a -- from the time off entries
  where a.id = p_away -- this one
$$; -- end of the function
revoke all on function private.away_online_text(uuid) from public; -- only used inside other functions

-- ===========================================================================
-- 4. Adding away dates: full time off, or still tutoring online
-- ===========================================================================
-- The old six-input version is replaced by the one below (three new inputs
-- at the end, so older callers that leave them out still work).
drop function if exists public.add_away_dates(uuid, uuid, date, date, text, text); -- removes the old version

-- Add away dates for a tutor (p_student empty) or a student (p_tutor empty).
-- A family's dates cancel sessions straight away and the function hands
-- back how many. A tutor's dates wait 2 hours (hands back 0); until then
-- the tutor can remove them, and nothing is sent.
-- For a tutor's own dates: p_online_ok says they can still tutor online,
-- p_online_hours is 'usual' or 'different', and p_online_times lists the
-- different times as [{"weekday":1,"starts_at":"16:00","ends_at":"18:00"}].
create or replace function public.add_away_dates( -- takes:
  p_tutor uuid, -- the tutor (for a tutor's own time off),
  p_student uuid, -- or the student (for a student's away dates),
  p_from date, -- the first day,
  p_to date, -- the last day,
  p_reason text default null, -- the reason (optional),
  p_tutor_offer text default null, -- other times the tutor can offer instead (optional),
  p_online_ok boolean default false, -- whether the tutor can still tutor online,
  p_online_hours text default null, -- 'usual' or 'different' (only when still tutoring online),
  p_online_times jsonb default null -- the different times (only for 'different')
) returns integer -- how many sessions were cancelled straight away
language plpgsql security definer -- writes away dates for them; checks who is asking below
set search_path = '' -- only fully named tables, for safety
as $$ -- the steps
declare -- working values:
  v_id uuid; -- the new entry's id
  v_online boolean := coalesce(p_online_ok, false); -- whether the tutor is still tutoring online (no if not given)
  v_t jsonb; -- one different time
  v_day smallint; -- its day of the week
  v_start time; -- its start
  v_end time; -- its end
begin -- start
  if (p_tutor is null) = (p_student is null) then -- both or neither chosen:
    raise exception 'Choose a tutor or a student' using errcode = '22023'; -- plain message
  end if; -- end of the check
  if p_tutor is not null and not ( -- a tutor's dates, unless it is
    private.is_admin() or (p_tutor = (select auth.uid()) and private.has_role('tutor') and private.has_aal2()) -- an admin, or the tutor with two-step sign-in:
  ) then -- (end of the condition)
    raise exception 'You can only add your own away dates' using errcode = '42501'; -- plain message
  end if; -- end of the check
  if p_student is not null and not private.can_book_for(p_student) then -- a student's dates, from someone who cannot book for them:
    raise exception 'You can only add away dates for your own children' using errcode = '42501'; -- plain message
  end if; -- end of the check
  if p_from is null or p_to is null or p_to < p_from then -- dates missing or out of order:
    raise exception 'Choose a first and last date, in order' using errcode = '22023'; -- plain message
  end if; -- end of the check
  if p_to < current_date then -- already over:
    raise exception 'Those dates have passed' using errcode = '22023'; -- plain message
  end if; -- end of the check
  if p_to > p_from + 366 then -- more than a year:
    raise exception 'Away dates can cover up to a year' using errcode = '22023'; -- plain message
  end if; -- end of the check

  -- The online choice (tutors only).
  if v_online and p_student is not null then -- online during time off chosen for a student:
    raise exception 'Online tutoring during time off is only for a tutor''s own time off' using errcode = '22023'; -- plain message
  end if; -- end of the check
  if v_online and coalesce(p_online_hours, '') not in ('usual', 'different') then -- no kind of hours chosen:
    raise exception 'Choose whether you will tutor online in your usual times or in different times' using errcode = '22023'; -- plain message
  end if; -- end of the check
  if v_online and p_online_hours = 'usual' and not exists ( -- usual times chosen, but the tutor has none for online:
    select 1 from public.tutor_availability av where av.tutor_id = p_tutor and av.online -- any usual online time
  ) then -- (end of the condition)
    raise exception 'You have no usual online times saved under Hours and availability. Choose different times and enter them.' using errcode = '22023'; -- plain message
  end if; -- end of the check
  if v_online and p_online_hours = 'different' and (case -- different times chosen, but:
    when jsonb_typeof(p_online_times) is distinct from 'array' then true -- none were sent,
    else jsonb_array_length(p_online_times) = 0 end) -- or the list is empty:
  then -- (end of the condition)
    raise exception 'Add at least one day and time you can tutor online' using errcode = '22023'; -- plain message
  end if; -- end of the check
  if v_online and p_online_hours = 'different' and jsonb_array_length(p_online_times) > 21 then -- far too many times:
    raise exception 'Please enter up to 21 online times' using errcode = '22023'; -- plain message
  end if; -- end of the check

  insert into public.away_dates ( -- saves the entry:
    tutor_id, student_id, from_date, to_date, reason, tutor_offer, created_by, applies_at, online_ok, online_hours -- these details
  ) values ( -- with:
    p_tutor, p_student, greatest(p_from, current_date), p_to, nullif(left(trim(p_reason), 300), ''), -- who, when (from today at the earliest) and why,
    case when p_tutor is not null then nullif(left(trim(p_tutor_offer), 500), '') end, -- the tutor's offer (tutors only),
    (select auth.uid()), -- who entered it,
    case when p_tutor is not null then now() + interval '2 hours' else now() end, -- when it takes effect (2 hours later for a tutor),
    v_online, -- whether still tutoring online,
    case when v_online then p_online_hours end -- and which hours (only when online).
  ) returning id into v_id; -- keeps the new id

  -- The different online times, each checked.
  if v_online and p_online_hours = 'different' then -- only for different times:
    for v_t in select value from jsonb_array_elements(p_online_times) loop -- each time sent:
      begin -- (catches times that cannot be read)
        v_day := (v_t ->> 'weekday')::smallint; -- the day of the week,
        v_start := (v_t ->> 'starts_at')::time; -- the start,
        v_end := (v_t ->> 'ends_at')::time; -- and the end.
      exception when others then -- a value that is not a day or a time:
        raise exception 'One of the online times could not be read. Please check each day and time.' using errcode = '22023'; -- plain message
      end; -- end of the catch
      if v_day is null or v_day not between 1 and 7 or v_start is null or v_end is null then -- missing parts:
        raise exception 'Choose a day, a start time and an end time for each online time' using errcode = '22023'; -- plain message
      end if; -- end of the check
      if v_end <= v_start then -- ends before it starts:
        raise exception 'Each online time must end after it starts' using errcode = '22023'; -- plain message
      end if; -- end of the check
      if extract(minute from v_start)::integer % 15 <> 0 or extract(minute from v_end)::integer % 15 <> 0 then -- not on a quarter hour:
        raise exception 'Online times start and end on the hour, or at 15, 30 or 45 minutes past' using errcode = '22023'; -- plain message
      end if; -- end of the check
      insert into public.away_online_times (away_id, weekday, starts_at, ends_at) -- saves the time
      values (v_id, v_day, v_start, v_end); -- for this entry
    end loop; -- next time
  end if; -- end of the different times

  if p_student is not null then -- a student's dates:
    return private.apply_away_entry(v_id); -- cancel their sessions now, and say how many
  end if; -- end of the student part
  return 0; -- a tutor's dates take effect in 2 hours
end; -- finish
$$; -- end of the function
revoke all on function public.add_away_dates(uuid, uuid, date, date, text, text, boolean, text, jsonb) from public, anon; -- not for signed-out visitors
grant execute on function public.add_away_dates(uuid, uuid, date, date, text, text, boolean, text, jsonb) to authenticated; -- signed-in people (the checks inside limit it)

-- ===========================================================================
-- 5. After the tutor's 2 hours: tell CLG only about sessions that do not fit
-- ===========================================================================
create or replace function private.apply_away_entry(p_id uuid) -- one away entry
returns integer -- how many sessions were cancelled (always 0 for a tutor's entry)
language plpgsql security definer -- changes sessions for them
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the code
declare -- working values
  v_a public.away_dates; -- the away entry
  v_count integer; -- how many sessions it affects
  v_tutor text; -- the tutor's name
  v_list text; -- the sessions affected, as text for the notice
  v_online text; -- the tutor's online offer in words (if any)
begin -- start
  select * into v_a from public.away_dates where id = p_id for update; -- reads the entry and holds it
  if v_a.id is null or v_a.applied_at is not null then -- gone, or already applied:
    return 0; -- nothing to do
  end if; -- end of the check
  update public.away_dates set applied_at = now() where id = p_id; -- marks it applied, so it runs only once

  -- A student's own away dates: their sessions are cancelled straight away, as before.
  if v_a.student_id is not null then -- for a student's entry:
    with c as ( -- cancels their booked sessions on those dates:
      update public.sessions x -- the sessions
      set status = 'cancelled', cancelled_at = v_a.created_at, cancelled_by = v_a.created_by, -- cancelled from when the dates were entered (full credit for early notice),
          cancelled_by_role = 'family', cancel_reason_kind = 'away', -- by the family, because they are away,
          cancel_reason = left(coalesce('Away: ' || nullif(trim(v_a.reason), ''), 'Away'), 500) -- with the reason they gave
      from public.students s -- (with the student, for their time zone)
      where s.id = x.student_id -- matched to the session's student
        and x.status = 'scheduled' -- only sessions still booked
        and x.starts_at > now() -- only ones still to come
        and x.student_id = v_a.student_id -- only this student's
        and (x.starts_at at time zone private.state_timezone(s.state))::date between v_a.from_date and v_a.to_date -- only on the away dates (local time)
      returning x.id -- each one cancelled
    ) -- (end of the cancel step)
    select count(*) into v_count from c; -- how many
    return v_count; -- hands it back
  end if; -- end of the student part

  -- A tutor's time off: nothing is cancelled; the admins are told which
  -- sessions need sorting out. Online sessions that fit the tutor's online
  -- offer stay as they are and are not listed.
  select count(*), string_agg(s.full_name || ' ' || private.when_text(x.starts_at), '; ' order by x.starts_at) -- how many, and each student and time,
    into v_count, v_list -- kept for the notice
  from public.sessions x join public.students s on s.id = x.student_id -- from the sessions, with their students
  cross join lateral (select x.starts_at at time zone private.state_timezone(s.state) as at_local) l -- the session's start on the student's clock
  where x.status = 'scheduled' and x.starts_at > now() and x.tutor_id = v_a.tutor_id -- this tutor's booked sessions still to come
    and l.at_local::date between v_a.from_date and v_a.to_date -- on the away dates (local time)
    and not private.away_online_fits(v_a.id, l.at_local::date, l.at_local::time, -- that do not fit the online offer
          (extract(epoch from x.ends_at - x.starts_at) / 60)::integer, x.delivery); -- (by length and place)
  if v_count > 0 then -- if any are affected:
    select full_name into v_tutor from public.accounts where id = v_a.tutor_id; -- the tutor's name
    v_online := private.away_online_text(v_a.id); -- the online offer in words (if any)
    perform private.notify_admins('Tutor away: ' || coalesce(v_tutor, 'a tutor'), -- tells the owner and Operations admins:
      coalesce(v_tutor, 'A tutor') || ' is away ' || to_char(v_a.from_date, 'FMDD Mon') -- who is away and from when,
      || case when v_a.to_date <> v_a.from_date then ' to ' || to_char(v_a.to_date, 'FMDD Mon') else '' end -- to when,
      || coalesce(' (' || v_online || ', so online sessions in those times stay booked)', '') -- whether they still tutor online,
      || '. ' || v_count || ' booked session' || case when v_count = 1 then ' falls' else 's fall' end || ' on these dates' -- how many,
      || case when v_a.online_ok then ' and ' || case when v_count = 1 then 'does' else 'do' end || ' not fit their online times' else '' end -- (that do not fit the online offer),
      || ': ' || v_list || '. ' -- which sessions,
      || 'Nothing has been cancelled. Offer each family another time or tutor' -- what to do,
      || case when v_a.online_ok then ', or an online session in the tutor''s online times' else '' end -- (or online with the same tutor),
      || ', or cancel the session, under Sessions > Away dates.' -- or cancel,
      || coalesce(' The tutor can offer instead: ' || nullif(trim(v_a.tutor_offer), '') || '.', '')); -- and what the tutor offered (if anything)
  end if; -- end of the notice
  return 0; -- nothing was cancelled
end; -- end of the code
$$; -- end of the function
revoke all on function private.apply_away_entry(uuid) from public; -- inside use only

-- The tutor time off entry a session falls in and does not fit (for the
-- admin list, the to-do number and "Cancel session").
create or replace function private.tutor_away_entry_for(p_session uuid) -- one session
returns uuid -- the tutor away entry it falls in (none if it does not, or if it fits the online offer)
language sql stable security definer -- reads sessions and away dates
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the code
  select a.id -- the away entry
  from public.sessions x -- from the session
  join public.students s on s.id = x.student_id -- with its student (for their time zone)
  cross join lateral (select x.starts_at at time zone private.state_timezone(s.state) as at_local) l -- the start on the student's clock
  join public.away_dates a on a.tutor_id = x.tutor_id -- and the tutor's away entries
  where x.id = p_session -- this session
    and x.status = 'scheduled' and x.starts_at > now() -- still booked and still to come
    and a.applied_at is not null -- the tutor's 2 hours to fix a mistake are over
    and l.at_local::date between a.from_date and a.to_date -- on the away dates (local time)
    and not private.away_online_fits(a.id, l.at_local::date, l.at_local::time, -- and not fitting the online offer
          (extract(epoch from x.ends_at - x.starts_at) / 60)::integer, x.delivery) -- (by length and place)
  order by a.created_at -- the earliest entry first
  limit 1; -- just one
$$; -- end of the function
revoke all on function private.tutor_away_entry_for(uuid) from public; -- inside use only
grant execute on function private.tutor_away_entry_for(uuid) to authenticated, service_role; -- to_do_counts runs as the caller, so it needs this

-- The admin list gains one column: the tutor's online offer in words.
drop function if exists public.tutor_away_sessions(); -- removes the old version (its columns change)
create or replace function public.tutor_away_sessions() -- no inputs
returns table ( -- one row per session to sort out:
  session_id uuid, starts_at timestamptz, ends_at timestamptz, -- the session and its time,
  student_name text, tutor_name text, subject text, -- who and what,
  away_from date, away_to date, reason text, tutor_offer text, -- the away dates, the reason and the tutor's offer,
  delivery public.session_delivery, online_text text -- where the session happens, and the tutor's online offer in words (if any)
) -- (end of the function header)
language plpgsql stable security definer -- reads sessions and away dates for them; checks who is asking below
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the code
begin -- start
  if not private.is_admin() then -- only the owner and Operations admins
    raise exception 'Only CLG admins can see this list' using errcode = '42501'; -- plain message for anyone else
  end if; -- end of the check
  return query -- hands back:
    select x.id, x.starts_at, x.ends_at, s.full_name, t.full_name, x.subject, -- each session, its time, student, tutor and subject,
           a.from_date, a.to_date, a.reason, a.tutor_offer, -- the away entry it falls in,
           x.delivery, private.away_online_text(a.id) -- where it happens, and the online offer
    from public.sessions x -- from the sessions
    join public.students s on s.id = x.student_id -- with their students
    join public.accounts t on t.id = x.tutor_id -- and tutors
    join public.away_dates a on a.id = private.tutor_away_entry_for(x.id) -- and the away entry (only sessions in one that do not fit)
    where x.status = 'scheduled' and x.starts_at > now() -- still booked and still to come
    order by x.starts_at; -- soonest first
end; -- end of the code
$$; -- end of the function
revoke all on function public.tutor_away_sessions() from public, anon; -- not for signed-out visitors
grant execute on function public.tutor_away_sessions() to authenticated; -- signed-in people (the check is inside)

-- ===========================================================================
-- 6. The tutor's free times for a make-up include their online hours
-- ===========================================================================
-- Same as before (the tutor's usual times for the same kind of place), plus:
-- during time off with different online hours, an online make-up inside
-- those hours counts as free. (Whether time off stops it is checked by
-- makeup_time_problem.)
create or replace function private.makeup_tutor_free( -- takes:
  p_session public.sessions, -- the cancelled session,
  p_at timestamptz -- and the time to check
) returns boolean -- true when the tutor is available then
language sql stable security definer -- reads the tutor's availability whoever asks
set search_path = '' -- only fully named tables, for safety
as $$ -- the check
  with z as ( -- the time on the student's clock:
    select (p_at at time zone coalesce(private.state_timezone(st.state), 'Australia/Adelaide')) as at_local -- the start, in the student's time zone (Adelaide if missing)
    from public.students st where st.id = p_session.student_id -- for this student
  ) -- end of the time
  select exists ( -- any usual available time that fits:
    select 1 -- (a match)
    from public.tutor_availability av cross join z -- the tutor's available times
    where av.tutor_id = p_session.tutor_id -- this tutor's,
      and av.weekday = extract(isodow from z.at_local)::smallint -- on that day of the week (Monday 1 to Sunday 7),
      and av.starts_at <= z.at_local::time -- starting at or before the new time,
      and av.ends_at >= (z.at_local + (p_session.ends_at - p_session.starts_at))::time -- and ending at or after it finishes,
      and (z.at_local + (p_session.ends_at - p_session.starts_at))::date = z.at_local::date -- (on the same day),
      and case p_session.delivery::text -- for the same kind of place:
            when 'online' then av.online -- online needs an online time,
            when 'home' then av.home_visits -- a home visit needs a home-visit time,
            else av.in_person end -- a library needs an in-person time
  ) or exists ( -- or a time off entry whose online times fit:
    select 1 -- (a match)
    from public.away_dates a cross join z -- the tutor's time off
    where a.tutor_id = p_session.tutor_id -- this tutor's,
      and a.online_ok -- still tutoring online,
      and z.at_local::date between a.from_date and a.to_date -- covering that day,
      and private.away_online_fits(a.id, z.at_local::date, z.at_local::time, -- and the make-up fits the online offer
            (extract(epoch from p_session.ends_at - p_session.starts_at) / 60)::integer, p_session.delivery) -- (by length and place)
  ) -- end of the check
$$; -- end of the function
revoke all on function private.makeup_tutor_free(public.sessions, timestamptz) from public; -- only used inside other functions

-- ===========================================================================
-- 7. Every other away check uses away_blocks (edited in place)
-- ===========================================================================
-- These functions have been changed by other update files over time, so
-- only the away check is swapped, keeping everything else as it is now.
do $$ -- a one-off block
declare -- working values
  v_def text; -- one function's code
  v_old text; -- the away check to swap out
  v_new text; -- what replaces it
  r record; -- one function to change
begin -- start
  for r in select * from (values -- each function, the old check and the new one:
    ( -- weekly sessions skip away dates, unless the tutor's online offer fits:
      'private.make_sessions(uuid, date)', -- the weekly session maker,
      E'    and not exists (\n      select 1 from public.away_dates a\n      where (a.tutor_id = v_b.tutor_id or a.student_id = v_b.student_id)\n        and d::date between a.from_date and a.to_date\n    )', -- its old away check,
      E'    and not private.away_blocks(v_b.tutor_id, v_b.student_id, d::date, v_b.start_time, v_b.minutes, v_b.delivery) -- skips away dates (an online session in the tutor''s online offer still goes ahead)'
    ), ( -- one-off sessions:
      'public.offer_one_off(uuid, uuid, date, time, integer, public.session_delivery, uuid, text)', -- the one-off session offer,
      E'  if exists (select 1 from public.away_dates a\n             where (a.tutor_id = v_tutor or a.student_id = v_r.student_id) and p_date between a.from_date and a.to_date) then', -- its old away check,
      E'  if private.away_blocks(v_tutor, v_r.student_id, p_date, p_start, p_minutes, p_delivery) then -- away that day (an online session in the tutor''s online offer is fine)'
    ), ( -- make-up times:
      'private.makeup_time_problem(public.sessions, timestamptz, interval)', -- the make-up time check,
      E'  if exists ( -- the tutor or the student is away that day:\n    select 1 from public.away_dates a -- any away dates\n    where (a.tutor_id = p_session.tutor_id or a.student_id = p_session.student_id) -- for the same tutor or student,\n      and v_local::date between a.from_date and a.to_date -- covering that day\n  ) then -- (end of the condition)',
      E'  if private.away_blocks(p_session.tutor_id, p_session.student_id, v_local::date, v_local::time, (extract(epoch from v_length) / 60)::integer, p_session.delivery) then -- the tutor or the student is away that day (an online session in the tutor''s online offer is fine)'
    ), ( -- moved sessions:
      'private.move_time_problem(public.sessions, timestamptz, interval)', -- the moved-session check,
      E'  if exists ( -- the tutor or the student is away that day:\n    select 1 from public.away_dates a -- any away dates\n    where (a.tutor_id = p_session.tutor_id or a.student_id = p_session.student_id) -- for the same tutor or student,\n      and v_local::date between a.from_date and a.to_date -- covering that day\n  ) then -- (end of the condition)',
      E'  if private.away_blocks(p_session.tutor_id, p_session.student_id, v_local::date, v_local::time, (extract(epoch from v_length) / 60)::integer, p_session.delivery) then -- the tutor or the student is away that day (an online session in the tutor''s online offer is fine)'
    ) -- (end of the last one)
  ) as t(fn, old_text, new_text) loop -- (end of the list) each one:
    if to_regprocedure(r.fn) is null then -- not there:
      raise exception '% is missing. Run the earlier scheduling update files first.', r.fn; -- stops with a plain message
    end if; -- end of the check
    v_def := replace(pg_get_functiondef(r.fn::regprocedure), chr(13), ''); -- reads its current code (without Windows line endings from pasting)
    if strpos(v_def, 'private.away_blocks(') > 0 then -- already changed:
      continue; -- nothing to do for this one
    end if; -- end of the check
    if strpos(v_def, r.old_text) = 0 then -- the away check has changed since this file was written:
      raise exception '% has changed since this update was written. Ask for an updated file.', r.fn; -- stops, so nothing half-changes
    end if; -- end of the check
    execute replace(v_def, r.old_text, r.new_text); -- saves the function with the new check
  end loop; -- next function
end; -- finish
$$; -- end of the block
