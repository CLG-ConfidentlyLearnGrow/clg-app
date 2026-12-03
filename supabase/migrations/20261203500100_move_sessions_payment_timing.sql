-- Summary: the December app changes from Carla's notes (approved by Carla,
-- 3 Dec 2026, plan "App changes from Carla's notes"). Five parts:
--
--   1. Move this session (scheduling module). The tutor or the family can
--      offer one or two new times for a session; the other side picks one
--      or says neither works. No CLG admin is needed. Rules Carla approved:
--        * a session can be moved once, and only with more than 24 hours'
--          notice (under 24 hours it is a normal cancel, with the usual
--          credit rules);
--        * an offer stays open for 48 hours, but closes 24 hours before the
--          session (and 2 hours before the earliest new time) if that comes
--          first, so it never clashes with the live 24-hour rule for waiting
--          changes;
--        * the side that answers gets a reminder every 6 hours, and a final
--          reminder 1 hour before the offer closes;
--        * if nobody answers, the offer closes, the session stays at its
--          current time, and both sides are told.
--      Moving keeps the same session (same length, place, booking and
--      invoice line), as the "change tutor" step already does.
--   2. Unpaid sessions are cancelled 24 hours before, not 2 hours (scheduling
--      module). A family on hold for an overdue payment is still warned 48
--      hours before. If it is still not paid or organised, the session is
--      cancelled 24 hours before (or 2 hours after the warning, if the hold
--      started later), so the tutor has proper notice.
--   3. Per term invoices are due the Wednesday before term (billing module),
--      with reminders on the Monday and the Wednesday and a final follow-up
--      on the Friday. Sessions go on hold only if it is still unpaid when
--      term starts.
--   4. 30 minutes paid preparation before a tutor's first session with a
--      student, and before their first session together each year (billing
--      module; the pricing doc, 3 Dec 2026). Starts from 1 January 2027 by
--      default; the owner can change the start date.
--   5. A prompt to the tutor when each session ends, to write the summary
--      (5 min) and plan the next session (10 min) while it is fresh
--      (scheduling module). Both are already paid as 15 minutes.
--
-- Each module only writes its own tables; scheduling reads billing only
-- through billing's own functions, and billing only reads sessions.
-- Safe to run more than once. Run after every earlier file.

-- ===========================================================================
-- Shared: two new kinds of session notice
-- ===========================================================================
-- Adds "session_move" (move offers, reminders and answers) and
-- "summary_prompt" (the end-of-session prompt) to the list of notice kinds,
-- keeping every kind already allowed.
do $$ -- a one-off block
declare -- working values:
  v_def text; -- the current list of kinds, as the database writes it
begin -- start
  select pg_get_constraintdef(oid) into v_def from pg_constraint where conname = 'session_notices_kind_check'; -- reads the current list
  if v_def is null or strpos(v_def, 'session_move') > 0 then return; end if; -- no list, or already added: nothing to do
  if strpos(v_def, 'ARRAY[') = 0 then -- the list is written in an unexpected way:
    raise exception 'The notice kinds list has changed since this update was written. Ask for an updated file.'; -- stops, so nothing half-changes
  end if; -- end of the check
  alter table public.session_notices drop constraint session_notices_kind_check; -- removes the old list
  execute 'alter table public.session_notices add constraint session_notices_kind_check ' -- adds the list back,
    || replace(v_def, 'ARRAY[', 'ARRAY[''session_move''::text, ''summary_prompt''::text, '); -- with the two new kinds at the front
end; -- finish
$$; -- end of the block

-- ===========================================================================
-- 1. Move this session (scheduling module)
-- ===========================================================================

-- ---------------------------------------------------------------------------
-- 1a. The offers table
-- ---------------------------------------------------------------------------
create table if not exists public.session_move_offers ( -- one row per session (a session can be moved once)
  id uuid primary key default gen_random_uuid(), -- the offer's id
  session_id uuid not null unique references public.sessions (id) on delete cascade, -- the session to move (one offer each, ever)
  student_id uuid not null references public.students (id) on delete cascade, -- the student (for the access rules)
  tutor_id uuid not null references public.tutor_profiles (account_id) on delete cascade, -- the tutor (for the access rules)
  offered_by uuid references public.accounts (id) on delete set null, -- who offered the new times
  offered_by_role text not null check (offered_by_role in ('family', 'tutor')), -- which side offered: the family or the tutor
  answer_by text not null check (answer_by in ('family', 'tutor')), -- which side answers: the other one
  check (answer_by <> offered_by_role), -- the side that offers never answers its own offer
  from_starts_at timestamptz not null, -- when the session was before the offer
  option_1 timestamptz not null, -- the first new time offered
  option_2 timestamptz, -- the second new time offered (optional)
  check (option_2 is null or option_2 <> option_1), -- two different times
  note text check (char_length(note) <= 300), -- a few words from whoever offered (optional)
  expires_at timestamptz not null, -- when the offer closes if nobody answers
  status text not null default 'waiting' -- where it is up to:
    check (status in ('waiting', 'moved', 'declined', 'expired', 'withdrawn')), -- waiting, moved, neither works, closed with no answer, or taken back
  moved_to timestamptz, -- the new time picked (when moved)
  answered_by uuid references public.accounts (id) on delete set null, -- who answered (or took it back)
  answered_at timestamptz, -- when
  answer_note text check (char_length(answer_note) <= 500), -- why neither works (needed for "neither"), or why it closed
  reminders_sent integer not null default 0, -- how many 6-hourly reminders have gone
  last_reminded_at timestamptz, -- when the last 6-hourly reminder went
  final_reminded_at timestamptz, -- when the final reminder (1 hour before closing) went
  created_at timestamptz not null default now() -- when the times were offered
); -- end of the table
create index if not exists session_move_offers_waiting on public.session_move_offers (expires_at) where status = 'waiting'; -- quick lookups for the 15-minute job
create index if not exists session_move_offers_tutor on public.session_move_offers (tutor_id, created_at desc); -- quick lookups for a tutor's list
create index if not exists session_move_offers_student on public.session_move_offers (student_id, created_at desc); -- quick lookups for a family's list and the reports

alter table public.session_move_offers enable row level security; -- access rules apply to this table
revoke all on public.session_move_offers from anon; -- signed-out visitors see nothing
revoke insert, update, delete, truncate on public.session_move_offers from authenticated; -- changes only through the functions below
grant select on public.session_move_offers to authenticated; -- reading is allowed, within the rule below

drop trigger if exists audit on public.session_move_offers; -- replaces the audit trigger if this is run again
create trigger audit after insert or update or delete on public.session_move_offers -- every change is written to the audit log
  for each row execute function private.audit_change(); -- (the shared audit step)

-- Who can read an offer: CLG's front desk, the tutor (while their checks for
-- this student are in date), the student's parents, and the student. Every
-- "same for every row" question is wrapped in (select ...) so it is asked
-- once per request (the app-speed rule).
drop policy if exists "see own move offers" on public.session_move_offers; -- removes the old rule first, so this can be run again
create policy "see own move offers" on public.session_move_offers for select to authenticated -- who can read offers:
  using ( -- (the rule)
    (select private.is_front_desk()) -- CLG's owner, operations and support admins,
    or (tutor_id = (select auth.uid()) and (select private.has_role('tutor')) and (select private.has_aal2()) -- the tutor with two-step sign-in,
        and private.tutor_cleared_for_student(tutor_id, student_id)) -- while their checks for this student are in date,
    or private.is_parent_of(student_id) -- the student's parents,
    or private.is_student_self(student_id) -- or the student themselves.
  ); -- end of the rule

-- ---------------------------------------------------------------------------
-- 1b. Helpers
-- ---------------------------------------------------------------------------

-- Which side of a session this person is on, for moving it: 'tutor' for the
-- session's own tutor (with two-step sign-in and checks in date), 'family'
-- for a parent who manages the student or the student's own login, or
-- nothing. CLG staff are not a side: moves are between the tutor and the
-- family (Carla: "No admin needed").
create or replace function private.move_side(p_student uuid, p_tutor uuid) -- takes the student and the tutor
returns text -- hands back 'tutor', 'family' or nothing
language sql stable security definer -- reads the links whoever asks
set search_path = '' -- only fully named things, for safety
as $$ -- the answer
  select case -- by who is asking:
    when p_tutor = auth.uid() and private.has_role('tutor') and private.has_aal2() -- the session's own tutor, signed in with two steps,
         and private.tutor_cleared_for_student(p_tutor, p_student) then 'tutor' -- with checks in date for this student: the tutor side,
    when private.can_manage_student(p_student) or private.is_student_self(p_student) then 'family' -- a managing parent or the student: the family side,
  end -- (anyone else gets nothing)
$$; -- end of the function
revoke all on function private.move_side(uuid, uuid) from public; -- only used by the functions below

-- Checks one new time for a session being moved. Hands back a plain message
-- saying what is wrong, or nothing when the time is fine. p_notice is how
-- far ahead of now it must be (3 hours when offering, so there is time to
-- answer; any future time when picking).
create or replace function private.move_time_problem( -- takes:
  p_session public.sessions, -- the session being moved,
  p_at timestamptz, -- the new time to check,
  p_notice interval -- and how far ahead of now it must be
) -- (end of the inputs)
returns text -- hands back a message, or nothing if fine
language plpgsql stable security definer -- reads every session (to check clashes) whoever asks
set search_path = '' -- only fully named tables, for safety
as $$ -- the checks
declare -- working values:
  v_tz text; -- the student's time zone (Adelaide for South Australia)
  v_local timestamp; -- the new time on the student's clock
  v_length interval; -- how long the session is
begin -- start
  select coalesce(private.state_timezone(st.state), 'Australia/Adelaide') into v_tz -- finds the student's time zone (Adelaide if missing)
  from public.students st where st.id = p_session.student_id; -- from the student's state
  v_tz := coalesce(v_tz, 'Australia/Adelaide'); -- Adelaide if the student was not found
  v_local := p_at at time zone v_tz; -- the new time on the student's clock
  v_length := p_session.ends_at - p_session.starts_at; -- the session's length (the moved session keeps it)

  if extract(minute from v_local)::integer % 15 <> 0 or extract(second from v_local) <> 0 then -- not on a quarter hour:
    return 'Sessions start on the hour, or at 15, 30 or 45 minutes past.'; -- plain message
  end if; -- (end of that check)
  if p_at < now() + p_notice then -- too soon (or already passed):
    return case when p_notice > interval '0' -- the message depends on the rule:
      then private.when_text(p_at) || ' is too soon. New times must be at least 3 hours from now.' -- when offering
      else private.when_text(p_at) || ' has already passed.' end; -- when picking
  end if; -- (end of that check)
  if p_at = p_session.starts_at then -- the same time as now:
    return 'Please choose a time other than the current one.'; -- plain message
  end if; -- (end of that check)
  if abs(extract(epoch from p_at - p_session.starts_at)) > 7 * 86400 then -- more than 7 days either side of the current time:
    return private.when_text(p_at) || ' is more than 7 days from the current session time. Please choose a time within a week of it.'; -- plain message
  end if; -- (end of that check)
  if exists ( -- another session already at that time:
    select 1 from public.sessions x -- any session
    where x.id <> p_session.id -- other than this one,
      and x.status = 'scheduled' -- still going ahead,
      and (x.tutor_id = p_session.tutor_id or x.student_id = p_session.student_id) -- for the same tutor or the same student,
      and x.starts_at < p_at + v_length and x.ends_at > p_at -- overlapping the new time
  ) then -- (end of the condition)
    return 'There is already a session at ' || private.when_text(p_at) || '. Please choose another time.'; -- plain message
  end if; -- (end of that check)
  if exists ( -- the tutor or the student is away that day:
    select 1 from public.away_dates a -- any away dates
    where (a.tutor_id = p_session.tutor_id or a.student_id = p_session.student_id) -- for the same tutor or student,
      and v_local::date between a.from_date and a.to_date -- covering that day
  ) then -- (end of the condition)
    return 'Someone is marked as away on ' || trim(to_char(v_local, 'Dy FMDD Mon')) || '. Please choose another day.'; -- plain message
  end if; -- (end of that check)
  return null; -- all fine
end; -- finish
$$; -- end of the function
revoke all on function private.move_time_problem(public.sessions, timestamptz, interval) from public; -- only used by the functions below

-- The words for the times offered: "Thu 10 Dec, 4:00pm" or
-- "Thu 10 Dec, 4:00pm or Fri 11 Dec, 5:30pm".
create or replace function private.move_times_text(p_offer public.session_move_offers) -- takes the offer
returns text -- hands back the words
language sql stable -- the same offer always gives the same words
set search_path = '' -- only fully named things, for safety
as $$ -- the words
  select private.when_text(p_offer.option_1) || coalesce(' or ' || private.when_text(p_offer.option_2), '') -- the first time, and the second if there is one
$$; -- end of the function
revoke all on function private.move_times_text(public.session_move_offers) from public; -- only used by the functions below

-- Tells every person on one side of a session about a move offer, with a
-- "session_move" notice delivered now (quiet hours still apply).
create or replace function private.move_tell_side(p_offer public.session_move_offers, p_side text, p_title text, p_body text) -- takes the offer, the side, the title and the words
returns void -- hands back nothing
language plpgsql security definer -- writes notices whoever triggered it
set search_path = '' -- only fully named tables, for safety
as $$ -- the steps
declare -- working values:
  p uuid; -- one person to tell
  v_booking uuid; -- the session's booking
begin -- start
  select booking_id into v_booking from public.sessions where id = p_offer.session_id; -- the booking (so the notice links to it)
  for p in select * from private.makeup_side(p_offer.student_id, p_offer.tutor_id, p_side) loop -- each person on that side:
    insert into public.session_notices (account_id, session_id, booking_id, kind, title, body, deliver_at) -- saves a notice:
    values (p, p_offer.session_id, v_booking, 'session_move', left(p_title, 200), left(p_body, 1000), now()); -- to them, about this session, now
  end loop; -- next person
end; -- finish
$$; -- end of the function
revoke all on function private.move_tell_side(public.session_move_offers, text, text, text) from public; -- only used by the functions below

-- ---------------------------------------------------------------------------
-- 1c. Offer to move a session
-- ---------------------------------------------------------------------------
-- The tutor or the family offers one or two new times (dates and times on
-- the student's clock). Hands back the offer's id.
create or replace function public.offer_session_move( -- takes:
  p_session uuid, -- the session to move,
  p_date_1 date, -- the first new date,
  p_time_1 time, -- the first new start time,
  p_date_2 date default null, -- the second new date (optional),
  p_time_2 time default null, -- the second new start time (optional),
  p_note text default null -- a few words (optional)
) -- (end of the inputs)
returns uuid -- hands back the offer's id
language plpgsql security definer -- checks who may offer itself (below)
set search_path = '' -- only fully named tables, for safety
as $$ -- the steps
declare -- working values:
  v_s public.sessions; -- the session
  v_side text; -- which side is offering: tutor or family
  v_tz text; -- the student's time zone
  v_t1 timestamptz; -- the first new time
  v_t2 timestamptz; -- the second new time
  v_problem text; -- what is wrong with a time, if anything
  v_expires timestamptz; -- when the offer closes
  v_family uuid; -- the student's family
  v_o public.session_move_offers; -- the saved offer
  v_student text; -- the student's name
  v_tutor text; -- the tutor's name
  v_who text; -- who offered, in words
begin -- start
  select * into v_s from public.sessions where id = p_session for update; -- finds the session and holds it while this runs
  v_side := case when v_s.id is null then null else private.move_side(v_s.student_id, v_s.tutor_id) end; -- which side is asking (nobody else may)
  if v_side is null then -- not found, or not theirs to move:
    raise exception 'Session not found. Only the tutor or the family can offer to move a session.' using errcode = 'P0002'; -- plain message
  end if; -- (end of that check)
  if v_s.status <> 'scheduled' then -- cancelled or already happened:
    raise exception 'This session is no longer booked, so it cannot be moved.' using errcode = '22023'; -- plain message
  end if; -- (end of that check)
  if v_s.starts_at <= now() + interval '24 hours' then -- 24 hours' notice or less:
    raise exception 'A session can only be moved with more than 24 hours notice. Please cancel it instead (the usual credit rules apply).' using errcode = '22023'; -- plain message
  end if; -- (end of that check)
  if exists (select 1 from public.session_move_offers m where m.session_id = v_s.id) then -- a move was offered before:
    raise exception 'This session has already had a move offered, and a session can only be moved once. You can still cancel it with make-up times.' using errcode = '22023'; -- plain message
  end if; -- (end of that check)
  select coalesce(v_s.family_id, st.family_id) into v_family from public.students st where st.id = v_s.student_id; -- the student's family
  if private.family_paused(v_family) then -- payments overdue:
    raise exception 'Sessions are on hold while a payment is overdue, so they cannot be moved. Please contact CLG.' using errcode = '23514'; -- plain message
  end if; -- (end of that check)

  -- The new times, on the student's clock.
  if p_date_1 is null or p_time_1 is null then -- no first time:
    raise exception 'Please give at least one new time.' using errcode = '22023'; -- plain message
  end if; -- (end of that check)
  if (p_date_2 is null) <> (p_time_2 is null) then -- half of a second time:
    raise exception 'Please give both a day and a start time for the second time, or leave both empty.' using errcode = '22023'; -- plain message
  end if; -- (end of that check)
  select coalesce(private.state_timezone(st.state), 'Australia/Adelaide') into v_tz -- the student's time zone
  from public.students st where st.id = v_s.student_id; -- from the student's state
  v_t1 := (p_date_1 + p_time_1) at time zone v_tz; -- the first time, on the student's clock
  v_t2 := case when p_date_2 is null then null else (p_date_2 + p_time_2) at time zone v_tz end; -- the second time (if given)
  if v_t1 = v_t2 then -- the same time twice:
    raise exception 'Please give two different times, or just one.' using errcode = '22023'; -- plain message
  end if; -- (end of that check)
  v_problem := coalesce( -- the first problem found, if any:
    private.move_time_problem(v_s, v_t1, interval '3 hours'), -- with the first time,
    case when v_t2 is null then null else private.move_time_problem(v_s, v_t2, interval '3 hours') end); -- or with the second
  if v_problem is not null then -- a problem:
    raise exception '%', v_problem using errcode = '22023'; -- shows it in plain words
  end if; -- (end of that check)

  -- When the offer closes: 48 hours from now, 24 hours before the session,
  -- or 2 hours before the earliest new time, whichever comes first.
  v_expires := least(now() + interval '48 hours', v_s.starts_at - interval '24 hours', -- 48 hours, or 24 hours before the session,
                     least(v_t1, coalesce(v_t2, v_t1)) - interval '2 hours'); -- or 2 hours before the earliest new time
  if v_expires < now() + interval '1 hour' then -- less than an hour to answer:
    raise exception 'That leaves less than an hour for an answer. Please choose new times further ahead, or cancel instead.' using errcode = '22023'; -- plain message
  end if; -- (end of that check)

  insert into public.session_move_offers ( -- saves the offer:
    session_id, student_id, tutor_id, offered_by, offered_by_role, answer_by, from_starts_at, option_1, option_2, note, expires_at -- (the details)
  ) values ( -- (their values)
    v_s.id, v_s.student_id, v_s.tutor_id, auth.uid(), v_side, -- the session, people and side,
    case when v_side = 'tutor' then 'family' else 'tutor' end, -- the other side answers,
    v_s.starts_at, v_t1, v_t2, nullif(left(btrim(coalesce(p_note, '')), 300), ''), v_expires -- the current time, the new times, the note and when it closes
  ) returning * into v_o; -- keeps the saved offer

  -- Tell the side that answers.
  select full_name into v_student from public.students where id = v_s.student_id; -- the student's name
  select full_name into v_tutor from public.accounts where id = v_s.tutor_id; -- the tutor's name
  v_who := case when v_side = 'tutor' then coalesce(v_tutor, 'The tutor') -- the tutor offered,
                else split_part(coalesce(v_student, 'The student'), ' ', 1) || '''s family' end; -- or the family
  perform private.move_tell_side(v_o, v_o.answer_by, 'Please answer: move a session?', -- a notice to the side that answers:
    v_who || ' asked to move ' || coalesce(v_student, 'the student') || '''s ' || v_s.subject || ' session' -- who asked, for which session,
    || ' from ' || private.when_text(v_s.starts_at) || ' to ' || private.move_times_text(v_o) || '.' -- from when to when,
    || coalesce(' Note: ' || v_o.note || '.', '') -- any note,
    || ' Please pick a time, or say neither works, under Sessions by ' || private.when_text(v_expires) || '.' -- what to do and by when,
    || ' If nobody answers, the session stays at its current time.'); -- and what happens otherwise
  return v_o.id; -- hands back the offer's id
end; -- finish
$$; -- end of the function
revoke all on function public.offer_session_move(uuid, date, time, date, time, text) from public, anon; -- not for signed-out visitors
grant execute on function public.offer_session_move(uuid, date, time, date, time, text) to authenticated; -- signed-in people (the checks above decide)

-- ---------------------------------------------------------------------------
-- 1d. The other side answers
-- ---------------------------------------------------------------------------
-- p_choice is 1 or 2 for a time, or 0 for "neither works" (needs a note).
-- Picking a time moves the session straight away. Hands back the new time
-- (or nothing for "neither").
create or replace function public.answer_session_move(p_offer uuid, p_choice integer, p_note text default null) -- takes the offer, the choice and a note
returns timestamptz -- hands back the new start time
language plpgsql security definer -- checks who may answer itself (below)
set search_path = '' -- only fully named tables, for safety
as $$ -- the steps
declare -- working values:
  v_o public.session_move_offers; -- the offer
  v_s public.sessions; -- the session
  v_at timestamptz; -- the picked time
  v_problem text; -- what is wrong with the time, if anything
  v_family uuid; -- the student's family
  v_note text; -- the cleaned-up note
  v_student text; -- the student's name
  v_tutor text; -- the tutor's name
  v_who text; -- who answered, in words
begin -- start
  select * into v_o from public.session_move_offers where id = p_offer for update; -- finds the offer and holds it while this runs
  select * into v_s from public.sessions where id = v_o.session_id for update; -- the session, held too
  if v_o.id is null or private.move_side(v_o.student_id, v_o.tutor_id) is distinct from v_o.answer_by then -- not found, or not on the answering side:
    raise exception 'Move offer not found' using errcode = 'P0002'; -- plain message
  end if; -- (end of that check)
  if v_o.status <> 'waiting' then -- already answered, closed or taken back:
    raise exception 'This has already been answered or has closed.' using errcode = '22023'; -- plain message
  end if; -- (end of that check)
  if v_o.expires_at <= now() then -- the answer time has run out:
    raise exception 'This offer has closed, so the session stays at its current time.' using errcode = '22023'; -- plain message
  end if; -- (end of that check)
  if v_s.status <> 'scheduled' or v_s.starts_at <> v_o.from_starts_at then -- the session was cancelled or changed meanwhile:
    raise exception 'This session has changed since the offer was made, so it cannot be moved this way.' using errcode = '22023'; -- plain message
  end if; -- (end of that check)
  if p_choice is null or p_choice not in (0, 1, 2) or (p_choice = 2 and v_o.option_2 is null) then -- not a choice on offer:
    raise exception 'Please pick one of the times offered, or say neither works.' using errcode = '22023'; -- plain message
  end if; -- (end of that check)

  v_note := nullif(left(btrim(coalesce(p_note, '')), 500), ''); -- the note, trimmed (or nothing)
  select full_name into v_student from public.students where id = v_o.student_id; -- the student's name
  select full_name into v_tutor from public.accounts where id = v_o.tutor_id; -- the tutor's name
  v_who := case when v_o.answer_by = 'tutor' then coalesce(v_tutor, 'The tutor') -- the tutor answered,
                else split_part(coalesce(v_student, 'The student'), ' ', 1) || '''s family' end; -- or the family

  if p_choice = 0 then -- neither works:
    if v_note is null then -- with no reason:
      raise exception 'Please say why neither time works.' using errcode = '22023'; -- plain message
    end if; -- (end of that check)
    update public.session_move_offers -- records the answer:
    set status = 'declined', answered_by = auth.uid(), answered_at = now(), answer_note = v_note -- neither, by whom, when, why
    where id = v_o.id; -- on this offer
    perform private.move_tell_side(v_o, v_o.offered_by_role, 'Session not moved', -- tells the side that offered:
      v_who || ' cannot do the new time for ' || coalesce(v_student, 'the student') || '''s ' || v_s.subject || ' session' -- who cannot, for what,
      || ' (' || v_note || '). The session stays at ' || private.when_text(v_s.starts_at) || '.' -- why, and that it stays as booked,
      || ' If it cannot go ahead then, please cancel it under Sessions.'); -- and what to do if it still does not work
    return null; -- nothing moved
  end if; -- (end of "neither")

  -- A time was picked: check it again (things may have changed since).
  v_at := case when p_choice = 1 then v_o.option_1 else v_o.option_2 end; -- the picked time
  v_problem := private.move_time_problem(v_s, v_at, interval '0'); -- any problem with it now
  if v_problem is not null then -- a problem:
    raise exception '% You can pick another time, or say neither works.', v_problem using errcode = '22023'; -- plain message with what to do
  end if; -- (end of that check)
  select coalesce(v_s.family_id, st.family_id) into v_family from public.students st where st.id = v_s.student_id; -- the student's family
  if private.family_paused(v_family) then -- payments overdue:
    raise exception 'Sessions are on hold while a payment is overdue. Please contact CLG.' using errcode = '23514'; -- plain message
  end if; -- (end of that check)

  update public.sessions -- moves the session (same session, so its invoice line and Teams link stay):
  set starts_at = v_at, ends_at = v_at + (v_s.ends_at - v_s.starts_at) -- the new start, same length
  where id = v_s.id; -- this session
  delete from public.session_notices n -- reminders queued for the old time are taken back,
  where n.session_id = v_s.id and n.kind in ('reminder_first', 'reminder_final') -- (the 24-hour and 1-hour reminders)
    and n.deliver_at > now() and n.read_at is null; -- not yet delivered (the reminder job queues new ones for the new time)
  update public.session_move_offers -- records the answer:
  set status = 'moved', moved_to = v_at, answered_by = auth.uid(), answered_at = now(), answer_note = v_note -- moved, to when, by whom, when, any note
  where id = v_o.id; -- on this offer

  perform private.move_tell_side(v_o, 'tutor', 'Session moved', -- tells the tutor:
    coalesce(v_student, 'The student') || '''s ' || v_s.subject || ' session has moved from ' || private.when_text(v_s.starts_at) -- what moved, from when,
    || ' to ' || private.when_text(v_at) || '. Same length and place.'); -- to when
  perform private.move_tell_side(v_o, 'family', 'Session moved', -- tells the family:
    coalesce(v_student, 'The student') || '''s ' || v_s.subject || ' session with ' || coalesce(v_tutor, 'the tutor') -- what moved,
    || ' has moved from ' || private.when_text(v_s.starts_at) || ' to ' || private.when_text(v_at) || '. Same length and place.'); -- from when, to when
  return v_at; -- hands back the new time
end; -- finish
$$; -- end of the function
revoke all on function public.answer_session_move(uuid, integer, text) from public, anon; -- not for signed-out visitors
grant execute on function public.answer_session_move(uuid, integer, text) to authenticated; -- signed-in people (the checks above decide)

-- ---------------------------------------------------------------------------
-- 1e. The side that offered takes it back
-- ---------------------------------------------------------------------------
create or replace function public.withdraw_session_move(p_offer uuid) -- takes the offer
returns void -- hands back nothing
language plpgsql security definer -- checks who may take it back itself (below)
set search_path = '' -- only fully named tables, for safety
as $$ -- the steps
declare -- working values:
  v_o public.session_move_offers; -- the offer
  v_student text; -- the student's name
  v_subject text; -- the subject
begin -- start
  select * into v_o from public.session_move_offers where id = p_offer for update; -- finds the offer and holds it while this runs
  if v_o.id is null or private.move_side(v_o.student_id, v_o.tutor_id) is distinct from v_o.offered_by_role then -- not found, or not on the offering side:
    raise exception 'Move offer not found' using errcode = 'P0002'; -- plain message
  end if; -- (end of that check)
  if v_o.status <> 'waiting' then -- already answered or closed:
    raise exception 'This has already been answered or has closed.' using errcode = '22023'; -- plain message
  end if; -- (end of that check)
  update public.session_move_offers -- records it:
  set status = 'withdrawn', answered_by = auth.uid(), answered_at = now() -- taken back, by whom, when
  where id = v_o.id; -- on this offer
  select st.full_name, x.subject into v_student, v_subject -- the student's name and the subject
  from public.sessions x join public.students st on st.id = x.student_id where x.id = v_o.session_id; -- from the session
  perform private.move_tell_side(v_o, v_o.answer_by, 'Move offer taken back', -- tells the side that was asked:
    'The offer to move ' || coalesce(v_student, 'the student') || '''s ' || coalesce(v_subject, '') || ' session was taken back.' -- what happened,
    || ' The session stays at ' || private.when_text(v_o.from_starts_at) || '. Nothing more is needed from you.'); -- and that nothing changes
end; -- finish
$$; -- end of the function
revoke all on function public.withdraw_session_move(uuid) from public, anon; -- not for signed-out visitors
grant execute on function public.withdraw_session_move(uuid) to authenticated; -- signed-in people (the checks above decide)

-- ---------------------------------------------------------------------------
-- 1f. The list for the Sessions page
-- ---------------------------------------------------------------------------
-- Offers the viewer can see: open ones, and the rest from the last 30 days.
create or replace function public.list_session_moves() -- no inputs
returns table ( -- one row per offer:
  id uuid, session_id uuid, student_id uuid, tutor_id uuid, -- the offer, session, student and tutor,
  student_name text, tutor_name text, subject text, -- names and subject,
  from_starts_at timestamptz, offered_by_role text, answer_by text, -- the current time, who offered, who answers,
  option_1 timestamptz, option_2 timestamptz, note text, expires_at timestamptz, -- the times, the note and when it closes,
  status text, moved_to timestamptz, answer_note text, created_at timestamptz -- where it is up to
) -- (end of the columns)
language sql stable security definer -- checks who sees what itself (below)
set search_path = '' -- only fully named tables, for safety
as $$ -- the list
  select o.id, o.session_id, o.student_id, o.tutor_id, -- the ids,
         case when private.is_front_desk() or private.is_parent_of(o.student_id) or private.is_student_self(o.student_id) -- CLG and the family see
              then st.full_name else split_part(st.full_name, ' ', 1) end, -- the full name; the tutor sees the first name only,
         a.full_name, x.subject, -- the tutor's name and the subject,
         o.from_starts_at, o.offered_by_role, o.answer_by, -- the time before, who offered, who answers,
         o.option_1, o.option_2, o.note, o.expires_at, -- the times, the note and when it closes,
         o.status, o.moved_to, o.answer_note, o.created_at -- where it is up to
  from public.session_move_offers o -- the offers
  join public.sessions x on x.id = o.session_id -- with their session
  join public.students st on st.id = o.student_id -- the student
  join public.accounts a on a.id = o.tutor_id -- the tutor
  where (o.status = 'waiting' or o.created_at > now() - interval '30 days') -- open, or recent
    and (private.is_front_desk() -- CLG's front desk sees all,
         or (o.tutor_id = auth.uid() and private.has_role('tutor') and private.has_aal2() -- the tutor sees their own,
             and private.tutor_cleared_for_student(o.tutor_id, o.student_id)) -- while their checks are in date,
         or private.is_parent_of(o.student_id) -- parents see their children's,
         or private.is_student_self(o.student_id)) -- and students their own
  order by o.created_at desc -- newest first
$$; -- end of the function
revoke all on function public.list_session_moves() from public, anon; -- not for signed-out visitors
grant execute on function public.list_session_moves() to authenticated; -- signed-in people (each sees their own)

-- ---------------------------------------------------------------------------
-- 1g. Reminders and closing (every 15 minutes)
-- ---------------------------------------------------------------------------
-- For each open offer: closes it if the session was cancelled or changed;
-- otherwise sends a reminder every 6 hours, a final reminder 1 hour before
-- it closes, and closes it (telling both sides) when the time runs out.
-- Hands back how many things were done.
create or replace function private.run_session_moves() -- no inputs
returns integer -- how many reminders, closes and take-backs
language plpgsql security definer -- runs with full rights, as a background job
set search_path = '' -- only fully named tables, for safety
as $$ -- the steps
declare -- working values:
  o public.session_move_offers; -- one offer at a time
  v_s public.sessions; -- its session
  v_student text; -- the student's name
  v_what text; -- the session in words
  v_count integer := 0; -- how many things were done
begin -- start
  for o in select * from public.session_move_offers where status = 'waiting' for update skip locked loop -- each open offer (skipping any being answered right now)
    select * into v_s from public.sessions where id = o.session_id; -- its session
    select full_name into v_student from public.students where id = o.student_id; -- the student's name
    v_what := coalesce(v_student, 'The student') || '''s ' || coalesce(v_s.subject, '') || ' session'; -- the session in words

    if v_s.status is distinct from 'scheduled' or v_s.starts_at is distinct from o.from_starts_at then -- cancelled or changed another way:
      update public.session_move_offers set status = 'withdrawn', answered_at = now(), -- closed,
        answer_note = 'Closed because the session was cancelled or changed.' where id = o.id; -- with the reason
      v_count := v_count + 1; -- counted
    elsif o.expires_at <= now() then -- the time has run out with no answer:
      update public.session_move_offers set status = 'expired', answered_at = now() where id = o.id; -- closed
      perform private.move_tell_side(o, 'tutor', 'Move offer closed', -- tells the tutor:
        'Nobody answered the offer to move ' || v_what || ', so it has closed. The session stays at ' || private.when_text(o.from_starts_at) || '.'); -- what happened
      perform private.move_tell_side(o, 'family', 'Move offer closed', -- tells the family:
        'Nobody answered the offer to move ' || v_what || ', so it has closed. The session stays at ' || private.when_text(o.from_starts_at) || '.'); -- what happened
      v_count := v_count + 1; -- counted
    elsif o.expires_at <= now() + interval '1 hour' then -- in the last hour:
      if o.final_reminded_at is null then -- the final reminder has not gone yet:
        perform private.move_tell_side(o, o.answer_by, 'Last chance: move a session?', -- the final reminder to the side that answers:
          'The offer to move ' || v_what || ' to ' || private.move_times_text(o) || ' closes at ' || private.when_text(o.expires_at) || '.' -- what and when it closes,
          || ' Please pick a time, or say neither works, under Sessions. If nobody answers, the session stays at ' || private.when_text(o.from_starts_at) || '.'); -- what to do, and what happens otherwise
        update public.session_move_offers set final_reminded_at = now() where id = o.id; -- remembers it went
        v_count := v_count + 1; -- counted
      end if; -- (end of the final reminder)
    elsif now() >= coalesce(o.last_reminded_at, o.created_at) + interval '6 hours' then -- 6 hours since the offer or the last reminder:
      perform private.move_tell_side(o, o.answer_by, 'Reminder: move a session?', -- a reminder to the side that answers:
        'Please answer the offer to move ' || v_what || ' from ' || private.when_text(o.from_starts_at) -- what,
        || ' to ' || private.move_times_text(o) || '. It closes at ' || private.when_text(o.expires_at) || '.' -- to when, and when it closes,
        || ' You can pick a time, or say neither works, under Sessions.'); -- what to do
      update public.session_move_offers set reminders_sent = reminders_sent + 1, last_reminded_at = now() where id = o.id; -- remembers it went
      v_count := v_count + 1; -- counted
    end if; -- (end of the cases)
  end loop; -- next offer
  return v_count; -- how many things were done
end; -- finish
$$; -- end of the function
revoke all on function private.run_session_moves() from public; -- only the background job runs it

-- ===========================================================================
-- 2. Unpaid sessions are cancelled 24 hours before (scheduling module)
-- ===========================================================================
-- Replaces the 15-minute job from 20261124710700. The 48-hour notice is
-- the same, but it now names the time the session will be cancelled: 24
-- hours before it (Carla, 3 Dec 2026), or 2 hours after the notice when the
-- hold started later than that (never later than 2 hours before the
-- session). The tutor and the family are told when it is cancelled.
create or replace function private.unpaid_cancel_at(p_starts timestamptz, p_warned timestamptz) -- takes the session start and when the family was warned
returns timestamptz -- hands back when an unpaid session is cancelled
language sql immutable -- the same inputs always give the same time
set search_path = '' -- only fully named things, for safety
as $$ -- the rule
  select least(p_starts - interval '2 hours', -- never later than 2 hours before the session,
               greatest(p_starts - interval '24 hours', p_warned + interval '2 hours')) -- otherwise 24 hours before, or 2 hours after the warning if that is later
$$; -- end of the function
revoke all on function private.unpaid_cancel_at(timestamptz, timestamptz) from public; -- only used by the job below

create or replace function private.queue_unpaid_holds() -- no inputs
returns integer -- how many notices were sent and sessions cancelled
language plpgsql security definer -- reads sessions and writes notices for the database
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the code
declare -- working values
  r record; -- one session
  v_count integer := 0; -- how many things were done
  v_n integer; -- rows from one step
  v_payers text; -- the names of the people who pay
begin -- start
  -- The notice: sessions in the next 48 hours (more than 2 hours away) for families on hold.
  insert into public.session_notices (account_id, session_id, kind, title, body, deliver_at) -- saves a notice
  select p.payer, x.id, 'unpaid_hold', -- to each person who pays, about this session,
         'Payment needed for ' || split_part(s.full_name, ' ', 1) || '''s session', -- its title,
         left('A payment is overdue, so sessions are on hold until it is paid. ' -- what has happened,
           || 'If it is not paid, or a payment plan agreed with CLG, by ' || private.when_text(private.unpaid_cancel_at(x.starts_at, now())) || ', ' -- what is needed, and by when,
           || split_part(s.full_name, ' ', 1) || '''s ' || x.subject || ' session (' || private.when_text(x.starts_at) || ') ' -- for which session,
           || 'will be cancelled. You can pay under Billing, or ask in the help chat to organise it.', 1000), -- and how to sort it
         now() -- now (quiet hours apply through the notice trigger)
  from public.sessions x -- from the sessions
  join public.students s on s.id = x.student_id -- with their students
  cross join lateral private.billing_family_payer_ids(x.family_id) as p(payer) -- and each person who pays
  where x.status = 'scheduled' -- still booked
    and x.starts_at > now() + interval '2 hours' -- more than 2 hours away
    and x.starts_at <= now() + interval '48 hours' -- within 48 hours
    and private.family_paused(x.family_id) -- the family is on hold for an overdue payment
  on conflict do nothing; -- each person once per session
  get diagnostics v_n = row_count; -- how many
  v_count := v_count + v_n; -- added to the total

  -- The cancel: warned sessions whose cancel time has come while the family is still on hold.
  for r in -- for each one:
    select x.id, x.family_id, x.student_id, x.tutor_id, x.starts_at, x.subject, s.full_name as student_name -- the session and student
    from public.sessions x join public.students s on s.id = x.student_id -- from the sessions, with their students
    where x.status = 'scheduled' -- still booked
      and x.starts_at > now() -- not started yet
      and x.starts_at <= now() + interval '24 hours' -- 24 hours away or less (the earliest a cancel can come)
      and private.family_paused(x.family_id) -- still on hold
      and exists ( -- and the family was warned long enough ago:
        select 1 from public.session_notices n -- a payment notice
        where n.session_id = x.id and n.kind = 'unpaid_hold' -- about this session
          and private.unpaid_cancel_at(x.starts_at, n.created_at) <= now()) -- whose cancel time has come
    for update of x -- holds each session while it is changed
  loop -- (each one)
    update public.sessions -- cancels it:
    set status = 'cancelled', cancelled_at = now(), cancelled_by = null, -- now, by the system,
        cancelled_by_role = 'admin', cancel_reason_kind = 'other', -- as a CLG cancel (full credit),
        cancel_reason = 'Cancelled because the overdue payment was not made or organised in time.' -- the reason everyone sees
    where id = r.id and status = 'scheduled'; -- this session, if still booked
    -- The people linked to the session are told (the tutor only that it is cancelled, never why money is involved).
    insert into public.session_notices (account_id, session_id, kind, title, body, deliver_at) -- saves a notice
    select p.account_id, r.id, 'unpaid_cancelled', -- to each person linked to the session,
           'Session cancelled', -- its title,
           left(case when p.is_tutor -- for the tutor:
             then r.subject || ' with ' || r.student_name || ' (' || private.when_text(r.starts_at) || ') is cancelled. CLG will be in touch about the next one.' -- no money details,
             else split_part(r.student_name, ' ', 1) || '''s ' || r.subject || ' session (' || private.when_text(r.starts_at) || ') is cancelled because sessions are on hold for an overdue payment. ' -- for the family: what and why,
               || 'CLG will contact the person who pays to find a time to talk about how we can help.' end, 1000), -- and what happens next
           now() -- now
    from private.session_people(r.student_id, r.tutor_id) p -- the people linked to the session
    on conflict do nothing; -- once each
    -- The owner and Operations admins are asked to set up the meeting with Carla.
    select string_agg(a.full_name, ' and ' order by a.full_name) into v_payers -- the names of the people who pay
    from private.billing_family_payer_ids(r.family_id) as p(payer) join public.accounts a on a.id = p.payer; -- from their accounts
    perform private.notify_admins('Session cancelled for no payment', -- tells the admins:
      r.student_name || '''s ' || r.subject || ' session (' || private.when_text(r.starts_at) || ') was cancelled because the overdue payment was not made or organised. ' -- what happened,
      || 'Set up a meeting between Carla and ' || coalesce(v_payers, 'the person who pays') -- the meeting,
      || ' to talk about whether anything needs to change, how to support them, and how to stop this happening again.'); -- and what it is for
    v_count := v_count + 1; -- counted
  end loop; -- next session
  return v_count; -- hands back the total
end; -- end of the code
$$; -- end of the function
revoke all on function private.queue_unpaid_holds() from public; -- only run by the scheduled job

-- ===========================================================================
-- 3. Per term invoices: due the Wednesday before term (billing module)
-- ===========================================================================

-- ---------------------------------------------------------------------------
-- 3a. Due dates
-- ---------------------------------------------------------------------------
-- Send, due and charge dates for an invoice whose first session is on
-- p_first. Weekly and monthly: due 4 days before, sent 1 week before that
-- (unchanged). Per term (each term and each holidays period): due the
-- Wednesday of the week before the first session (Carla, 3 Dec 2026), sent
-- 2 weeks before that. Upfront: due 1 week before, sent 2 weeks before
-- that (unchanged). A bank debit is taken early enough to clear: the due
-- date or 4 business days before the first session, whichever is earlier.
create or replace function private.billing_dates( -- takes:
  p_plan public.billing_plan, p_method public.billing_method, p_first date, -- the plan, how they pay, and the first session day,
  out send_on date, out due_on date, out charge_on date -- and gives back the send, due and charge days
) -- (end of the inputs and outputs)
language plpgsql stable -- reads the settings only
set search_path = '' -- only fully named tables, for safety
as $$ -- the steps
declare -- working values:
  s public.billing_settings; -- the billing settings
begin -- start
  select * into s from public.billing_settings; -- reads the settings
  if p_plan in ('weekly', 'monthly') then -- weekly and monthly:
    due_on := p_first - s.short_plan_due_days; -- due 4 days before the first session,
    send_on := due_on - s.short_plan_send_days; -- sent a week before that
  elsif p_plan = 'term' then -- per term:
    due_on := (p_first - (extract(isodow from p_first)::int - 1)) - 5; -- due the Wednesday before (the Monday of that week, less 5 days),
    send_on := due_on - s.long_plan_send_days; -- sent 2 weeks before that
  else -- upfront:
    due_on := p_first - s.long_plan_due_days; -- due a week before the first session,
    send_on := due_on - s.long_plan_send_days; -- sent 2 weeks before that
  end if; -- (end of the plans)
  charge_on := due_on; -- a saved card is charged on the due day
  if p_method = 'bank_debit' then -- a bank debit takes a few days to clear:
    charge_on := least(due_on, private.business_days_before(p_first, s.debit_clear_business_days)); -- so it is taken early enough
  end if; -- (end of the bank debit case)
end; -- finish
$$; -- end of the function

-- ---------------------------------------------------------------------------
-- 3b. When a family goes on hold
-- ---------------------------------------------------------------------------
-- Same as 20261124710900, plus one rule (Carla, 3 Dec 2026): an unpaid per
-- term invoice puts the family on hold only once its period (the term or
-- the holidays) has started, so Wednesday's due date and Friday's follow-up
-- come first.
create or replace function private.billing_should_pause(p_family uuid, p_today date) -- takes the family and the day
returns boolean language sql stable security definer -- gives back yes or no; reads billing tables
set search_path = '' -- only fully named tables, for safety
as $$ -- the check
  select exists ( -- true when there is
      select 1 -- an invoice
      from public.billing_invoices i -- from the invoices table
      cross join lateral ( -- with what has been paid on it:
        select coalesce(sum(p.amount_cents), 0) as paid -- the total paid or on its way
        from public.billing_payments p -- from the payments table
        where p.invoice_id = i.id and p.status in ('processing', 'succeeded') -- for this invoice, paid or on its way
      ) pay -- (named "pay")
      where i.family_id = p_family -- for this family
        and i.kind = 'sessions' -- for sessions (never a program invoice, Carla 22 Nov 2026)
        and i.status = 'open' -- sent and not paid
        and pay.paid < i.total_cents -- not fully covered
        and (i.plan <> 'term' or i.period_start <= p_today) -- per term: only once the term (or holidays) has started (Carla, 3 Dec 2026)
        and ( -- and either
          i.due_on < p_today -- its due date has passed
          or exists ( -- or a payment failed
            select 1 from public.billing_payments f -- a payment
            where f.invoice_id = i.id and f.status = 'failed' -- on this invoice that failed
              and not exists ( -- and that payer has not paid since
                select 1 from public.billing_payments g -- another payment
                where g.invoice_id = i.id and g.status in ('processing', 'succeeded') -- on this invoice, paid or on its way
                  and g.payer_id is not distinct from f.payer_id -- by the same payer
              ) -- end of "not paid since"
          ) -- end of the failed payment case
        ) -- end of "either"
        and ( -- and the pause applies now:
          pay.paid = 0 -- nothing paid at all
          or coalesce(private.billing_first_unpaid_day(i.id), p_today) <= p_today -- or the first session not paid for has come
        ) -- end of that part
    ) -- end of the invoice check
    and not exists ( -- and no override is in force
      select 1 from public.billing_pause_overrides o -- an override
      where o.family_id = p_family and o.ended_at is null and o.until_on >= p_today -- for this family, still running
    ) -- end of the override check
$$; -- end of the function

-- ---------------------------------------------------------------------------
-- 3c. Monday, Wednesday and Friday follow-ups for per term invoices
-- ---------------------------------------------------------------------------
create table if not exists public.billing_term_followups ( -- one row per follow-up sent
  id uuid primary key default gen_random_uuid(), -- the follow-up's id
  invoice_id uuid not null references public.billing_invoices (id) on delete cascade, -- the per term invoice
  payer_id uuid not null references public.accounts (id) on delete cascade, -- the person told
  stage text not null check (stage in ('monday', 'wednesday', 'friday')), -- which follow-up: Monday, Wednesday (due day) or Friday
  created_at timestamptz not null default now(), -- when it was sent
  unique (invoice_id, payer_id, stage) -- each follow-up once per person per invoice
); -- end of the table
alter table public.billing_term_followups enable row level security; -- access rules on
revoke all on public.billing_term_followups from anon; -- signed-out visitors see nothing
revoke insert, update, delete, truncate on public.billing_term_followups from authenticated; -- only the billing run writes them
drop policy if exists "finance reads term follow-ups" on public.billing_term_followups; -- removes the old rule (safe to run again)
create policy "finance reads term follow-ups" on public.billing_term_followups -- the rule:
  for select to authenticated using ((select private.is_finance_admin())); -- billing admins can read them (nobody can write them)
grant select on public.billing_term_followups to authenticated; -- reading is allowed, within the rule above
grant all on public.billing_term_followups to service_role; -- the server can do everything

-- Sends the follow-ups due today for unpaid per term invoices: the Monday
-- before the due day ("due Wednesday"), the Wednesday due day ("due today")
-- and the Friday after ("please pay today; sessions go on hold when term
-- starts if it is not paid"). Monday and Wednesday go only to people paying
-- by hand (people with a saved card or bank account already get the
-- "payment tomorrow" reminder). Friday goes to everyone still unpaid.
-- Gives back how many were sent. Only the server's daily billing run.
create or replace function public.billing_queue_term_followups(p_today date default null) -- takes the day (today if blank)
returns integer -- how many were sent
language plpgsql security definer -- reads and writes billing tables for the database
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the code
declare -- working values
  v_today date := coalesce(p_today, private.billing_today()); -- the day
  r record; -- one follow-up to send
  v_count integer := 0; -- how many were sent
  v_id uuid; -- the new row's id
begin -- start
  if not private.is_backend() then -- only the server's daily run:
    raise exception 'Only the billing run can send payment follow-ups' using errcode = '42501'; -- anyone else is refused
  end if; -- end of the check
  for r in -- goes through each person to follow up:
    select i.id as invoice_id, i.number, i.due_on, i.period_start, -- the invoice,
           coalesce(s.payer_id, b.bill_payer_id) as payer_id, -- the person (a split payer, or the bill payer),
           coalesce(s.amount_cents, i.total_cents) as amount_cents, -- their amount,
           coalesce(bp.payment_ready, ba.payment_ready, false) and coalesce(bp.method, ba.method, 'none') <> 'none' as automatic, -- whether they have a saved card or bank account,
           case v_today - i.due_on when -2 then 'monday' when 0 then 'wednesday' when 2 then 'friday' end as stage -- which follow-up today is
    from public.billing_invoices i -- from the invoices
    join public.billing_accounts b on b.family_id = i.family_id -- with the family's billing account
    left join public.billing_invoice_shares s on s.invoice_id = i.id and s.amount_cents > 0 -- and any split shares
    left join public.billing_payers bp on bp.family_id = i.family_id and bp.account_id = coalesce(s.payer_id, b.bill_payer_id) -- their own method if they are a split payer
    left join public.billing_accounts ba on ba.family_id = i.family_id and ba.bill_payer_id = coalesce(s.payer_id, b.bill_payer_id) -- or the family's method if they are the bill payer
    where i.status = 'open' and i.total_cents > 0 and i.kind = 'sessions' and i.plan = 'term' -- sent, unpaid per term session invoices
      and v_today - i.due_on in (-2, 0, 2) -- on the Monday, Wednesday or Friday
      and coalesce(s.payer_id, b.bill_payer_id) is not null -- with a real person to tell
      and not exists ( -- not already paying
        select 1 from public.billing_payments p -- a payment
        where p.invoice_id = i.id and p.status in ('processing', 'succeeded') -- on this invoice, on its way or done,
          and (p.payer_id is null or p.payer_id = coalesce(s.payer_id, b.bill_payer_id)) -- by them (or for the whole invoice)
      ) -- end of the check
  loop -- for each one:
    if r.automatic and r.stage <> 'friday' then continue; end if; -- saved card or bank account: only the Friday follow-up (if still unpaid)
    insert into public.billing_term_followups (invoice_id, payer_id, stage) values (r.invoice_id, r.payer_id, r.stage) -- records it
    on conflict do nothing returning id into v_id; -- (unless already sent)
    if v_id is null then continue; end if; -- already sent: moves on
    perform private.add_notice(r.payer_id, null, null, 'request_update', -- the app notice (with its pop-up notification):
      case r.stage -- its title:
        when 'monday' then 'Invoice ' || r.number || ' is due on Wednesday' -- Monday,
        when 'wednesday' then 'Invoice ' || r.number || ' is due today' -- Wednesday,
        else 'Invoice ' || r.number || ' is overdue' end, -- Friday,
      case r.stage -- its words:
        when 'monday' then to_char(r.amount_cents / 100.0, 'FM$999990.00') || ' for invoice ' || r.number || ' is due on ' -- the amount and invoice,
          || trim(to_char(r.due_on, 'FMDay FMDD FMMonth')) || '. You can pay it under Billing.' -- when, and how to pay
        when 'wednesday' then to_char(r.amount_cents / 100.0, 'FM$999990.00') || ' for invoice ' || r.number -- the amount and invoice,
          || ' is due today. You can pay it under Billing.' -- when, and how to pay
        else to_char(r.amount_cents / 100.0, 'FM$999990.00') || ' for invoice ' || r.number || ' was due on Wednesday and is not yet paid.' -- what is owed,
          || ' Please pay it today under Billing, or ask in the help chat to organise a plan. If it is still unpaid when term starts on ' -- what to do,
          || trim(to_char(r.period_start, 'FMDay FMDD FMMonth')) || ', sessions go on hold until it is paid.' end, -- and what happens otherwise
      now()); -- now (the notice waits if it is quiet hours)
    v_count := v_count + 1; -- counts it
    v_id := null; -- clears the id for the next one
  end loop; -- end of the people
  return v_count; -- gives back how many were sent
end; -- finish
$$; -- end of the function
revoke all on function public.billing_queue_term_followups(date) from public, anon, authenticated; -- nobody but the server
grant execute on function public.billing_queue_term_followups(date) to service_role; -- the server's daily run

-- People paying a per term invoice by hand now get the Monday and Wednesday
-- follow-ups above instead of the "due tomorrow" reminder (so they are not
-- told three days running). Edits billing_queue_payment_reminders in place.
do $$ -- a one-off block
declare -- working values
  v_def text; -- the function's code
  v_old text := 'if r.due_on <> v_today + 1 then continue; end if;'; -- the "day before it is due" rule
  v_new text := 'if r.due_on <> v_today + 1 or exists (select 1 from public.billing_invoices z where z.id = r.invoice_id and z.plan = ''term'') then continue; end if;'; -- the same rule, skipping per term invoices
begin -- start
  v_def := replace(pg_get_functiondef('public.billing_queue_payment_reminders(date)'::regprocedure), chr(13), ''); -- reads its current code
  if strpos(v_def, v_new) > 0 then return; end if; -- already done: nothing to do
  if strpos(v_def, v_old) = 0 then -- the rule is not there any more:
    raise exception 'billing_queue_payment_reminders has changed since this update was written. Ask for an updated file.'; -- stops, so nothing half-changes
  end if; -- end of the check
  execute replace(v_def, v_old, v_new); -- saves the changed function
end; -- finish
$$; -- end of the block

-- ===========================================================================
-- 4. 30 minutes paid preparation before a first session (billing module)
-- ===========================================================================
alter table public.billing_settings add column if not exists first_prep_minutes integer not null default 30 -- paid minutes before a tutor's first session with a student
  check (first_prep_minutes between 0 and 120); -- between none and 2 hours
alter table public.billing_settings add column if not exists first_prep_from date default '2027-01-01'; -- first sessions on or after this day are paid (empty = off)

-- Allow the new kind of pay line, "first_prep", keeping every kind already allowed.
do $$ -- a one-off block
declare -- working values:
  v_def text; -- the current list of kinds
begin -- start
  select pg_get_constraintdef(oid) into v_def from pg_constraint where conname = 'billing_pay_lines_kind_check'; -- reads the current list
  if v_def is null or strpos(v_def, 'first_prep') > 0 then return; end if; -- no list, or already added: nothing to do
  if strpos(v_def, 'ARRAY[') = 0 then -- the list is written in an unexpected way:
    raise exception 'The pay line kinds list has changed since this update was written. Ask for an updated file.'; -- stops, so nothing half-changes
  end if; -- end of the check
  alter table public.billing_pay_lines drop constraint billing_pay_lines_kind_check; -- removes the old list
  execute 'alter table public.billing_pay_lines add constraint billing_pay_lines_kind_check ' -- adds the list back,
    || replace(v_def, 'ARRAY[', 'ARRAY[''first_prep''::text, '); -- with the new kind at the front
end; -- finish
$$; -- end of the block

-- Works out first-session preparation pay for a range of days: one line for
-- each completed session (signed on and off) that is the tutor's first
-- completed session with that student in that calendar year (so a new
-- match, and the first session back each year), on or after the start date
-- setting.
-- Lines not yet sent to Xero in the range are rebuilt; sent ones stay.
-- Gives back how many are waiting to go to Xero in the range.
create or replace function public.billing_build_first_prep_pay(p_from date, p_to date) -- days to work out, first and last
returns int language plpgsql security definer -- runs with the owner's rights; checks who is asking below
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the steps
declare -- working values:
  v_minutes int; -- paid minutes for each first session
  v_from date; -- the start date setting
  r record; -- one session at a time
  n int := 0; -- how many lines are waiting
begin -- start
  if not (private.is_backend() or private.is_pay_admin()) then -- only the daily run, the owner or Finance
    raise exception 'Only the owner or a Finance admin can work out pay' using errcode = '42501'; -- plain message for anyone else
  end if; -- end of that check
  if p_to < p_from or p_to - p_from > 62 then -- same limit as working out session pay
    raise exception 'Choose up to about two months at a time' using errcode = '22023'; -- plain message
  end if; -- end of that check
  select first_prep_minutes, first_prep_from into v_minutes, v_from from public.billing_settings; -- reads the two settings

  delete from public.billing_pay_lines -- start fresh for this range
  where status = 'pending' and kind = 'first_prep' -- only first-session lines not yet sent to Xero
    and work_date between p_from and p_to; -- only in the days asked for

  if v_from is null or coalesce(v_minutes, 0) <= 0 then -- switched off (no start date, or 0 minutes)
    return 0; -- nothing to add
  end if; -- end of that check

  for r in -- each first session in the range
    select se.id, se.tutor_id, se.level_kind, -- the session, its tutor, and school or tertiary
           (se.starts_at at time zone 'Australia/Adelaide')::date as day, -- the day it happened (Adelaide time)
           left(split_part(trim(st.full_name), ' ', 1) || ', ' || se.subject, 180) as label -- the student's first name and subject
    from public.sessions se -- sessions belong to scheduling; billing only reads them
    join public.students st on st.id = se.student_id -- for the student's first name
    where (se.starts_at at time zone 'Australia/Adelaide')::date between greatest(p_from, v_from) and p_to -- in the days asked for, from the start date
      and se.status::text = 'completed' -- only sessions that went ahead
      and se.worked_from is not null and se.worked_to is not null -- the tutor signed on and off
      and not exists ( -- the tutor's first session with this student this year:
        select 1 from public.sessions e -- no earlier session
        where e.tutor_id = se.tutor_id and e.student_id = se.student_id -- for the same tutor and student
          and e.status::text = 'completed' and e.starts_at < se.starts_at -- that went ahead before this one
          and extract(year from e.starts_at at time zone 'Australia/Adelaide') = extract(year from se.starts_at at time zone 'Australia/Adelaide') -- in the same year (Adelaide time)
      ) -- end of that check
      and not exists ( -- not already paid
        select 1 from public.billing_pay_lines l -- an existing line
        where l.session_id = se.id and l.kind = 'first_prep' and l.status = 'sent' -- already sent to Xero
      ) -- end of that check
  loop -- for each one:
    perform private.billing_add_pay_line(r.tutor_id, r.day, 'first_prep', r.level_kind, r.id, -- add the line at the tutor's rate for this level
      v_minutes, r.label || ' (preparing for the first session with this student, or the first this year)'); -- the minutes, and a note saying what it is for
  end loop; -- end of the sessions
  select count(*) into n from public.billing_pay_lines -- count what was added
  where status = 'pending' and kind = 'first_prep' and work_date between p_from and p_to; -- first-session lines waiting to go to Xero in the range
  return n; -- tell the caller how many there are
end; -- finish
$$; -- end of the function
revoke all on function public.billing_build_first_prep_pay(date, date) from public, anon; -- not for signed-out visitors
grant execute on function public.billing_build_first_prep_pay(date, date) to authenticated, service_role; -- signed-in admins (checked inside) and the daily run

-- ===========================================================================
-- 5. The end-of-session prompt for the summary and plan (scheduling module)
-- ===========================================================================
-- Each tutor gets one notice per session, at the time it ends.
create unique index if not exists session_notices_summary_prompt_once -- the rule
  on public.session_notices (account_id, session_id, kind) -- one per person, session and kind
  where kind = 'summary_prompt'; -- for the new prompt only

-- Every 15 minutes: queues the prompt for sessions ending in the next 15
-- minutes (or in the last 30, in case a run was missed) that have no summary
-- yet, delivered when the session ends. Prompts not yet delivered for
-- sessions since cancelled or marked a no-show are taken back. Gives back
-- how many were queued.
create or replace function private.queue_summary_prompts() -- no inputs
returns integer -- how many prompts were queued
language plpgsql security definer -- reads sessions and writes notices for the database
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the code
declare -- working values
  v_n integer; -- how many were queued
begin -- start
  delete from public.session_notices n -- takes back prompts that no longer apply:
  using public.sessions x -- (with their sessions)
  where x.id = n.session_id and n.kind = 'summary_prompt' -- prompts
    and n.deliver_at > now() -- not yet delivered
    and x.status::text not in ('scheduled', 'completed'); -- for sessions cancelled or marked a no-show
  insert into public.session_notices (account_id, session_id, booking_id, kind, title, body, deliver_at) -- saves a prompt
  select x.tutor_id, x.id, x.booking_id, 'summary_prompt', -- to the tutor, about this session,
         'Session summary and next plan', -- its title,
         left('Please write the summary for ' || split_part(st.full_name, ' ', 1) || '''s ' || x.subject || ' session (' -- what to do, for which session,
           || private.when_text(x.starts_at) || ') now, while it is fresh: a few dot points and at least one thing for next time (about 5 minutes),' -- the summary,
           || ' then plan the next session (about 10 minutes). Both are paid as 15 minutes.', 1000), -- the plan, and that it is paid
         greatest(x.ends_at, now()) -- when the session ends (quiet hours apply through the notice trigger)
  from public.sessions x -- from the sessions
  join public.students st on st.id = x.student_id -- with their students
  where x.status::text in ('scheduled', 'completed') -- going ahead (or already marked done)
    and x.ends_at > now() - interval '30 minutes' and x.ends_at <= now() + interval '15 minutes' -- ending around now
    and not exists (select 1 from public.session_notes sn where sn.session_id = x.id) -- no summary written yet
  on conflict do nothing; -- once per session
  get diagnostics v_n = row_count; -- how many
  return v_n; -- hands back the count
end; -- end of the code
$$; -- end of the function
revoke all on function private.queue_summary_prompts() from public; -- only run by the scheduled job

-- ===========================================================================
-- The 15-minute jobs
-- ===========================================================================
do $$ -- a one-off block
begin -- start
  if exists (select 1 from pg_available_extensions where name = 'pg_cron') then -- the job runner is available (Supabase has it):
    execute 'create extension if not exists pg_cron with schema pg_catalog'; -- turns it on (if it is not already)
    execute $job$ select cron.schedule('clg-session-moves', '*/15 * * * *', 'select private.run_session_moves()') $job$; -- move offer reminders and closing, every 15 minutes (replaces one with the same name)
    execute $job$ select cron.schedule('clg-summary-prompts', '*/15 * * * *', 'select private.queue_summary_prompts()') $job$; -- end-of-session prompts, every 15 minutes (replaces one with the same name)
  end if; -- end of the check
end; -- finish
$$; -- end of the block
