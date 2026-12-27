-- Summary: cancellation, make-up and no-show rules (Carla, 27 Dec 2026).
--
-- Carla's rules, for a session the family (or CLG) cancels:
--   * More than 24 hours' notice: the tutor is not paid. The session can be
--     moved (Move this session) or made up as before.
--   * 24 hours to 2 hours' notice: the family can move it once, picking up to
--     3 times the tutor is available, within 7 days after the cancelled
--     session. The tutor must accept a time by 2 hours before the original
--     start. Moved: the tutor is paid in full for the new session only, and
--     the family pays nothing more. Not moved by then: it becomes a late
--     cancellation, the tutor is paid 50% (up to 1 hour) and the family
--     gets a 50% credit. "Paid once, never both."
--   * Less than 2 hours' notice, or a no-show: the family pays 100% and the
--     session cannot be moved. The tutor is paid the full session and works
--     on set training, preparation or tutor admin until the booked finish
--     time. It counts as attending work, so the 2-hour minimum applies.
--   * A session can only be moved once: a make-up session cannot be made up
--     or moved again by the family.
--   * If the tutor has no free time in those 7 days, the tutor is asked
--     whether they can offer extra times (not guaranteed). The tutor can
--     then offer up to 3 times and the family picks one.
--
-- What this file changes:
--   1. Make-up offers get a third time and an answer deadline.
--   2. Make-up times must be within 7 days after the cancelled session
--      (instead of the same Monday-to-Sunday week), and times the family
--      offers must be inside the tutor's availability.
--   3. A new list of the tutor's free times, for the family's cancel form.
--   4. Cancelling with make-up times: 1 to 3 times, the new rules above.
--   5. Picking, confirming and running out use the deadline and third time.
--   6. The tutor can offer times when the family found none.
--   7. A make-up session cannot be moved again, and a family cannot offer
--      a move: asking for another time gives up the booked time, so they
--      cancel and offer make-up times (Carla, 27 Dec 2026).
--   8. Billing: tutor pay follows the new rules (edits billing_build_pay
--      in place, so other changes to it stay), and the family's credit waits
--      while the tutor may still offer times.
--
-- Scheduling owns sessions and make-up offers. Billing only reads them.
-- Safe to run more than once. Run after every earlier file.

-- ===========================================================================
-- 1. A third time and an answer deadline on make-up offers
-- ===========================================================================
alter table public.session_makeup_offers -- the make-up offers
  add column if not exists option_3 timestamptz, -- a third time (optional)
  add column if not exists answer_deadline timestamptz; -- when the answer must be in (2 hours before the original start, for family and CLG cancels)

alter table public.session_makeup_offers drop constraint if exists session_makeup_offers_check; -- the old rule "both times or neither" (now 1 to 3 times)
alter table public.session_makeup_offers drop constraint if exists session_makeup_offers_times_in_order; -- (so re-running adds it once)
alter table public.session_makeup_offers add constraint session_makeup_offers_times_in_order -- the new rule:
  check ((option_2 is null or option_1 is not null) and (option_3 is null or option_2 is not null)); -- times are filled in order (a second needs a first, a third needs a second)
alter table public.session_makeup_offers drop constraint if exists session_makeup_offers_third_differs; -- (so re-running adds it once)
alter table public.session_makeup_offers add constraint session_makeup_offers_third_differs -- the third time is different:
  check (option_3 is null or (option_3 is distinct from option_1 and option_3 is distinct from option_2)); -- from the first and the second

-- ===========================================================================
-- 2. Checking one make-up time: within 7 days after the cancelled session
-- ===========================================================================
-- Edits private.makeup_time_problem in place: the "same week" check becomes
-- "from now until 7 days after the cancelled session" (Carla: "within 7 days
-- of the cancellation - this keeps availability open even if the session is
-- on a Thursday afternoon and the tutor has no availability until the
-- following week").
do $$ -- a one-off block
declare -- working values:
  v_def text; -- the function's current code
  v_old text := E'  if date_trunc(''week'', v_local) <> date_trunc(''week'', p_session.starts_at at time zone v_tz) then -- a different Monday-to-Sunday week:\n    return private.when_text(p_at) || '' is not in the same week as the cancelled session (Monday to Sunday).''; -- plain message\n'; -- the old check
  v_new text := E'  if p_at > p_session.starts_at + interval ''7 days'' then -- more than 7 days after the cancelled session (Carla, 27 Dec 2026):\n    return private.when_text(p_at) || '' is more than 7 days after the cancelled session. Please choose a time within 7 days.''; -- plain message\n'; -- the new check
begin -- start
  v_def := replace(pg_get_functiondef('private.makeup_time_problem(public.sessions, timestamptz, interval)'::regprocedure), chr(13), ''); -- reads its current code
  if strpos(v_def, 'within 7 days') > 0 then return; end if; -- already changed: nothing to do
  if strpos(v_def, v_old) = 0 then -- the code has changed since this was written:
    raise exception 'private.makeup_time_problem has changed since this update was written. Ask for an updated file.'; -- stops, so nothing half-changes
  end if; -- end of the check
  execute replace(v_def, v_old, v_new); -- saves the code with the new check
end; -- finish
$$; -- end of the block

-- Whether a make-up time sits inside one of the tutor's available times,
-- for the session's kind of place (Carla: the family picks "times the tutor
-- is available"). Hands back true when it fits.
create or replace function private.makeup_tutor_free( -- takes:
  p_session public.sessions, -- the cancelled session,
  p_at timestamptz -- and the time to check
) returns boolean -- true when the tutor is available then
language sql stable security definer -- reads the tutor's availability whoever asks
set search_path = '' -- only fully named tables, for safety
as $$ -- the check
  select exists ( -- any available time that fits:
    select 1 -- (a match)
    from public.tutor_availability av -- the tutor's available times
    cross join lateral (select coalesce(private.state_timezone(st.state), 'Australia/Adelaide') as tz -- the student's time zone
                        from public.students st where st.id = p_session.student_id) z -- (for this student)
    where av.tutor_id = p_session.tutor_id -- this tutor's,
      and av.weekday = extract(isodow from (p_at at time zone z.tz))::smallint -- on that day of the week (Monday 1 to Sunday 7),
      and av.starts_at <= (p_at at time zone z.tz)::time -- starting at or before the new time,
      and av.ends_at >= ((p_at + (p_session.ends_at - p_session.starts_at)) at time zone z.tz)::time -- and ending at or after it finishes,
      and ((p_at + (p_session.ends_at - p_session.starts_at)) at time zone z.tz)::date = (p_at at time zone z.tz)::date -- (on the same day),
      and case p_session.delivery::text -- for the same kind of place:
            when 'online' then av.online -- online needs an online time,
            when 'home' then av.home_visits -- a home visit needs a home-visit time,
            else av.in_person end -- a library needs an in-person time
  ) -- end of the check
$$; -- end of the function
revoke all on function private.makeup_tutor_free(public.sessions, timestamptz) from public; -- only used inside other functions

-- ===========================================================================
-- 3. The tutor's free times, for the family's cancel form
-- ===========================================================================
-- Hands back every start time (on the quarter hour) from 2 hours from now
-- until 7 days after the session, when the tutor is available and free.
-- Only the family (or CLG's front desk) can ask, for a session they could
-- cancel. Up to 300 times.
create or replace function public.makeup_free_times(p_session uuid) -- takes the session
returns setof timestamptz -- the free start times
language plpgsql stable security definer -- reads the tutor's times whoever asks (after the check below)
set search_path = '' -- only fully named tables, for safety
as $$ -- the steps
declare -- working values:
  v_s public.sessions; -- the session
begin -- start
  select * into v_s from public.sessions where id = p_session; -- finds the session
  if v_s.id is null or not (private.is_front_desk() or private.is_makeup_side(v_s.student_id, v_s.tutor_id, 'family')) then -- not found, or not the family's (or CLG's):
    raise exception 'Session not found' using errcode = 'P0002'; -- plain message
  end if; -- end of the check
  return query -- hands back:
    select g -- each start time
    from generate_series( -- every quarter hour:
      date_trunc('hour', now()) + interval '2 hours 15 minutes', -- from about 2 hours from now,
      v_s.starts_at + interval '7 days', -- until 7 days after the session,
      interval '15 minutes') g -- in 15-minute steps
    where private.makeup_tutor_free(v_s, g) -- when the tutor is available,
      and private.makeup_time_problem(v_s, g, interval '2 hours') is null -- and free (no clash, not away, not too soon)
    order by g -- earliest first
    limit 300; -- (enough for a week)
end; -- finish
$$; -- end of the function
revoke all on function public.makeup_free_times(uuid) from public, anon; -- not for visitors
grant execute on function public.makeup_free_times(uuid) to authenticated; -- signed-in people (the check inside limits it)

-- ===========================================================================
-- 4. Cancelling one session with make-up times (1 to 3)
-- ===========================================================================
-- Replaces the two-time version. Rules (Carla, 27 Dec 2026):
--   * the family or CLG, with less than 2 hours' notice: no make-up times
--     (the session cannot be moved; the family pays in full and the tutor
--     works on set work for the session time);
--   * a make-up session, or a session already moved, cannot be made up
--     again when the family or CLG cancels it (moved only once);
--   * otherwise 1 to 3 times, within 7 days after the session. Times the
--     family or CLG offer must be inside the tutor's availability, and the
--     tutor must answer by 2 hours before the original start.
drop function if exists public.cancel_session_with_times(uuid, text, text, date, time, date, time, boolean, text); -- the two-time version (its replacement adds the third time at the end)
create or replace function public.cancel_session_with_times( -- takes:
  p_session uuid, -- the session,
  p_reason text, -- the reason from the list,
  p_note text default null, -- a few words (needed for "other"),
  p_date_1 date default null, p_time_1 time default null, -- the first new time,
  p_date_2 date default null, p_time_2 time default null, -- the second (optional),
  p_no_times boolean default false, -- whether no other time works,
  p_for text default null, -- who CLG staff are cancelling for (staff only),
  p_date_3 date default null, p_time_3 time default null -- the third time (optional; last, so older callers still work)
) returns uuid -- the offer's id (none when the session cannot be moved)
language plpgsql security definer -- changes sessions and offers after the checks
set search_path = '' -- only fully named tables, for safety
as $$ -- the steps
declare -- working values:
  v_s public.sessions; -- the session
  v_role text; -- who is cancelling: family, tutor or admin
  v_tz text; -- the student's time zone
  v_times timestamptz[] := '{}'; -- the new times offered
  v_t timestamptz; -- one new time
  v_problem text; -- what is wrong with a time, if anything
  v_note text; -- the cleaned-up note
  v_answer text; -- which side picks: family or tutor
  v_offer uuid; -- the new offer's id
  v_student text; -- the student's name
  v_tutor text; -- the tutor's name
  v_who text; -- who cancelled, in words
  v_late boolean; -- the family or CLG cancelling with less than 2 hours' notice
  v_once boolean; -- the session was already moved or made up (and the family or CLG is cancelling)
  v_deadline timestamptz; -- when the tutor must answer by
begin -- start
  select * into v_s from public.sessions where id = p_session for update; -- finds the session and holds it while this runs
  v_role := case when v_s.id is null then null -- no session: nobody,
                 else private.cancel_role(v_s.student_id, v_s.tutor_id, p_for) end; -- otherwise works out who is cancelling (refuses others)
  if v_role is null then -- not found, or not theirs to cancel:
    raise exception 'Session not found' using errcode = 'P0002'; -- plain message
  end if; -- end of the check

  -- The reason.
  if private.cancel_reason_label(p_reason) is null then -- no reason picked from the list:
    raise exception 'Please choose a reason for cancelling' using errcode = '22023'; -- plain message
  end if; -- end of the check
  v_note := nullif(left(btrim(coalesce(p_note, '')), 300), ''); -- the note, trimmed (or nothing)
  if p_reason = 'other' and v_note is null then -- "Other" with no words:
    raise exception 'Please say why you are cancelling' using errcode = '22023'; -- plain message
  end if; -- end of the check

  -- Can this session still be moved?
  v_late := v_role in ('family', 'admin') -- the family or CLG cancelling,
            and v_s.starts_at - private.counts_from(now()) < interval '2 hours'; -- with less than 2 hours' notice (quiet hours count from 5am)
  v_once := v_role in ('family', 'admin') -- the family or CLG cancelling,
            and (v_s.makeup_for is not null -- a session that is itself a make-up,
                 or exists (select 1 from public.session_move_offers m where m.session_id = v_s.id and m.status = 'moved')); -- or one already moved
  if (v_late or v_once) and (p_date_1 is not null or p_date_2 is not null or p_date_3 is not null) then -- times offered when it cannot be moved:
    raise exception '%', case when v_late -- the reason in plain words:
      then 'A session cancelled with less than 2 hours notice cannot be moved. The session is paid in full.' -- under 2 hours,
      else 'This session has already been moved once, so it cannot be moved again.' end using errcode = '22023'; -- or moved once already
  end if; -- end of the check

  -- The new times (unless it cannot be moved, or nothing else works).
  if not (v_late or v_once) and not coalesce(p_no_times, false) then -- times are being offered:
    if p_date_1 is null or p_time_1 is null then -- no first time:
      raise exception 'Please give at least one other time, or tick that no other time works' using errcode = '22023'; -- plain message
    end if; -- end of the check
    if (p_date_2 is null) <> (p_time_2 is null) or (p_date_3 is null) <> (p_time_3 is null) then -- half a time:
      raise exception 'Please give both a day and a start time for each time, or leave both empty' using errcode = '22023'; -- plain message
    end if; -- end of the check
    if p_date_3 is not null and p_date_2 is null then -- a third time with no second:
      raise exception 'Please fill in the second time before the third' using errcode = '22023'; -- plain message
    end if; -- end of the check
    select coalesce(private.state_timezone(st.state), 'Australia/Adelaide') into v_tz -- the student's time zone
    from public.students st where st.id = v_s.student_id; -- from the student's state
    v_times := array_remove(array[ -- the times on the student's clock (empty ones left out):
      (p_date_1 + p_time_1) at time zone v_tz, -- the first,
      case when p_date_2 is null then null else (p_date_2 + p_time_2) at time zone v_tz end, -- the second,
      case when p_date_3 is null then null else (p_date_3 + p_time_3) at time zone v_tz end], null); -- the third
    if (select count(distinct x) from unnest(v_times) x) <> cardinality(v_times) then -- the same time twice:
      raise exception 'Please give different times' using errcode = '22023'; -- plain message
    end if; -- end of the check
    foreach v_t in array v_times loop -- each time:
      v_problem := private.makeup_time_problem(v_s, v_t, interval '2 hours'); -- any problem with it
      if v_problem is null and v_role in ('family', 'admin') and not private.makeup_tutor_free(v_s, v_t) then -- the tutor picks, and is not available then:
        v_problem := 'The tutor is not available at ' || private.when_text(v_t) || '. Please choose one of their free times.'; -- plain message
      end if; -- end of the availability check
      if v_problem is not null then -- a problem:
        raise exception '%', v_problem using errcode = '22023'; -- shows it in plain words
      end if; -- end of the check
    end loop; -- next time
  end if; -- end of the times

  -- Save the offer first, so the "cancelled" notices can mention the times.
  if not (v_late or v_once) then -- only when it can still be moved:
    v_answer := case when v_role = 'family' then 'tutor' else 'family' end; -- the family cancelled: the tutor picks; otherwise the family picks
    v_deadline := case when v_role in ('family', 'admin') then v_s.starts_at - interval '2 hours' end; -- the family or CLG cancelled: the tutor answers by 2 hours before
    insert into public.session_makeup_offers ( -- saves the offer:
      session_id, student_id, tutor_id, offered_by, offered_by_role, answer_by, -- the session, people and sides,
      option_1, option_2, option_3, status, answer_deadline -- the times, the stage and the deadline
    ) values ( -- (their values)
      v_s.id, v_s.student_id, v_s.tutor_id, auth.uid(), v_role, v_answer, -- the session, people and sides,
      v_times[1], v_times[2], v_times[3], -- up to three times,
      case when cardinality(v_times) = 0 then 'none_offered' else 'waiting' end, -- waiting for a pick, or no times offered
      v_deadline -- and the deadline (none when the tutor cancelled)
    ) returning id into v_offer; -- keeps its id
  end if; -- end of the offer

  -- Cancel it (the usual checks, credits and notices), with the reason in words.
  perform public.cancel_session( -- cancels the session:
    v_s.id, -- this session,
    private.cancel_reason_label(p_reason) || coalesce(': ' || v_note, ''), -- the reason in words, plus the note,
    p_for); -- and who asked (CLG staff only)
  update public.sessions set cancel_reason_kind = p_reason where id = v_s.id; -- remembers which reason was picked (for reports)

  -- The family found no time the tutor is free: ask the tutor about extra times (not guaranteed).
  if v_offer is not null and cardinality(v_times) = 0 and v_role in ('family', 'admin') then -- no times, and the tutor would answer:
    perform private.add_notice(v_s.tutor_id, v_s.id, v_s.booking_id, 'booking_requested', 'Can you offer a make-up time?', -- a notice to the tutor:
      'No make-up time was found in your availability for ' || split_part(coalesce((select full_name from public.students where id = v_s.student_id), 'the student'), ' ', 1) -- why,
      || '''s ' || v_s.subject || ' session from ' || private.when_text(v_s.starts_at) || '. If you can do an extra time in the next 7 days, please offer up to 3 times under Sessions by ' -- what to do,
      || private.when_text(v_deadline) || '. This is not required. If no time is agreed, it is a late cancellation.', now()); -- by when, and what happens otherwise
  end if; -- end of the tutor's notice

  -- Tell CLG's owner and operations admins.
  select full_name into v_student from public.students where id = v_s.student_id; -- the student's name
  select full_name into v_tutor from public.accounts where id = v_s.tutor_id; -- the tutor's name
  v_who := case v_role -- who cancelled, in words:
    when 'tutor' then coalesce(v_tutor, 'The tutor') -- the tutor,
    when 'family' then split_part(coalesce(v_student, 'The student'), ' ', 1) || '''s family' -- the family,
    else 'CLG' end; -- or CLG
  perform private.notify_admins('Session cancelled', -- a notice to admins:
    v_who || ' cancelled ' || v_s.subject || ' for ' || coalesce(v_student, 'a student') -- who cancelled what, for whom,
    || ' with ' || coalesce(v_tutor, 'the tutor') || ', ' || private.when_text(v_s.starts_at) || '.' -- with whom and when,
    || ' Reason: ' || private.cancel_reason_label(p_reason) || coalesce(' (' || v_note || ')', '') || '.' -- the reason,
    || case -- then what happens next:
         when v_late then ' Less than 2 hours notice: it cannot be moved, the family pays in full and the tutor is paid in full for set work.' -- under 2 hours,
         when v_once then ' It was already moved once, so it cannot be moved again.' -- moved once already,
         when cardinality(v_times) = 0 and v_role in ('family', 'admin') then ' The tutor has no free time in the next 7 days and has been asked whether they can offer extra times.' -- no free times,
         when cardinality(v_times) = 0 then ' No other time works: please arrange a make-up session.' -- the tutor cancelled with no times: CLG to sort it,
         else ' Make-up times offered: ' || array_to_string(array(select private.when_text(x) from unnest(v_times) x), ', ') -- or the times,
              || '. Waiting for ' || case when v_answer = 'tutor' then 'the tutor' else 'the family' end || ' to pick' -- who is picking,
              || coalesce(' by ' || private.when_text(v_deadline), '') || '.' end, -- and by when
    v_s.booking_id); -- linked to the booking
  return v_offer; -- hands back the offer's id (none when it cannot be moved)
end; -- finish
$$; -- end of the function
revoke all on function public.cancel_session_with_times(uuid, text, text, date, time, date, time, boolean, text, date, time) from public, anon; -- not for visitors
grant execute on function public.cancel_session_with_times(uuid, text, text, date, time, date, time, boolean, text, date, time) to authenticated, service_role; -- signed-in people (the checks inside limit it)

-- The "Session cancelled" notice: mentions up to three times, the deadline,
-- and (for the tutor) full pay and set work when under 2 hours' notice.
create or replace function private.notice_on_cancel() -- runs when a session changes
returns trigger -- (a trigger)
language plpgsql security definer -- writes notices whoever cancels
set search_path = '' -- only fully named tables, for safety
as $$ -- the steps
declare -- working values:
  v_student text; -- the student's name
  v_tutor text; -- the tutor's name
  v_offer public.session_makeup_offers; -- the make-up offer, if any
  v_extra text := ''; -- the sentence about make-up times
  v_asked boolean; -- whether this person is asked to pick
  v_full boolean; -- the family or CLG cancelled with less than 2 hours' notice (full pay for the tutor)
  p record; -- one person to tell
begin -- start
  if not (old.status = 'scheduled' and new.status = 'cancelled' and new.starts_at > now()) then -- not a future session being cancelled:
    return new; -- nothing to send
  end if; -- end of the check
  select full_name into v_student from public.students where id = new.student_id; -- the student's name
  select full_name into v_tutor from public.accounts where id = new.tutor_id; -- the tutor's name
  select * into v_offer from public.session_makeup_offers where session_id = new.id; -- the make-up offer, if any
  v_full := new.cancelled_by is not null and new.cancelled_by_role in ('family', 'admin') -- a person in the family or at CLG cancelled,
            and new.starts_at - private.counts_from(new.cancelled_at) < interval '2 hours'; -- with less than 2 hours' notice
  if v_offer.status = 'none_offered' and v_offer.answer_by = 'tutor' then -- the family found no free time:
    v_extra := ' No free time was found in the tutor''s availability. The tutor has been asked whether they can offer extra times, but this is not guaranteed.'; -- says the tutor is asked
  elsif v_offer.status = 'none_offered' then -- the tutor cancelled with no times:
    v_extra := ' No other time works, so CLG will be in touch about a make-up session.'; -- says CLG will help
  elsif v_offer.status = 'waiting' then -- times offered:
    v_extra := ' Make-up times offered: ' || private.when_text(v_offer.option_1) -- the first,
               || coalesce(', ' || private.when_text(v_offer.option_2), '') || coalesce(', ' || private.when_text(v_offer.option_3), '') || '.' -- the others,
               || coalesce(' A time must be accepted by ' || private.when_text(v_offer.answer_deadline) || ', or it becomes a late cancellation.', ''); -- and the deadline
  end if; -- end of the sentence
  for p in -- for each person:
    select * from private.session_people(new.student_id, new.tutor_id) -- everyone involved
    where account_id is distinct from new.cancelled_by -- except whoever cancelled
  loop -- (each one)
    v_asked := v_offer.status = 'waiting' and (v_offer.answer_by = 'tutor') = p.is_tutor; -- on the side that picks?
    perform private.add_notice(p.account_id, new.id, new.booking_id, 'session_cancelled', -- a notice:
      case when coalesce(v_asked, false) then 'Session cancelled: please pick a make-up time' else 'Session cancelled' end, -- the title,
      v_student || ': ' || new.subject || ' with ' || v_tutor || ', ' || private.when_text(new.starts_at) -- which session,
      || ', is cancelled' || coalesce(' (' || new.cancel_reason || ')', '') || '.' || v_extra -- cancelled, why, and the times,
      || case when coalesce(v_asked, false) then ' Please pick one, or say none work, under Sessions.' else '' end -- what to do,
      || case when v_full and p.is_tutor -- for the tutor, under 2 hours' notice:
              then ' It was cancelled with less than 2 hours notice, so you are paid for the full session. Please work on your set training, preparation or tutor admin until '
                   || trim(to_char(new.ends_at at time zone 'Australia/Adelaide', 'FMHH12:MIam')) || ', and record what you did on My pay.' -- full pay and set work
              else '' end, -- (nothing otherwise)
      now()); -- straight away (quiet hours still apply)
  end loop; -- next person
  return new; -- carries on
end; -- finish
$$; -- end of the function

-- ===========================================================================
-- 5. Picking, confirming and running out
-- ===========================================================================
-- Picking: 1, 2 or 3 (0 for none), before the deadline. Edits
-- answer_makeup_times in place, so other changes stay.
do $$ -- a one-off block
declare -- working values:
  v_def text; -- the function's current code
begin -- start
  v_def := replace(pg_get_functiondef('public.answer_makeup_times(uuid, integer, text)'::regprocedure), chr(13), ''); -- reads its current code
  if strpos(v_def, 'answer_deadline') > 0 then return; end if; -- already changed: nothing to do
  if strpos(v_def, 'greatest(v_o.option_1, v_o.option_2) <= now()') = 0 -- the places to change
     or strpos(v_def, 'p_choice not in (0, 1, 2)') = 0 -- (all four must be there)
     or strpos(v_def, E'v_at := case when p_choice = 1 then v_o.option_1 else v_o.option_2 end;') = 0
     or strpos(v_def, E'  if v_o.status <> ''waiting'' then -- already answered (or nothing to pick):\n') = 0 then
    raise exception 'public.answer_makeup_times has changed since this update was written. Ask for an updated file.'; -- stops, so nothing half-changes
  end if; -- end of the check
  v_def := replace(v_def, 'greatest(v_o.option_1, v_o.option_2) <= now()', 'greatest(v_o.option_1, v_o.option_2, v_o.option_3) <= now()'); -- all the times (up to three) have passed
  v_def := replace(v_def, 'p_choice not in (0, 1, 2)', 'p_choice not in (0, 1, 2, 3) or (p_choice = 2 and v_o.option_2 is null) or (p_choice = 3 and v_o.option_3 is null)'); -- a time that was offered
  v_def := replace(v_def, E'v_at := case when p_choice = 1 then v_o.option_1 else v_o.option_2 end;', -- the picked time:
    E'v_at := case p_choice when 1 then v_o.option_1 when 2 then v_o.option_2 else v_o.option_3 end;'); -- first, second or third
  v_def := replace(v_def, E'  if v_o.status <> ''waiting'' then -- already answered (or nothing to pick):\n', -- before the "already answered" check:
    E'  if v_o.status = ''waiting'' and v_o.answer_deadline <= now() then -- too late (Carla, 27 Dec 2026):\n'
    || E'    raise exception ''The time to accept a make-up time has passed, so this is now a late cancellation.'' using errcode = ''22023''; -- plain message\n'
    || E'  end if; -- end of the deadline check\n'
    || E'  if v_o.status <> ''waiting'' then -- already answered (or nothing to pick):\n'); -- then the original check
  v_def := replace(v_def, 'cannot do either make-up time', 'cannot do any of the make-up times'); -- wording for up to three times
  execute v_def; -- saves the new code
end; -- finish
$$; -- end of the block

-- Confirming (when CLG offered the times): before the deadline. Edits
-- confirm_makeup_time in place.
do $$ -- a one-off block
declare -- working values:
  v_def text; -- the function's current code
  v_old text := E'  if v_o.picked_at <= now() then -- the time has passed:\n'; -- the place to add the check
begin -- start
  v_def := replace(pg_get_functiondef('public.confirm_makeup_time(uuid, boolean, text)'::regprocedure), chr(13), ''); -- reads its current code
  if strpos(v_def, 'answer_deadline') > 0 then return; end if; -- already changed: nothing to do
  if strpos(v_def, v_old) = 0 then -- the place has changed:
    raise exception 'public.confirm_makeup_time has changed since this update was written. Ask for an updated file.'; -- stops, so nothing half-changes
  end if; -- end of the check
  execute replace(v_def, v_old, -- adds the deadline check first:
    E'  if v_o.answer_deadline <= now() then -- too late (Carla, 27 Dec 2026):\n'
    || E'    raise exception ''The time to accept a make-up time has passed, so this is now a late cancellation.'' using errcode = ''22023''; -- plain message\n'
    || E'  end if; -- end of the deadline check\n' || v_old); -- then the original check
end; -- finish
$$; -- end of the block

-- Running out: all the times passed, or the deadline passed. When the
-- deadline passes, the tutor and family are told it is a late cancellation.
create or replace function private.expire_makeup_offers() -- run every 15 minutes
returns integer -- how many offers ran out
language plpgsql security definer -- changes offers and writes notices
set search_path = '' -- only fully named tables, for safety
as $$ -- the steps
declare -- working values:
  o record; -- one offer at a time
  v_count integer := 0; -- how many
  p record; -- one person to tell
begin -- start
  for o in -- for each offer that ran out:
    update public.session_makeup_offers m set status = 'expired' -- marks it as run out
    where (m.status = 'waiting' and (greatest(m.option_1, m.option_2, m.option_3) <= now() or m.answer_deadline <= now())) -- waiting: all times passed, or the deadline passed,
       or (m.status = 'confirming' and (m.picked_at <= now() or m.answer_deadline <= now())) -- or picked but not confirmed in time
    returning m.session_id, m.student_id, m.tutor_id, (m.answer_deadline <= now()) as late -- (keeps the session, people, and whether the deadline passed)
  loop -- (each one)
    if coalesce(o.late, false) then -- the deadline passed: a late cancellation
      for p in select * from private.session_people(o.student_id, o.tutor_id) loop -- tells everyone involved:
        perform private.add_notice(p.account_id, o.session_id, null, 'session_cancelled', 'No make-up time agreed', -- a notice:
          'No make-up time was accepted by 2 hours before ' || coalesce(split_part(st.full_name, ' ', 1), 'the student') || '''s ' || x.subject -- what happened,
          || ' session at ' || private.when_text(x.starts_at) || ', so it is now a late cancellation' -- which session, and what it is now
          || case when p.is_tutor then ' (you are paid 50% of the session, up to 1 hour).' else ' (a 50% credit).' end, now()) -- what it means for them
        from public.sessions x join public.students st on st.id = x.student_id -- (the session and student)
        where x.id = o.session_id; -- for this offer
      end loop; -- next person
      perform private.notify_admins('No make-up time agreed', -- a notice to admins:
        'No make-up time was accepted in time for ' || coalesce(st.full_name, 'a student') || ' (' || x.subject -- for whom and what,
        || ', cancelled from ' || private.when_text(x.starts_at) || '). It is now a late cancellation.', x.booking_id) -- which session, and what it is now
      from public.sessions x join public.students st on st.id = x.student_id -- (the session and student)
      where x.id = o.session_id; -- for this offer
    else -- the times passed (the tutor cancelled): CLG to arrange it
      perform private.notify_admins('Make-up time not picked', -- a notice to admins:
        'No make-up time was agreed for ' || coalesce(st.full_name, 'a student') || ' (' || x.subject -- for whom and what,
        || ', cancelled from ' || private.when_text(x.starts_at) || '). Please arrange a make-up session.', x.booking_id) -- which session, what to do
      from public.sessions x join public.students st on st.id = x.student_id -- (the session and student)
      where x.id = o.session_id; -- for this offer
    end if; -- end of the two cases
    v_count := v_count + 1; -- counts it
  end loop; -- next offer
  return v_count; -- how many
end; -- finish
$$; -- end of the function
revoke all on function private.expire_makeup_offers() from public; -- only the scheduled job uses it

-- The list of offers, now with the third time, the deadline and the make-up session.
drop function if exists public.list_makeup_offers(); -- the old list (its columns change)
create function public.list_makeup_offers() -- the make-up offers this person can see
returns table ( -- the columns:
  id uuid, session_id uuid, student_id uuid, tutor_id uuid, -- the ids,
  student_name text, tutor_name text, subject text, -- names and subject,
  cancelled_starts_at timestamptz, minutes integer, -- the cancelled time and length,
  delivery public.session_delivery, library_name text, -- where,
  reason text, offered_by_role text, answer_by text, -- why, who cancelled, who picks,
  option_1 timestamptz, option_2 timestamptz, option_3 timestamptz, -- up to three times,
  status text, picked_at timestamptz, answer_note text, created_at timestamptz, -- where it is up to,
  answer_deadline timestamptz, -- when the answer must be in,
  makeup_session_id uuid -- and the make-up session booked (if any), so it is not offered for moving again
) -- end of the columns
language sql stable security definer -- reads offers with the checks below
set search_path = '' -- only fully named tables, for safety
as $$ -- the list
  select o.id, o.session_id, o.student_id, o.tutor_id, -- the ids,
         case when private.is_front_desk() or private.is_parent_of(o.student_id) or private.is_student_self(o.student_id) -- CLG and the family see
              then st.full_name else split_part(st.full_name, ' ', 1) end, -- the full name; the tutor sees the first name only,
         a.full_name, x.subject, -- the tutor's name and the subject,
         x.starts_at, (extract(epoch from x.ends_at - x.starts_at) / 60)::integer, -- the cancelled time and its length in minutes,
         x.delivery, l.name, -- where,
         x.cancel_reason, o.offered_by_role, o.answer_by, -- the reason, who cancelled, who picks,
         o.option_1, o.option_2, o.option_3, -- the times,
         case when o.status = 'waiting' and (greatest(o.option_1, o.option_2, o.option_3) <= now() or o.answer_deadline <= now()) then 'expired' -- times or deadline passed with no pick,
              when o.status = 'confirming' and (o.picked_at <= now() or o.answer_deadline <= now()) then 'expired' -- picked but not confirmed in time,
              when o.status = 'none_offered' and o.answer_deadline <= now() then 'expired' -- the tutor did not offer extra times in time,
              else o.status end, -- otherwise where it is up to,
         o.picked_at, o.answer_note, o.created_at, -- the picked time, note and when offered
         o.answer_deadline, -- the deadline,
         o.makeup_session_id -- and the make-up session (if booked)
  from public.session_makeup_offers o -- the offers
  join public.sessions x on x.id = o.session_id -- with their cancelled session
  join public.students st on st.id = o.student_id -- the student
  join public.accounts a on a.id = o.tutor_id -- the tutor
  left join public.libraries l on l.id = x.library_id -- and the library, if any
  where (o.status in ('waiting', 'confirming') or o.created_at > now() - interval '30 days') -- open, or recent
    and (private.is_front_desk() -- CLG's front desk sees all,
         or (o.tutor_id = auth.uid() and private.has_role('tutor') and private.has_aal2() -- the tutor sees their own,
             and private.tutor_cleared_for_student(o.tutor_id, o.student_id)) -- while their checks are in date,
         or private.is_parent_of(o.student_id) -- parents see their children's,
         or private.is_student_self(o.student_id)) -- and students their own
  order by o.created_at desc -- newest first
$$; -- end of the function
revoke all on function public.list_makeup_offers() from public, anon; -- not for visitors
grant execute on function public.list_makeup_offers() to authenticated; -- signed-in people (the checks inside limit it)

-- ===========================================================================
-- 6. The tutor offers extra times when the family found none
-- ===========================================================================
-- Only the session's tutor, only while the offer has no times and the
-- deadline has not passed. Their offer is their agreement, so the family's
-- pick books the make-up straight away.
create or replace function public.offer_makeup_times_instead( -- takes:
  p_offer uuid, -- the offer,
  p_date_1 date, p_time_1 time, -- the first time,
  p_date_2 date default null, p_time_2 time default null, -- the second (optional),
  p_date_3 date default null, p_time_3 time default null -- the third (optional)
) returns void -- nothing to hand back
language plpgsql security definer -- changes the offer after the checks
set search_path = '' -- only fully named tables, for safety
as $$ -- the steps
declare -- working values:
  v_o public.session_makeup_offers; -- the offer
  v_s public.sessions; -- the cancelled session
  v_tz text; -- the student's time zone
  v_times timestamptz[]; -- the times
  v_t timestamptz; -- one time
  v_problem text; -- what is wrong with a time, if anything
  p uuid; -- one person to tell
begin -- start
  select * into v_o from public.session_makeup_offers where id = p_offer for update; -- finds the offer and holds it while this runs
  if v_o.id is null or not private.is_makeup_side(v_o.student_id, v_o.tutor_id, 'tutor') then -- not found, or not this tutor's:
    raise exception 'Make-up times not found' using errcode = 'P0002'; -- plain message
  end if; -- end of the check
  if v_o.status <> 'none_offered' then -- times were already offered:
    raise exception 'Times have already been offered for this session' using errcode = '22023'; -- plain message
  end if; -- end of the check
  if v_o.answer_by <> 'tutor' then -- the tutor cancelled it themselves (CLG arranges those):
    raise exception 'Make-up times not found' using errcode = 'P0002'; -- plain message
  end if; -- end of the check
  if v_o.answer_deadline is not null and v_o.answer_deadline <= now() then -- too late:
    raise exception 'The time to offer a make-up time has passed, so this is now a late cancellation.' using errcode = '22023'; -- plain message
  end if; -- end of the check
  if p_date_1 is null or p_time_1 is null or (p_date_2 is null) <> (p_time_2 is null) or (p_date_3 is null) <> (p_time_3 is null) then -- a time is missing a part:
    raise exception 'Please give a day and a start time for each time' using errcode = '22023'; -- plain message
  end if; -- end of the check
  select * into v_s from public.sessions where id = v_o.session_id; -- the cancelled session
  select coalesce(private.state_timezone(st.state), 'Australia/Adelaide') into v_tz from public.students st where st.id = v_s.student_id; -- the student's time zone
  v_times := array_remove(array[ -- the times on the student's clock (empty ones left out):
    (p_date_1 + p_time_1) at time zone v_tz, -- the first,
    case when p_date_2 is null then null else (p_date_2 + p_time_2) at time zone v_tz end, -- the second,
    case when p_date_3 is null then null else (p_date_3 + p_time_3) at time zone v_tz end], null); -- the third
  if (select count(distinct x) from unnest(v_times) x) <> cardinality(v_times) then -- the same time twice:
    raise exception 'Please give different times' using errcode = '22023'; -- plain message
  end if; -- end of the check
  foreach v_t in array v_times loop -- each time:
    v_problem := private.makeup_time_problem(v_s, v_t, interval '2 hours'); -- any problem with it
    if v_problem is not null then -- a problem:
      raise exception '%', v_problem using errcode = '22023'; -- shows it in plain words
    end if; -- end of the check
  end loop; -- next time
  update public.session_makeup_offers -- saves the times:
  set option_1 = v_times[1], option_2 = v_times[2], option_3 = v_times[3], -- up to three,
      status = 'waiting', answer_by = 'family', needs_both = false -- now the family picks, and the tutor has agreed
  where id = v_o.id; -- on this offer
  for p in select * from private.makeup_side(v_o.student_id, v_o.tutor_id, 'family') loop -- tells the family:
    perform private.add_notice(p, v_s.id, v_s.booking_id, 'booking_requested', 'Please pick a make-up time', -- a notice to each of them:
      'The tutor can do an extra time to make up ' || v_s.subject || ' from ' || private.when_text(v_s.starts_at) || ': ' -- what,
      || array_to_string(array(select private.when_text(x) from unnest(v_times) x), ', ') -- the times,
      || '. Please pick one under Sessions' || coalesce(' by ' || private.when_text(v_o.answer_deadline), '') || '.', now()); -- what to do, and by when
  end loop; -- next person
  perform private.notify_admins('Make-up times offered by the tutor', -- a notice to admins:
    'The tutor offered extra make-up times for ' || coalesce((select full_name from public.students where id = v_s.student_id), 'a student') -- for whom,
    || ' (' || v_s.subject || ', cancelled from ' || private.when_text(v_s.starts_at) || '). Waiting for the family to pick.', v_s.booking_id); -- which session
end; -- finish
$$; -- end of the function
revoke all on function public.offer_makeup_times_instead(uuid, date, time, date, time, date, time) from public, anon; -- not for visitors
grant execute on function public.offer_makeup_times_instead(uuid, date, time, date, time, date, time) to authenticated; -- signed-in people (the checks inside limit it)

-- ===========================================================================
-- 7. A make-up session cannot be moved again
-- ===========================================================================
-- Edits offer_session_move in place: refuses a session that is itself a
-- make-up, and refuses the family. Carla (27 Dec 2026): "If a client does
-- ask for a change in session, they are forfeiting the time they are booked
-- in for for that particular date, and are not guaranteed a new session
-- time." So a family wanting another time cancels (the notice rules apply)
-- and offers up to 3 of the tutor's free times. The tutor can still offer
-- to move a session, which the family accepts or not.
do $$ -- a one-off block
declare -- working values:
  v_def text; -- the function's current code
  v_old text := E'  if exists (select 1 from public.session_move_offers m where m.session_id = v_s.id) then -- a move was offered before:\n'; -- the place to add the check
begin -- start
  v_def := replace(pg_get_functiondef('public.offer_session_move(uuid, date, time, date, time, text)'::regprocedure), chr(13), ''); -- reads its current code
  if strpos(v_def, 'v_s.makeup_for is not null') > 0 then return; end if; -- already changed: nothing to do
  if strpos(v_def, v_old) = 0 then -- the place has changed:
    raise exception 'public.offer_session_move has changed since this update was written. Ask for an updated file.'; -- stops, so nothing half-changes
  end if; -- end of the check
  execute replace(v_def, v_old, -- adds the check first:
    E'  if v_s.makeup_for is not null then -- a make-up session (Carla, 27 Dec 2026: moved only once):\n'
    || E'    raise exception ''This is a make-up session, and a session can only be moved once.'' using errcode = ''22023''; -- plain message\n'
    || E'  end if; -- end of the check\n'
    || E'  if v_side = ''family'' then -- the family asking to move (Carla, 27 Dec 2026: they give up the booked time):\n'
    || E'    raise exception ''To move a session, please cancel the session and pick up to 3 new times. The booked time is given up, and a new time is not guaranteed.'' using errcode = ''22023''; -- plain message, with what to do\n'
    || E'  end if; -- end of the check\n' || v_old); -- then the original check
end; -- finish
$$; -- end of the block

-- ===========================================================================
-- 8. Billing: tutor pay and family credit (billing only reads scheduling)
-- ===========================================================================
-- Tutor pay for a session the family or CLG cancelled, or a no-show
-- (contract clause 2.4, v1.5). Edits billing_build_pay in place.
--   * No-show, or a person at the family or CLG cancelled with less than
--     2 hours' notice: the full booked time as session pay (it counts
--     towards the 2-hour minimum; the tutor does set work).
--   * A system cancel (an overdue payment) with less than 2 hours' notice:
--     50% (up to 1 hour), as before.
--   * 24 to 2 hours' notice: 50% (up to 1 hour), but only once nobody can
--     move it any more, and never if it was moved ("paid once").
--   * More than 24 hours: nothing.
-- The old 18 Nov rule text is kept in a note, so re-running older files
-- still sees that their change is done.
do $$ -- a one-off block
declare -- working values:
  v_def text; -- the function's current code
  v_old text := E'    elsif r.status::text = ''no_show''\n'
    || E'          or (r.status::text = ''cancelled'' and r.cancelled_by_role in (''family'', ''admin'')\n'
    || E'              and r.starts_at - private.counts_from(r.cancelled_at) < make_interval(hours => s.half_credit_hours) /* before 22 Nov 2026: r.starts_at - r.cancelled_at < make_interval(hours => s.half_credit_hours) */) then\n'
    || E'      -- Late cancel or no-show before the tutor signed on: CLG''s own rule.\n'; -- the old rule's start
  v_new text := E'    elsif r.status::text = ''no_show'' -- the student did not come (Carla, 27 Dec 2026),\n'
    || E'          or (r.status::text = ''cancelled'' and r.cancelled_by_role in (''family'', ''admin'') and r.cancelled_by is not null -- or a person at the family or CLG cancelled\n'
    || E'              and r.starts_at - private.counts_from(r.cancelled_at) < make_interval(hours => s.half_credit_hours)) then -- with less than 2 hours notice:\n'
    || E'      -- Paid in full: the tutor works on set work until the booked finish (contract 2.4).\n'
    || E'      perform private.billing_add_pay_line(r.tutor_id, r.day, ''session'', r.level_kind, r.id, r.booked_minutes, -- the whole booked time,\n'
    || E'        r.label || case when r.status::text = ''no_show'' then '' (student did not come: set work)'' else '' (cancelled under 2 hr: set work)'' end); -- marked as set work\n'
    || E'    elsif r.status::text = ''cancelled'' and r.cancelled_by_role in (''family'', ''admin'')\n'
    || E'          and (r.starts_at - private.counts_from(r.cancelled_at) < make_interval(hours => s.half_credit_hours) /* before 22 Nov 2026: r.starts_at - r.cancelled_at < make_interval(hours => s.half_credit_hours) */ -- a system cancel under 2 hours,\n'
    || E'               or (r.cancelled_by is not null and r.starts_at - private.counts_from(r.cancelled_at) <= make_interval(hours => s.full_credit_hours) -- or a person cancelled with 24 to 2 hours notice,\n'
    || E'                   and not exists (select 1 from public.session_makeup_offers o where o.session_id = r.id -- and it was not moved, and can no longer be:\n'
    || E'                                   and (o.status in (''waiting'', ''confirming'', ''picked'') or (o.status = ''none_offered'' and o.answer_deadline > now()))))) then\n'
    || E'      -- Late cancel: CLG''s own rule (50%, up to 1 hour).\n'; -- the new rules
begin -- start
  v_def := replace(pg_get_functiondef('public.billing_build_pay(date, date)'::regprocedure), chr(13), ''); -- reads its current code
  if strpos(v_def, 'set work') > 0 then return; end if; -- already changed: nothing to do
  if strpos(v_def, v_old) = 0 then -- the code has changed since this was written:
    raise exception 'public.billing_build_pay has changed since this update was written. Ask for an updated file.'; -- stops, so nothing half-changes
  end if; -- end of the check
  execute replace(v_def, v_old, v_new); -- saves the code with the new rules
end; -- finish
$$; -- end of the block

-- The family's credit waits while the tutor may still offer extra times
-- (otherwise a 50% credit could go out before a make-up is agreed). Edits
-- billing_session_credit_percent in place.
do $$ -- a one-off block
declare -- working values:
  v_def text; -- the function's current code
  v_old text := 'o.status in (''waiting'', ''confirming'')) -- still waiting for an answer:'; -- the "waiting" rule
  v_new text := 'o.status in (''waiting'', ''confirming'') or (o.status = ''none_offered'' and o.answer_deadline > now()))) -- still waiting for an answer (or for the tutor to offer times):'; -- the wider rule
begin -- start
  v_def := replace(pg_get_functiondef('private.billing_session_credit_percent(uuid)'::regprocedure), chr(13), ''); -- reads its current code
  if strpos(v_def, 'none_offered') > 0 then return; end if; -- already changed: nothing to do
  if strpos(v_def, v_old) = 0 then -- the code has changed since this was written:
    raise exception 'private.billing_session_credit_percent has changed since this update was written. Ask for an updated file.'; -- stops, so nothing half-changes
  end if; -- end of the check
  execute replace(replace(v_def, v_old, v_new), 'where o.session_id = se.id and o.status in (''waiting''', 'where o.session_id = se.id and (o.status in (''waiting'''); -- saves the code with the wider rule (and its opening bracket)
end; -- finish
$$; -- end of the block
