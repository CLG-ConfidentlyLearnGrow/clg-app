-- Summary: two changes to new tutors' safety training (Carla, 1 Jan 2027).
--
-- 1. Leeway for the first session. Carla chose "Leeway for the first
--    session": a new tutor's first session goes ahead even if their
--    compulsory safety modules are not finished yet (the law needs their
--    checks, such as the WWCC and RRHAN-EC, before they work with a child,
--    and those are already needed before they can be matched). The modules
--    must then be finished at least 24 hours before their next session. If
--    they are not, the app cancels that session as a CLG cancellation (the
--    family gets full credit and is not charged), and keeps doing so for
--    each later session until the modules are done. The tutor, the family
--    and admins are told.
--
-- 2. Tutors of adults only. Carla: "if the student is an adult, the tutors
--    no longer need to do all of these". A tutor (not admin staff) whose
--    students are all adults (18 or over) does not need the modules marked
--    "Only for tutors of children" (the three child safety modules). They
--    show as optional. They still do the conduct, boundaries and privacy
--    modules, which apply to adults too. Before such a tutor can be matched
--    with a student under 18, they must finish those child safety modules.
--
-- What changes:
--   a. training_modules.children_only (the new tick box in Training setup),
--      set for the three "Child safety:" modules the first time this runs.
--   b. private.training_student_is_adult and private.training_adults_only.
--   c. training_state gives "optional" for a children-only module to a
--      tutor of adults only; certification and the "done in order" rule
--      skip optional modules.
--   d. A rule on matches (tutor_assignments): a tutor of adults only cannot
--      be matched with a student under 18 until the child safety modules
--      are done.
--   e. private.training_block_checks (every 15 minutes) now also cancels a
--      tutor's later sessions, from 24 hours before, while their safety
--      modules are still not done after their first session.
--   f. A scheduling step to cancel a session for this reason (scheduling
--      owns sessions; training only calls this step).
--   g. The handbook line about new tutors.
--
-- Safe to run more than once. Run after 20261231100100.

-- ---------------------------------------------------------------------------
-- a. Which modules are only for tutors of children.
-- ---------------------------------------------------------------------------
alter table public.training_modules add column if not exists children_only boolean not null default false; -- true: only needed by people who may work with children
do $$ -- a one-off block
begin -- start
  if not exists (select 1 from public.training_modules where children_only) then -- not set yet (so a later change in Training setup is kept):
    update public.training_modules set children_only = true where title like 'Child safety:%'; -- the three child safety modules
  end if; -- end of the check
end; -- finish
$$; -- end of the block

-- ---------------------------------------------------------------------------
-- b. Who counts as an adult student, and who tutors only adults.
-- ---------------------------------------------------------------------------
-- A student is an adult when their date of birth shows they are 18 or
-- over, or (with no date of birth) they are listed as an adult learner.
create or replace function private.training_student_is_adult(p_student uuid) -- takes the student
returns boolean language sql stable security definer -- true or false; reads with the owner's rights
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the answer:
  select coalesce((select case when st.date_of_birth is not null then st.date_of_birth <= (private.training_today() - interval '18 years')::date -- 18 or over by their birthday,
                               else st.year_level = 'Adult learner' end -- or an adult learner (no birthday given)
                   from public.students st where st.id = p_student), false) -- (not found: not an adult, to be safe)
$$; -- end of the function
revoke all on function private.training_student_is_adult(uuid) from public, anon, authenticated; -- only used inside the database

-- A tutor (not admin staff, who see children's records) whose current and
-- booked students are all adults, with at least one student.
create or replace function private.training_adults_only(p_account uuid) -- takes the tutor
returns boolean language sql stable security definer -- true or false; reads with the owner's rights
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the answer:
  with mine as ( -- the tutor's students:
    select ta.student_id from public.tutor_assignments ta -- from their matches
    where ta.tutor_id = p_account and (ta.ends_on is null or ta.ends_on >= current_date) -- that have not ended
    union -- plus
    select se.student_id from public.sessions se -- from their sessions
    where se.tutor_id = p_account and se.status::text = 'scheduled' and se.ends_at > now() -- still to come
  ) -- end of the students
  select private.account_has_role(p_account, 'tutor') -- a tutor,
    and not private.account_has_role(p_account, 'admin') -- not admin staff,
    and exists (select 1 from mine) -- with at least one student,
    and not exists (select 1 from mine where not private.training_student_is_adult(mine.student_id)) -- and none under 18
$$; -- end of the function
revoke all on function private.training_adults_only(uuid) from public, anon, authenticated; -- only used inside the database

-- ---------------------------------------------------------------------------
-- c. Children-only modules are optional for tutors of adults only.
-- ---------------------------------------------------------------------------
-- Edits training_state, training_cert and training_finish in place, each
-- with one small change, so every other rule in them stays as it is.
do $$ -- a one-off block
declare -- working values:
  v_def text; -- a function's current code
  v_old text; -- the text being changed
begin -- start
  -- training_state: a new case before "not compulsory".
  v_def := replace(pg_get_functiondef('private.training_state(uuid, uuid)'::regprocedure), chr(13), ''); -- reads its code
  v_old := E'  if not m.required then -- not compulsory:\n'; -- the line the new case goes before
  if strpos(v_def, 'training_adults_only') = 0 then -- not changed yet:
    if strpos(v_def, v_old) = 0 then raise exception 'private.training_state has changed since this update was written. Ask for an updated file.'; end if; -- stops, so nothing half-changes
    execute replace(v_def, v_old,
      E'  if m.children_only and private.training_adults_only(p_account) then -- only for tutors of children, and their students are all adults (Carla, 1 Jan 2027):\n'
      || E'    return query select ''optional''::text, null::date, c.completed_on, c.expires_on, c.id; -- not needed (shown as optional)\n'
      || E'    return; -- finished\n'
      || E'  end if; -- end of the adults-only case\n'
      || v_old); -- (then the "not compulsory" case, as before)
  end if; -- end of training_state
  -- training_cert: optional modules are not counted as needed.
  v_def := replace(pg_get_functiondef('private.training_cert(uuid)'::regprocedure), chr(13), ''); -- reads its code
  v_old := 'select count(*), count(*) filter (where st.state in (''done'', ''renew_soon'')) into v_needed, v_done'; -- the count
  if strpos(v_def, v_old) > 0 then -- not changed yet:
    execute replace(v_def, v_old, 'select count(*) filter (where st.state <> ''optional''), count(*) filter (where st.state in (''done'', ''renew_soon'')) into v_needed, v_done'); -- counts only the modules they need
  elsif strpos(v_def, 'st.state <> ''optional''') = 0 then -- neither the old nor the new count:
    raise exception 'private.training_cert has changed since this update was written. Ask for an updated file.'; -- stops
  end if; -- end of training_cert
  -- training_finish: an optional earlier module does not hold up "done in order" modules.
  v_def := replace(pg_get_functiondef('public.training_finish(uuid, integer[])'::regprocedure), chr(13), ''); -- reads its code
  v_old := 'private.training_fits(auth.uid(), e.audience) and s.state not in (''done'', ''renew_soon''))'; -- the in-order check
  if strpos(v_def, v_old) > 0 then -- not changed yet:
    execute replace(v_def, v_old, 'private.training_fits(auth.uid(), e.audience) and s.state not in (''done'', ''renew_soon'', ''optional''))'); -- skips optional ones
  elsif strpos(v_def, '''renew_soon'', ''optional''') = 0 then -- neither the old nor the new check:
    raise exception 'public.training_finish has changed since this update was written. Ask for an updated file.'; -- stops
  end if; -- end of training_finish
end; -- finish
$$; -- end of the block

-- ---------------------------------------------------------------------------
-- d. A tutor of adults only needs the child safety modules before a child.
-- ---------------------------------------------------------------------------
create or replace function private.training_child_match_check() -- runs before a match is added or changed
returns trigger language plpgsql security definer -- a trigger function; runs with the owner's rights
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the steps:
declare v_left text; -- the child safety modules not done
begin -- start of the steps
  if private.is_backend() then return new; end if; -- the app's own background jobs skip this check
  if new.ends_on is not null and new.ends_on < current_date then return new; end if; -- recording a past match is allowed
  if private.training_student_is_adult(new.student_id) then return new; end if; -- an adult student: nothing to check
  if not private.training_adults_only(new.tutor_id) then return new; end if; -- the tutor already tutors children (the usual rules apply)
  select string_agg('"' || m.title || '"', ', ' order by m.position) into v_left -- lists the child safety modules not done:
  from public.training_modules m -- from the modules
  where m.status = 'published' and m.required and m.children_only and private.training_fits(new.tutor_id, m.audience) -- compulsory, for tutors of children, for this tutor,
    and not exists (select 1 from public.training_completions c -- with no completion
      where c.account_id = new.tutor_id and c.module_id = m.id and c.module_version = m.version -- of the current version
        and (c.expires_on is null or c.expires_on >= private.training_today())); -- that still counts
  if v_left is not null then -- some are not done:
    raise exception 'This tutor has only tutored adults so far. Before they can be matched with a student under 18, they need to finish %.', v_left -- refuses, in plain words
      using errcode = '23514'; -- (the "rule broken" error code)
  end if; -- end of the check
  return new; -- all fine: the match goes ahead
end; -- end of the steps
$$; -- end of the function
revoke all on function private.training_child_match_check() from public, anon, authenticated; -- only used by the trigger
drop trigger if exists training_child_match_check on public.tutor_assignments; -- removes the old trigger (so this file can run twice)
create trigger training_child_match_check before insert or update of tutor_id, student_id on public.tutor_assignments -- before a match is made or changed
  for each row execute function private.training_child_match_check(); -- checks the child safety modules

-- ---------------------------------------------------------------------------
-- f. Scheduling: cancel a session because the tutor's safety training is
--    not done (scheduling owns sessions; training calls this step).
-- ---------------------------------------------------------------------------
create or replace function private.cancel_for_training_hold(p_session uuid) -- takes the session
returns boolean language plpgsql security definer -- gives back whether it was cancelled; runs with the owner's rights
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the steps:
begin -- start of the steps
  update public.sessions -- cancels it:
  set status = 'cancelled', cancelled_at = now(), cancelled_by = null, -- now, by the system,
      cancelled_by_role = 'admin', cancel_reason_kind = 'other', -- as a CLG cancellation (full credit, nothing to pay),
      cancel_reason = 'Cancelled by CLG because the tutor has not yet finished their compulsory safety training. You are not charged for this session.' -- the reason everyone sees
  where id = p_session and status = 'scheduled'; -- this session, if still booked
  return found; -- whether it was cancelled (the usual cancellation notices go to the family and tutor)
end; -- end of the steps
$$; -- end of the function
revoke all on function private.cancel_for_training_hold(uuid) from public, anon, authenticated; -- only used inside the database

-- ---------------------------------------------------------------------------
-- e. The 15-minute check: first session leeway, then later sessions held.
-- ---------------------------------------------------------------------------
-- The safety modules a person still needs (not done, and not optional).
create or replace function private.training_safety_left(p_account uuid) -- takes the person
returns text language sql stable security definer -- gives back the module names (or nothing); reads with the owner's rights
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the answer:
  select string_agg('"' || m.title || '"', ', ' order by m.position) -- lists them
  from public.training_modules m -- from the modules
  cross join lateral private.training_state(p_account, m.id) s -- with where the person is up to
  where m.status = 'published' and m.holds_matching and m.audience <> 'admin' -- published safety modules for tutors,
    and private.training_fits(p_account, m.audience) -- that are for this person,
    and s.state not in ('done', 'renew_soon', 'optional') -- and still needed
$$; -- end of the function
revoke all on function private.training_safety_left(uuid) from public, anon, authenticated; -- only used inside the database

create or replace function private.training_block_checks() -- no inputs: checks every block and later session due a check
returns integer language plpgsql security definer -- gives back how many tutors had modules left at the first check; runs with the owner's rights
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the steps:
declare -- working values:
  r record; -- one block or session at a time
  v_left text; -- the safety modules not finished
  n int := 0; -- how many tutors had modules left
begin -- start of the steps
  -- 1. 30 minutes before the first session: tell them what is left. The first session goes ahead (Carla chose the leeway, 1 Jan 2027).
  for r in -- each block due a check:
    select tb.account_id, tb.ends_at, a.full_name -- the tutor, when the session starts, and their name
    from public.training_blocks tb join public.accounts a on a.id = tb.account_id -- from the blocks, with the tutor's account
    where tb.checked_at is null -- not checked yet,
      and tb.ends_at - interval '30 minutes' <= now() -- the preparation time has begun,
      and tb.ends_at > now() - interval '1 day' -- (and it was not long ago, so old blocks are not reported)
  loop -- for each one:
    update public.training_blocks set checked_at = now() where account_id = r.account_id; -- marks it checked (so it runs once)
    v_left := private.training_safety_left(r.account_id); -- the safety modules not finished
    if v_left is not null then -- some are not finished:
      perform private.notify_admins('Safety training not finished: ' || coalesce(r.full_name, 'a new tutor'), -- admins are told
        coalesce(r.full_name, 'A new tutor') || ' has not finished ' || v_left || '. Their first session at ' || private.when_text(r.ends_at) -- who, what and when
        || ' can still go ahead, as their checks are needed before any match. The modules must be finished at least 24 hours before their next session, or the app cancels that session (full credit to the family). New matches are held until they are done.'); -- what happens
      perform private.add_notice(r.account_id, null, null, 'check_renewal', 'Please finish your safety training', -- the tutor is told
        'Your first session can go ahead, but these compulsory modules are not finished yet: ' || v_left -- what is left
        || '. Please finish them under Training, for example straight after your first session today (a working day). They must be done at least 24 hours before your next session, or CLG cancels that session and you are not paid for it.', now()); -- by when, and what happens
      n := n + 1; -- counts them
    end if; -- end of the case
  end loop; -- end of the blocks
  -- 2. Later sessions: cancelled from 24 hours before while the safety modules are still not done.
  for r in -- each later session starting within 24 hours, for a tutor whose first session has started:
    select se.id, se.starts_at, se.tutor_id, a.full_name -- the session, when, the tutor and their name
    from public.training_blocks tb -- from the blocks
    join public.sessions se on se.tutor_id = tb.account_id -- with the tutor's sessions
    join public.accounts a on a.id = tb.account_id -- and the tutor's account
    where tb.ends_at <= now() -- the first session has started,
      and se.id is distinct from tb.session_id -- this is a later session (not the first one),
      and se.status::text = 'scheduled' and se.starts_at > now() and se.starts_at <= now() + interval '24 hours' -- still booked, within 24 hours
    order by se.starts_at -- earliest first
  loop -- for each one:
    v_left := private.training_safety_left(r.tutor_id); -- the safety modules not finished
    if v_left is not null and private.cancel_for_training_hold(r.id) then -- still not done, and the session is now cancelled:
      perform private.notify_admins('Session cancelled: safety training not finished', -- admins are told
        coalesce(r.full_name, 'A tutor') || ' has still not finished ' || v_left || ', so their session at ' || private.when_text(r.starts_at) -- who, what and which session
        || ' was cancelled as a CLG cancellation (full credit to the family). Later sessions are cancelled the same way until the modules are done.'); -- what happened
    end if; -- end of the case
  end loop; -- end of the sessions
  return n; -- how many had modules left at the first check
end; -- end of the steps
$$; -- end of the function
revoke all on function private.training_block_checks() from public, anon, authenticated; -- for the database's own use

-- ---------------------------------------------------------------------------
-- g. The handbook line about new tutors (changed once).
-- ---------------------------------------------------------------------------
update public.handbook_pages -- changes handbook pages:
set body = replace(body, -- adds to the new tutor line:
  'Keep the whole 2 hours free. You can start the training when your block starts.', -- the end of that line
  'Keep the whole 2 hours free. You can start the training when your block starts. If the safety modules are not finished in time, your first session still goes ahead, but they must be done at least 24 hours before your next session, or CLG cancels that session. If all your students are adults (18 or over), you do not need the three child safety modules until you are matched with a student under 18.') -- the new sentences
where body like '%Keep the whole 2 hours free. You can start the training when your block starts.%' -- pages with the new tutor line
  and body not like '%your first session still goes ahead%'; -- that do not have the new sentences yet
