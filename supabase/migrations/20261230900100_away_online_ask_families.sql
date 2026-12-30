-- Summary: when a tutor takes time off but is still tutoring online, each
-- family with an in-person session on those days is asked first whether
-- they would like it online with the same tutor (Carla, 30 Dec 2026: "If
-- tutors say away but still available online, a request gets sent to their
-- current in-person students to agree to online sessions or agree to the
-- cancellation and give them a space to ask for a different time (only
-- after they say no to the online tutoring with the same tutor)").
--
-- Module: scheduling (it owns sessions, away dates and session requests).
-- Run after 20261230600100_away_online_tutoring.sql. Safe to run twice.
--
-- How it works:
--   1. After the tutor's 2 hours to fix a mistake, every booked in-person
--      session (library, home or school) on those days whose same time fits
--      the tutor's online times gets an "online offer" (one per session),
--      and the family gets a notice. This only happens when the session is
--      far enough away for the family to answer (the answer-by time is the
--      "change waiting" setting before the session, 24 hr to start, and the
--      family gets at least 12 hr).
--   2. The family answers on Sessions > Overview:
--        * Yes, online with the same tutor: the session becomes an online
--          session at the same time (the Teams job adds a link), and the
--          tutor and CLG are told.
--        * No: the session is cancelled with full credit (as a cancel for
--          the tutor's time off), and the family can ask for a different
--          time in the same step, which goes to CLG's Requests list.
--   3. Not answered by the answer-by time: the session is cancelled with
--      full credit, the family is told and can ask for another time under
--      Sessions > Requests, and CLG is told (Carla chose this on 30 Dec
--      2026; it follows the "change still waiting 24 hr before a session"
--      rule).
--   4. While a family's offer is open the session is not on CLG's
--      "Sessions during tutor away dates" list. In-person sessions whose
--      time does not fit the online times, and sessions too close to ask
--      about, go on that list as before.

-- ===========================================================================
-- 1. The online offers
-- ===========================================================================
create table if not exists public.away_online_offers ( -- one row per in-person session a family is asked about
  session_id uuid primary key references public.sessions (id) on delete cascade, -- the session (once each)
  away_id uuid not null references public.away_dates (id) on delete cascade, -- the tutor's time off it falls in (removed with it)
  student_id uuid not null references public.students (id) on delete cascade, -- the student (for who may answer)
  tutor_id uuid not null references public.accounts (id) on delete cascade, -- the tutor (who is told the answer)
  status text not null default 'open' -- where it is up to:
    check (status in ('open', 'online', 'cancelled', 'expired', 'closed')), -- waiting, moved online, cancelled by the family, not answered in time, or no longer needed
  answer_by timestamptz not null, -- when the family must answer by
  answered_by uuid references public.accounts (id) on delete set null, -- who answered
  answered_at timestamptz, -- when they answered
  note text check (char_length(note) <= 1000), -- the different time the family asked for, if any
  request_id uuid references public.session_requests (id) on delete set null, -- that request, if one was made
  created_at timestamptz not null default now() -- when the family was asked
); -- end of the table
create index if not exists away_online_offers_open on public.away_online_offers (answer_by) where status = 'open'; -- finds offers to expire quickly
create index if not exists away_online_offers_student on public.away_online_offers (student_id) where status = 'open'; -- finds a family's open offers quickly

alter table public.away_online_offers enable row level security; -- access rules switched on
revoke all on public.away_online_offers from anon; -- signed-out visitors get nothing
revoke insert, update, delete, truncate on public.away_online_offers from authenticated; -- only changed through the functions below
grant select on public.away_online_offers to authenticated; -- signed-in people may read (the rule below limits which rows)
drop trigger if exists audit on public.away_online_offers; -- removes the history trigger if it is already there (so this file can run twice)
create trigger audit after insert or update or delete on public.away_online_offers -- keeps a history of every change,
  for each row execute function private.audit_change(); -- like every other table
drop policy if exists "see own online offers" on public.away_online_offers; -- removes the rule if it is already there
create policy "see own online offers" on public.away_online_offers -- the reading rule:
  for select to authenticated using ( -- a signed-in person sees a row when they are
    tutor_id = (select auth.uid()) -- the tutor,
    or private.can_view_student(student_id) -- or can see the student (their family, the student, their tutors and CLG's admins, as for away dates).
  ); -- end of the rule

-- ===========================================================================
-- 2. Is there an open offer for a session? (keeps it off the admin list)
-- ===========================================================================
create or replace function private.away_online_offer_open(p_session uuid) -- takes the session
returns boolean -- yes when the family has not answered yet
language sql stable security definer -- reads the offers whoever asks
set search_path = '' -- only fully named tables, for safety
as $$ -- the check
  select exists (select 1 from public.away_online_offers o where o.session_id = p_session and o.status = 'open') -- an open offer for it
$$; -- end of the function
revoke all on function private.away_online_offer_open(uuid) from public; -- only used inside other functions
grant execute on function private.away_online_offer_open(uuid) to authenticated, service_role; -- to_do_counts runs as the caller and uses tutor_away_entry_for, which uses this

-- The tutor time off entry a session falls in and does not fit, now also
-- leaving out sessions whose family is still being asked about online.
create or replace function private.tutor_away_entry_for(p_session uuid) -- one session
returns uuid -- the tutor away entry it falls in (none if it does not, if it fits the online offer, or if the family is still being asked)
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
    and not private.away_online_offer_open(x.id) -- and the family is not still being asked about online
  order by a.created_at -- the earliest entry first
  limit 1; -- just one
$$; -- end of the function
revoke all on function private.tutor_away_entry_for(uuid) from public; -- inside use only
grant execute on function private.tutor_away_entry_for(uuid) to authenticated, service_role; -- to_do_counts runs as the caller, so it needs this

-- ===========================================================================
-- 3. After the tutor's 2 hours: ask families, then tell CLG about the rest
-- ===========================================================================
create or replace function private.apply_away_entry(p_id uuid) -- one away entry
returns integer -- how many sessions were cancelled (always 0 for a tutor's entry)
language plpgsql security definer -- changes sessions for them
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the code
declare -- working values
  v_a public.away_dates; -- the away entry
  v_count integer; -- how many sessions need CLG
  v_asked integer := 0; -- how many families were asked about online
  v_tutor text; -- the tutor's name
  v_list text; -- the sessions affected, as text for the notice
  v_online text; -- the tutor's online offer in words (if any)
  v_hours integer; -- the "change waiting" time before a session, in hours
  r record; -- one session to ask about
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

  select full_name into v_tutor from public.accounts where id = v_a.tutor_id; -- the tutor's name
  v_online := private.away_online_text(v_a.id); -- the online offer in words (if any)

  -- Still tutoring online: ask each family with an in-person session whose
  -- same time fits the online times, if there is time for them to answer.
  if v_a.online_ok then -- only when the tutor is still tutoring online
    select coalesce(change_cancel_hours, 24) into v_hours from public.scheduling_settings limit 1; -- the "change waiting" setting
    v_hours := coalesce(v_hours, 24); -- 24 hr if the setting is missing
    for r in -- each session to ask about:
      select x.id, x.student_id, x.subject, x.starts_at, s.full_name as student_name -- the session and its student
      from public.sessions x join public.students s on s.id = x.student_id -- from the sessions, with their students
      cross join lateral (select x.starts_at at time zone private.state_timezone(s.state) as at_local) l -- the start on the student's clock
      where x.status = 'scheduled' and x.tutor_id = v_a.tutor_id -- this tutor's booked sessions
        and x.delivery <> 'online' -- in person (library, home or school)
        and x.starts_at > now() + make_interval(hours => v_hours) + interval '12 hours' -- far enough away for the family to answer (at least 12 hr)
        and l.at_local::date between v_a.from_date and v_a.to_date -- on the away dates (local time)
        and private.away_online_fits(v_a.id, l.at_local::date, l.at_local::time, -- whose same time would fit online
              (extract(epoch from x.ends_at - x.starts_at) / 60)::integer, 'online') -- (by length, as an online session)
        and not exists (select 1 from public.away_online_offers o where o.session_id = x.id) -- not asked before
      order by x.starts_at -- soonest first
    loop -- (each one)
      insert into public.away_online_offers (session_id, away_id, student_id, tutor_id, answer_by) -- records the question
      values (r.id, v_a.id, r.student_id, v_a.tutor_id, r.starts_at - make_interval(hours => v_hours)); -- answer by the "change waiting" time before the session
      perform private.add_notice(p.account_id, r.id, null, 'tutor_away', 'Your tutor is away: online instead?', -- tells the family:
        coalesce(v_tutor, 'Your tutor') || ' is away for ' || split_part(r.student_name, ' ', 1) || '''s in-person ' || r.subject || ' session (' -- who is away, and which session,
        || private.when_text(r.starts_at) || '), but can still tutor online at the same time. ' -- that online is possible,
        || 'Please choose under Sessions: online with the same tutor, or cancel it with no charge and ask for a different time. ' -- the choices,
        || 'Please answer by ' || private.when_text(r.starts_at - make_interval(hours => v_hours)) || '. If we do not hear from you by then, the session is cancelled with no charge.', -- and the deadline
        now()) -- now (quiet hours apply)
      from private.session_people(r.student_id, v_a.tutor_id) p -- to the people linked to the session
      where not p.is_tutor; -- except the tutor
      v_asked := v_asked + 1; -- counts it
    end loop; -- next session
  end if; -- end of asking families

  -- The sessions CLG needs to sort out: those that do not fit the online
  -- times and whose family is not being asked about online.
  select count(*), string_agg(s.full_name || ' ' || private.when_text(x.starts_at), '; ' order by x.starts_at) -- how many, and each student and time,
    into v_count, v_list -- kept for the notice
  from public.sessions x join public.students s on s.id = x.student_id -- from the sessions, with their students
  cross join lateral (select x.starts_at at time zone private.state_timezone(s.state) as at_local) l -- the session's start on the student's clock
  where x.status = 'scheduled' and x.starts_at > now() and x.tutor_id = v_a.tutor_id -- this tutor's booked sessions still to come
    and l.at_local::date between v_a.from_date and v_a.to_date -- on the away dates (local time)
    and not private.away_online_fits(v_a.id, l.at_local::date, l.at_local::time, -- that do not fit the online offer
          (extract(epoch from x.ends_at - x.starts_at) / 60)::integer, x.delivery) -- (by length and place)
    and not private.away_online_offer_open(x.id); -- and whose family is not being asked
  if v_count > 0 or v_asked > 0 then -- if anything needs telling:
    perform private.notify_admins('Tutor away: ' || coalesce(v_tutor, 'a tutor'), -- tells the owner and Operations admins:
      coalesce(v_tutor, 'A tutor') || ' is away ' || to_char(v_a.from_date, 'FMDD Mon') -- who is away and from when,
      || case when v_a.to_date <> v_a.from_date then ' to ' || to_char(v_a.to_date, 'FMDD Mon') else '' end -- to when,
      || coalesce(' (' || v_online || ', so online sessions in those times stay booked)', '') -- whether they still tutor online,
      || '.' -- (end of the first sentence)
      || case when v_asked > 0 then ' ' || v_asked || ' famil' || case when v_asked = 1 then 'y has' else 'ies have' end -- how many families were asked,
           || ' been asked to move an in-person session online with the same tutor. You will be told each answer.' else '' end -- and that answers will follow,
      || case when v_count > 0 then ' ' || v_count || ' booked session' || case when v_count = 1 then ' falls' else 's fall' end || ' on these dates' -- how many need CLG,
           || case when v_a.online_ok then ' and ' || case when v_count = 1 then 'does' else 'do' end || ' not fit their online times' else '' end -- (that do not fit the online offer),
           || ': ' || v_list || '. ' -- which sessions,
           || 'Nothing has been cancelled. Offer each family another time or tutor' -- what to do,
           || case when v_a.online_ok then ', or an online session in the tutor''s online times' else '' end -- (or online with the same tutor),
           || ', or cancel the session, under Sessions > Away dates.' else '' end -- or cancel,
      || coalesce(' The tutor can offer instead: ' || nullif(trim(v_a.tutor_offer), '') || '.', '')); -- and what the tutor offered (if anything)
  end if; -- end of the notice
  return 0; -- nothing was cancelled
end; -- end of the code
$$; -- end of the function
revoke all on function private.apply_away_entry(uuid) from public; -- inside use only

-- ===========================================================================
-- 4. Cancelling a session for an online offer (no, or no answer)
-- ===========================================================================
-- Cancels the session as a cancel for the tutor's time off, counted from
-- when the time off was entered, so the family gets full credit and the
-- tutor is not paid for it (the same as "Cancel session" on the admin list).
create or replace function private.cancel_for_online_offer(p_session uuid, p_by uuid, p_reason text) -- takes the session, who cancelled, and the reason the family sees
returns boolean -- yes when it was cancelled
language plpgsql security definer -- changes the session for the database
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the code
declare -- working values
  v_entered timestamptz; -- when the tutor entered the time off
begin -- start
  select a.created_at into v_entered -- when the time off was entered
  from public.away_online_offers o join public.away_dates a on a.id = o.away_id -- from the offer and its time off
  where o.session_id = p_session; -- for this session
  update public.sessions -- cancels the session:
  set status = 'cancelled', cancelled_at = coalesce(v_entered, now()), cancelled_by = p_by, -- from when the time off was entered (full credit), by whoever answered (or nobody),
      cancelled_by_role = 'tutor', cancel_reason_kind = 'away', cancel_reason = left(p_reason, 500) -- for the tutor's time off, with the reason
  where id = p_session and status = 'scheduled'; -- this session, if still booked
  return found; -- whether it was cancelled
end; -- finish
$$; -- end of the function
revoke all on function private.cancel_for_online_offer(uuid, uuid, text) from public; -- inside use only

-- ===========================================================================
-- 5. The family's list of questions to answer
-- ===========================================================================
create or replace function public.my_away_online_offers() -- no inputs
returns table ( -- one row per question:
  session_id uuid, student_name text, subject text, starts_at timestamptz, ends_at timestamptz, -- the session, student, subject and time,
  delivery public.session_delivery, tutor_name text, answer_by timestamptz -- where it is now, the tutor, and the answer-by time
) -- (end of the columns)
language sql stable security definer -- reads past the access rules, only the person's own family
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the list
  select o.session_id, s.full_name, x.subject, x.starts_at, x.ends_at, x.delivery, t.full_name, o.answer_by -- each question's details
  from public.away_online_offers o -- the offers
  join public.sessions x on x.id = o.session_id -- with their sessions
  join public.students s on s.id = o.student_id -- and students
  left join public.accounts t on t.id = o.tutor_id -- and the tutor's name
  where o.status = 'open' and o.answer_by > now() -- still waiting and still in time
    and x.status = 'scheduled' -- the session is still booked
    and private.is_family_of(o.student_id) -- in the person's own family
  order by x.starts_at -- soonest first
$$; -- end of the function
revoke all on function public.my_away_online_offers() from public, anon; -- not for signed-out visitors
grant execute on function public.my_away_online_offers() to authenticated; -- signed-in people (only their own family)

-- ===========================================================================
-- 6. The family answers: online, or cancel (and maybe ask for another time)
-- ===========================================================================
create or replace function public.answer_away_online_offer(p_session uuid, p_choice text, p_note text default null) -- takes the session, 'online' or 'cancel', and a different time wanted (for 'cancel', optional)
returns text -- the choice saved
language plpgsql security definer -- changes the session past the access rules after the checks
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the code
declare -- working values
  o public.away_online_offers; -- the offer
  x public.sessions; -- the session
  v_note text := nullif(left(btrim(coalesce(p_note, '')), 1000), ''); -- the different time wanted, trimmed
  v_student text; -- the student's name
  v_tutor text; -- the tutor's name
  v_when text; -- the session's time in words
  v_request uuid; -- the family's request for another time
begin -- start
  if p_choice is null or p_choice not in ('online', 'cancel') then -- not one of the two choices:
    raise exception 'Please choose online with the same tutor, or cancel the session.' using errcode = '22023'; -- plain message
  end if; -- end of the check
  select * into o from public.away_online_offers where session_id = p_session for update; -- the offer, held
  if o.session_id is null or not private.is_family_of(o.student_id) then -- none, or not their family:
    raise exception 'Session not found.' using errcode = '22023'; -- plain message (does not say whether it exists)
  end if; -- end of the check
  if o.status <> 'open' then -- already answered or closed:
    raise exception 'This question has already been answered.' using errcode = '22023'; -- plain message
  end if; -- end of the check
  if o.answer_by <= now() then -- too late:
    raise exception 'The time to answer has passed. The session has been cancelled with no charge, and you can ask for another time under Sessions > Requests.' using errcode = '22023'; -- plain message
  end if; -- end of the check
  select * into x from public.sessions where id = o.session_id for update; -- the session, held
  if x.id is null or x.status <> 'scheduled' then -- no longer booked:
    update public.away_online_offers set status = 'closed' where session_id = o.session_id; -- closes the question
    raise exception 'This session is no longer booked.' using errcode = '22023'; -- plain message
  end if; -- end of the check
  select full_name into v_student from public.students where id = o.student_id; -- the student's name
  select full_name into v_tutor from public.accounts where id = o.tutor_id; -- the tutor's name
  v_when := private.when_text(x.starts_at); -- the session's time in words

  if p_choice = 'online' then -- yes, online with the same tutor:
    update public.sessions set delivery = 'online', library_id = null where id = x.id; -- the same session, now online (the Teams job adds the link)
    perform private.add_notice(o.tutor_id, x.id, null, 'request_update', 'Session moved online', -- tells the tutor:
      split_part(v_student, ' ', 1) || '''s family chose to have the ' || x.subject || ' session (' || v_when || ') online with you. The Teams link will show on the session.', now()); -- what and when
    perform private.add_notice(p.account_id, x.id, null, 'request_update', 'Session moved online', -- tells the family (everyone linked):
      split_part(v_student, ' ', 1) || '''s ' || x.subject || ' session (' || v_when || ') is now online with ' || coalesce(v_tutor, 'the same tutor') || '. The Teams link will show on the session in the app.', now()) -- what and when
    from private.session_people(o.student_id, o.tutor_id) p where not p.is_tutor; -- (the family only)
    perform private.notify_admins('Session moved online', -- tells the owner and Operations admins:
      left(v_student || ', ' || x.subject || ' (' || v_when || ') is now online with ' || coalesce(v_tutor, 'the tutor') || ' during the tutor''s time off. The family agreed.', 1000), null); -- what happened
  else -- no: cancel, and maybe ask for another time
    perform private.cancel_for_online_offer(x.id, (select auth.uid()), -- cancels it, by them,
      'Your tutor is away and you chose not to have this session online. There is no charge for it.'); -- with the reason everyone sees
    if v_note is not null then -- they asked for a different time:
      insert into public.session_requests (student_id, kind, subject, tutor_id, event_on, event_label, wants, note, created_by) -- adds it to CLG's Requests list
      values (o.student_id, 'away_cover', x.subject, o.tutor_id, -- for this student and subject, with the same tutor,
        (x.starts_at at time zone coalesce((select private.state_timezone(st.state) from public.students st where st.id = o.student_id), 'Australia/Adelaide'))::date, -- the session's date,
        'Session cancelled while the tutor was away', 'time', v_note, (select auth.uid())) -- why, a different time, the times that suit, and who asked
      returning id into v_request; -- keeps its id
    end if; -- end of the request
    perform private.add_notice(o.tutor_id, x.id, null, 'request_update', 'Session cancelled', -- tells the tutor:
      split_part(v_student, ' ', 1) || '''s family chose not to have the ' || x.subject || ' session (' || v_when || ') online, so it is cancelled.' -- what and when,
      || case when v_note is not null then ' They asked for a different time. CLG will be in touch.' else '' end, now()); -- and whether they asked for another time
    perform private.notify_admins('Session cancelled: family chose not to go online', -- tells the owner and Operations admins:
      left(v_student || ', ' || x.subject || ' (' || v_when || ') is cancelled with full credit. The family chose not to have it online with ' || coalesce(v_tutor, 'the tutor') || ' during the tutor''s time off.' -- what happened,
        || case when v_note is not null then ' They asked for a different time: ' || v_note || '. See Sessions > Requests.' else '' end, 1000), null); -- and the time they asked for
  end if; -- end of the choices

  update public.away_online_offers -- saves the answer:
  set status = case when p_choice = 'online' then 'online' else 'cancelled' end, -- what was chosen,
      answered_by = (select auth.uid()), answered_at = now(), note = v_note, request_id = v_request -- who, when, the time asked for, and the request
  where session_id = o.session_id; -- this offer
  perform private.log_event('away_online_offer_answered', 'away_online_offers', o.session_id::text, jsonb_build_object('choice', p_choice, 'asked_for_time', v_note is not null)); -- the activity log entry
  return p_choice; -- the choice saved
end; -- finish
$$; -- end of the function
revoke all on function public.answer_away_online_offer(uuid, text, text) from public, anon; -- not for signed-out visitors
grant execute on function public.answer_away_online_offer(uuid, text, text) to authenticated; -- signed-in people can try (the check is inside)

-- ===========================================================================
-- 7. Not answered in time: cancel with full credit
-- ===========================================================================
create or replace function private.expire_away_online_offers() -- no inputs
returns integer -- how many sessions were cancelled
language plpgsql security definer -- changes sessions and writes notices for the database
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the code
declare -- working values
  r record; -- one offer
  v_count integer := 0; -- how many were cancelled
begin -- start
  -- Questions whose session is no longer booked (moved, cancelled, changed) are closed.
  update public.away_online_offers o set status = 'closed' -- closes them
  from public.sessions x -- (with the session)
  where o.status = 'open' and x.id = o.session_id -- open questions, with their session
    and (x.status <> 'scheduled' or x.delivery = 'online'); -- no longer booked, or already online

  for r in -- each question not answered in time:
    select o.session_id, o.student_id, o.tutor_id, x.subject, x.starts_at, s.full_name as student_name -- the session and student
    from public.away_online_offers o -- the offers
    join public.sessions x on x.id = o.session_id -- with their sessions
    join public.students s on s.id = o.student_id -- and students
    where o.status = 'open' and o.answer_by <= now() -- still open, and the time is up
    for update of o skip locked -- holds each one while it is changed
  loop -- (each one)
    update public.away_online_offers set status = 'expired' where session_id = r.session_id; -- marks it not answered
    if not private.cancel_for_online_offer(r.session_id, null, -- cancels the session, by the system,
         'Your tutor is away and we did not hear whether you would like this session online. There is no charge for it.') then -- with the reason everyone sees
      continue; -- already changed by something else: skips it
    end if; -- end of the cancel
    perform private.add_notice(p.account_id, r.session_id, null, 'tutor_away', 'Session cancelled: your tutor is away', -- tells the family:
      split_part(r.student_name, ' ', 1) || '''s ' || r.subject || ' session (' || private.when_text(r.starts_at) || ') is cancelled because your tutor is away and we did not hear whether you would like it online. ' -- what and why,
      || 'There is no charge for it. If you would like another time, please ask under Sessions > Requests.', now()) -- the money, and how to ask for another time
    from private.session_people(r.student_id, r.tutor_id) p where not p.is_tutor; -- (the family only)
    perform private.add_notice(r.tutor_id, r.session_id, null, 'request_update', 'Session cancelled', -- tells the tutor:
      split_part(r.student_name, ' ', 1) || '''s ' || r.subject || ' session (' || private.when_text(r.starts_at) || ') is cancelled. The family did not answer whether they would like it online.', now()); -- what and why
    perform private.notify_admins('Session cancelled: no answer about online', -- tells the owner and Operations admins:
      left(r.student_name || ', ' || r.subject || ' (' || private.when_text(r.starts_at) || ') is cancelled with full credit. The family did not answer whether they would like it online during the tutor''s time off. You may like to contact them about another time.', 1000), null); -- what happened, and a suggestion
    v_count := v_count + 1; -- counts it
  end loop; -- next one
  return v_count; -- how many were cancelled
end; -- finish
$$; -- end of the function
revoke all on function private.expire_away_online_offers() from public; -- only run by the scheduled job

-- The every-5-minutes away dates job now also runs the expiry step.
create or replace function private.apply_due_away_dates() -- no inputs
returns integer -- how many sessions were cancelled
language plpgsql security definer -- changes sessions for the database
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the code
declare -- working values
  r record; -- one away entry
  v_count integer := 0; -- how many sessions were cancelled
begin -- start
  for r in select id from public.away_dates where applied_at is null and applies_at <= now() order by applies_at loop -- each entry whose 2 hours are up:
    v_count := v_count + private.apply_away_entry(r.id); -- applies it
  end loop; -- next entry
  return v_count + private.expire_away_online_offers(); -- plus the online questions not answered in time
end; -- finish
$$; -- end of the function
revoke all on function private.apply_due_away_dates() from public; -- only run by the scheduled job
