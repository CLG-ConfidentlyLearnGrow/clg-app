-- Summary: a no-show is the session summary for that session, and earns no
-- summary pay (Carla, 30 Dec 2026).
--
-- Carla: "When there is a no show, they do not get paid for the 15 minutes
-- to write the summary and prep for the next session because they already
-- have the prep from the previous week. The no show is recorded in the app
-- and that is what comes up as the session summary for that session."
--
-- Pay: billing_build_summary_pay already pays the 15 minutes only for
-- sessions marked "completed", so a no-show earns no summary line. The
-- tests for this file check that it stays that way. Nothing in billing
-- changes here.
--
-- What this file changes (progress module only):
--   1. session_notes gets a "no_show" mark, for the summary the app writes
--      itself when a no-show is recorded.
--   2. When a session is recorded as a no-show, the app writes its summary:
--      "Absent", marked as a no-show, with no words to fill in. Families and
--      students see it under Recent sessions. The family gets no extra
--      notice (absent summaries never send one).
--   3. The plan from the last session moves on to the student's next booked
--      session with that tutor, because the prep is already done.
--   4. If an admin corrects a no-show back to "Done", the app's no-show
--      summary is removed, so the tutor is asked for a real summary again.
--      It is also removed if the session itself is deleted.
--   5. A no-show summary cannot be changed to say the student came, and no
--      new plan can be written on it.
--   6. The progress measures, and the term review offers (which need a
--      summary the tutor wrote in the term), do not count no-show summaries.
--   7. Any no-show already recorded without a summary gets one now.
--
-- Progress reads sessions (scheduling's table) and only writes its own
-- tables. Safe to run more than once. Run after every earlier file.

-- ===========================================================================
-- 1. The no-show mark on session summaries
-- ===========================================================================
alter table public.session_notes -- the session summaries
  add column if not exists no_show boolean not null default false; -- true for the summary the app writes for a no-show
grant select (no_show) on public.session_notes to authenticated; -- signed-in people can read the mark (the row rules still decide which summaries they see); nobody can change it directly

-- ===========================================================================
-- 2 to 4. Writing (or removing) the no-show summary when a session changes
-- ===========================================================================
create or replace function private.note_for_no_show() -- runs after a session's status changes
returns trigger -- a trigger function
language plpgsql security definer -- writes summaries and plans with the owner's rights
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the steps:
declare -- working values:
  v_next uuid; -- the student's next booked session with this tutor
begin -- start
  if new.status::text = 'no_show' then -- the session is now a no-show:
    insert into public.session_notes (student_id, tutor_id, session_date, minutes, attendance, session_id, no_show) -- writes its summary:
    values (new.student_id, new.tutor_id, -- for this student and tutor,
            private.session_local_date(new.starts_at, new.student_id), -- on the session's day (the student's local date),
            null, 'absent', new.id, true) -- no minutes taught, absent, for this session, marked as a no-show
    on conflict (session_id) where session_id is not null do nothing; -- a session that already has a summary keeps it

    select nx.id into v_next -- finds the next session:
    from public.sessions nx -- from the sessions
    where nx.student_id = new.student_id and nx.tutor_id = new.tutor_id -- with the same student and tutor,
      and nx.status::text = 'scheduled' and nx.starts_at >= new.ends_at -- still booked, after this one
    order by nx.starts_at -- soonest first
    limit 1; -- just that one
    if v_next is not null then -- there is one:
      update public.session_plans p set next_session_id = v_next -- the plan from last time now points to it,
      where p.next_session_id = new.id -- (plans that were for the no-show session)
        and not exists (select 1 from public.session_plans q where q.next_session_id = v_next); -- unless that session already has a plan
    end if; -- end of the plan move
  elsif old.status::text = 'no_show' then -- an admin corrected a no-show to something else:
    delete from public.session_notes n -- removes the app's no-show summary,
    where n.session_id = new.id and n.no_show; -- (only the one the app wrote), so a real summary is asked for again
  end if; -- end of the cases
  return null; -- (an after-trigger: nothing to hand back)
end; -- finish
$$; -- end of the function
revoke all on function private.note_for_no_show() from public; -- only run by the trigger below

drop trigger if exists progress_note_for_no_show on public.sessions; -- (so re-running adds it once)
create trigger progress_note_for_no_show -- the trigger:
  after update of status on public.sessions -- after a session's status is saved,
  for each row -- once per session,
  when (old.status is distinct from new.status and (new.status::text = 'no_show' or old.status::text = 'no_show')) -- only when it becomes, or stops being, a no-show
  execute function private.note_for_no_show(); -- writes or removes the no-show summary

-- When a session is deleted (rare: for example clearing test profiles), its
-- no-show summary goes too, so no summary is left without its session.
create or replace function private.drop_no_show_note() -- runs before a session is deleted
returns trigger -- a trigger function
language plpgsql security definer -- removes summaries with the owner's rights
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the steps:
begin -- start
  delete from public.session_notes n where n.session_id = old.id and n.no_show; -- removes the app's no-show summary for it
  return old; -- lets the delete go ahead
end; -- finish
$$; -- end of the function
revoke all on function private.drop_no_show_note() from public; -- only run by the trigger below

drop trigger if exists progress_drop_no_show_note on public.sessions; -- (so re-running adds it once)
create trigger progress_drop_no_show_note -- the trigger:
  before delete on public.sessions -- before a session is deleted,
  for each row -- once per session,
  when (old.status::text = 'no_show') -- only for no-shows
  execute function private.drop_no_show_note(); -- removes its no-show summary

-- ===========================================================================
-- 5. A no-show summary stays a no-show, with no new plan
-- ===========================================================================
-- The summary guard (replaces the earlier version, same rules plus one).
create or replace function private.guard_session_note() -- runs before a summary is changed
returns trigger -- a trigger function
language plpgsql -- plain steps
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the steps:
begin -- start
  if new.student_id is distinct from old.student_id -- the student,
     or new.tutor_id is distinct from old.tutor_id -- the tutor,
     or new.created_at is distinct from old.created_at then -- or when it was written changed:
    raise exception 'A session note cannot be moved' using errcode = '42501'; -- refused, as before
  end if; -- end of that check
  if old.no_show and (new.attendance is distinct from old.attendance or not new.no_show) then -- a no-show summary changed to say the student came:
    raise exception 'This session was recorded as a no-show. To change that, ask a CLG admin to correct the session' using errcode = '42501'; -- refused, in plain words
  end if; -- end of that check
  return new; -- otherwise the change goes ahead
end; -- finish
$$; -- end of the function

-- No new plan on a no-show summary (edits save_session_plan in place).
do $$ -- the change:
declare -- working values:
  v_def text := pg_get_functiondef('public.save_session_plan(uuid, text, text, text, text, text, uuid[])'::regprocedure); -- the function's current code
  v_mark text := E'  if char_length(btrim(coalesce(p_focus, ''''))) < 3 then'; -- the line the new check goes before
begin -- start
  if strpos(v_def, 'recorded as a no-show') > 0 then return; end if; -- already changed: nothing to do
  if strpos(v_def, v_mark) = 0 then -- not found as expected:
    raise exception 'save_session_plan has changed since this update was written. Please ask for this file to be updated.'; -- stops, in plain words
  end if; -- end of that check
  v_def := replace(v_def, v_mark, -- puts the new check first:
       E'  if v_note.no_show then -- a no-show summary (Carla, 30 Dec 2026):\n'
    || E'    raise exception ''This session was recorded as a no-show, so your plan from the last session carries over to the next one'' using errcode = ''22023''; -- plain refusal\n'
    || E'  end if; -- (end of the no-show check)\n'
    || v_mark); -- then the line that was there
  execute v_def; -- saves the changed function
end; -- finish
$$; -- end of the block

-- ===========================================================================
-- 6. Progress measures: no-show summaries are not counted as written
-- ===========================================================================
do $$ -- the change:
declare -- working values:
  v_def text := pg_get_functiondef('public.progress_measures(date, date)'::regprocedure); -- the function's current code
  v_old text := 'where n.session_date between p_from and p_to and n.tutor_id is not null'; -- the summaries it counts
begin -- start
  if strpos(v_def, 'not n.no_show') > 0 then return; end if; -- already changed: nothing to do
  if strpos(v_def, v_old) = 0 then -- not found as expected:
    raise exception 'progress_measures has changed since this update was written. Please ask for this file to be updated.'; -- stops, in plain words
  end if; -- end of that check
  v_def := replace(v_def, v_old, v_old || ' and not n.no_show'); -- leaves out the app's no-show summaries
  execute v_def; -- saves the changed function
end; -- finish
$$; -- end of the block

-- Term reviews: a no-show summary does not show the student was taught in
-- the term, so it does not start a term review offer, and it does not
-- decide which tutor writes the review (edits both functions in place).
do $$ -- the change:
declare -- working values:
  v_offers text := pg_get_functiondef('private.queue_term_reviews()'::regprocedure); -- the offers function's current code
  v_draft text := pg_get_functiondef('private.make_term_review_draft(uuid)'::regprocedure); -- the draft function's current code
  v_old_offers text := 'where n.student_id = st.id and n.tutor_id = ta.tutor_id'; -- the summaries the offers count
  v_old_draft text := 'where n.student_id = v_o.student_id and n.tutor_id = ta.tutor_id'; -- the summaries the draft counts
begin -- start
  if strpos(v_offers, 'not n.no_show') = 0 then -- not changed yet:
    if strpos(v_offers, v_old_offers) = 0 then -- not found as expected:
      raise exception 'queue_term_reviews has changed since this update was written. Please ask for this file to be updated.'; -- stops, in plain words
    end if; -- end of that check
    execute replace(v_offers, v_old_offers, v_old_offers || ' and not n.no_show'); -- leaves out no-show summaries, and saves it
  end if; -- end of the offers change
  if strpos(v_draft, 'not n.no_show') = 0 then -- not changed yet:
    if strpos(v_draft, v_old_draft) = 0 then -- not found as expected:
      raise exception 'make_term_review_draft has changed since this update was written. Please ask for this file to be updated.'; -- stops, in plain words
    end if; -- end of that check
    execute replace(v_draft, v_old_draft, v_old_draft || ' and not n.no_show'); -- leaves out no-show summaries, and saves it
  end if; -- end of the draft change
end; -- finish
$$; -- end of the block

-- ===========================================================================
-- 7. No-shows already recorded get their summary now
-- ===========================================================================
insert into public.session_notes (student_id, tutor_id, session_date, minutes, attendance, session_id, no_show) -- writes a summary:
select se.student_id, se.tutor_id, private.session_local_date(se.starts_at, se.student_id), null, 'absent', se.id, true -- the same way as the trigger,
from public.sessions se -- for each session
where se.status::text = 'no_show' -- recorded as a no-show
  and not exists (select 1 from public.session_notes n where n.session_id = se.id) -- with no summary yet
on conflict (session_id) where session_id is not null do nothing; -- (one summary per session)

-- ===========================================================================
-- 8. Training and contract wording (only exact old sentences are changed)
-- ===========================================================================
-- The "Session summary" training lesson: no summary pay for a no-show, and
-- the due time from 27 Dec 2026 (before the next session with that student,
-- or within 24 hours, whichever is first) in place of the old 6 hours. Only
-- modules still in draft are changed.
update public.training_lessons -- the training lessons:
set body = replace(replace(body, -- swaps two old sentences:
  'You are paid time after each session to write the summary and plan the next one.', -- the old pay sentence,
  'You are paid 15 minutes after each session to write the summary and plan the next one. A no-show needs no summary: when you record a no-show, the app writes it as that session''s summary, and the 15 minutes are not paid, because your plan from the last session carries over to the next one.'), -- becomes the new one;
  'Write it straight after the session, and always within 6 hours of the session ending. Families are promised it within 48 hours, and the 6 hours gives CLG time to follow up if one is missing.', -- the old due time,
  'Write it straight after the session if you can. It is due before your next session with that student, or within 24 hours of the session, whichever is first. Families are promised it within 48 hours, and the due time gives CLG time to follow up if one is missing.') -- becomes the current one
where (body like '%You are paid time after each session to write the summary%' -- only lessons that still have the old pay sentence
       or body like '%always within 6 hours of the session ending%') -- or the old due time,
  and module_id in (select id from public.training_modules where status = 'draft'); -- in modules still in draft (a published module is never changed)

-- The quiz question on when the summary is due gets the same due time.
update public.training_questions -- the quiz questions:
set options = array_replace(array_replace(options, -- swaps two answers:
      'Within 6 hours of the session ending', -- the old right answer,
      'Before your next session with that student, or within 24 hours, whichever is first'), -- becomes the current rule;
      'Before the next session', -- a wrong answer that is now half right,
      'Within 7 days of the session') -- becomes a clearly wrong one
where 'Within 6 hours of the session ending' = any(options) -- only the question with the old answer,
  and module_id in (select id from public.training_modules where status = 'draft'); -- in a module still in draft

-- The two tutor contract templates, only while they are still drafts (a
-- published template and every contract already sent or signed are left
-- exactly as they are): the no-show clause says the 15 minutes in 2.2 are
-- not paid for a no-show.
update public.employment_contract_templates -- the contract templates:
set body = replace(replace(body, -- adds one sentence to each no-show clause:
  'and neither the family nor CLG has told you the learner is running late, record a no-show in the CLG App.', -- casual 2.5: its last sentence,
  'and neither the family nor CLG has told you the learner is running late, record a no-show in the CLG App. The recorded no-show is that lesson''s session summary, so the 15 minutes in 2.2 are not paid for a no-show: your preparation from the last lesson carries over to the next one.'), -- with the new sentence after it;
  'and run the session until its normal finish time (the family loses the time they missed).', -- part-time and full-time 2.6: its last sentence,
  'and run the session until its normal finish time (the family loses the time they missed). A recorded no-show is that lesson''s session summary, so the 15 minutes in 2.2 are not paid for a no-show: your preparation from the last lesson carries over to the next one.'), -- with the new sentence after it
    updated_at = now() -- and records when it changed
where status = 'draft' -- only drafts
  and body not like '%15 minutes in 2.2 are not paid for a no-show%' -- not already changed
  and (body like '%record a no-show in the CLG App.%' or body like '%(the family loses the time they missed).%'); -- that have the old wording
