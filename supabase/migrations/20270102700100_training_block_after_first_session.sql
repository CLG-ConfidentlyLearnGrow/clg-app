-- Summary: a training block that is still to come is no longer left behind
-- once the tutor's first session has happened (found 2 Jan 2027 by a test
-- run with the clock set to 15 Mar 2027).
--
-- The problem: a new casual tutor's 2-hour training block sits before
-- their first upcoming session. If a session is then brought forward and
-- happens first (or is marked as a no-show), the tutor is no longer "new",
-- so the app stopped looking after the block. The block stayed on the old
-- day, still counted as busy time, and stopped anyone booking or moving a
-- session into those 2 hours, with the message "That time is the tutor's
-- 2-hour training block before their first session".
--
-- What changes (training module only; it writes only public.training_blocks):
--   1. private.training_place_block: when the tutor is no longer a new
--      casual tutor and their block has not started yet, the block moves
--      to the 2 hours before the session that really was their first (so
--      it is in the past and is no longer busy time). The safety modules
--      are then due on that day, the same as if the block had been there,
--      and the first session leeway (1 Jan 2027) still applies to their
--      next session. If no session has happened (for example the tutor
--      became part-time, full-time or an admin), the block is removed,
--      because the block is only for new casual tutors.
--   2. Puts right any block left behind like this already.
-- Safe to run more than once.

-- ---------------------------------------------------------------------------
-- 1. Books, moves or removes the block (copied from
--    20261231100100_training_first_student_block.sql, with the new first
--    step marked "NEW").
-- ---------------------------------------------------------------------------
create or replace function private.training_place_block(p_account uuid) -- takes the tutor
returns void language plpgsql security definer -- gives back nothing; runs with the owner's rights
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the steps:
declare -- working values:
  se public.sessions; -- their first upcoming session
  b public.training_blocks; -- their block now (if any)
  v_start timestamptz; -- when the block should start
  v_outside boolean; -- whether it sits outside their available times
  v_name text; -- the tutor's name (for admins)
  v_first public.sessions; -- NEW: their first session that has happened
begin -- start of the steps
  if p_account is null then return; end if; -- no tutor: nothing to do
  if not private.training_new_casual_tutor(p_account) then -- not a new casual tutor (or their first session has happened):
    select * into b from public.training_blocks where account_id = p_account; -- NEW: reads their block
    if b.account_id is null or b.starts_at <= now() then -- NEW: no block, or it has started or finished:
      return; -- the block (if any) stays as a record
    end if; -- NEW: end of that check
    select * into v_first from public.sessions s -- NEW: their first session that has happened:
    where s.tutor_id = p_account -- NEW: of this tutor,
      and (s.status::text in ('completed', 'no_show') or (s.status::text = 'scheduled' and s.starts_at <= now())) -- NEW: done, a no-show, or already started
    order by s.starts_at limit 1; -- NEW: the earliest
    if v_first.id is null then -- NEW: none has happened (they are no longer a casual tutor):
      delete from public.training_blocks where account_id = p_account; -- NEW: removes the block, which is only for new casual tutors
    else -- NEW: their first session happened before the block:
      update public.training_blocks set session_id = v_first.id, -- NEW: now tied to the session that really was first
        starts_at = v_first.starts_at - interval '2 hours', ends_at = v_first.starts_at, -- NEW: the 2 hours before that first session (in the past, so not busy time)
        checked_at = coalesce(checked_at, now()), updated_at = now() -- NEW: marked checked, so no late "starts soon" alert is sent
      where account_id = p_account; -- NEW: this tutor's block
    end if; -- NEW: end of those cases
    return; -- finished
  end if; -- end of that check
  select * into b from public.training_blocks where account_id = p_account; -- reads their block
  select * into se from public.sessions s -- reads their first upcoming session:
  where s.tutor_id = p_account and s.status::text = 'scheduled' and s.starts_at > now() -- booked and still to come
  order by s.starts_at limit 1; -- the earliest
  if se.id is null then -- no session to come any more (for example it was cancelled):
    delete from public.training_blocks where account_id = p_account; -- removes the block
    if b.account_id is not null then -- there was one:
      perform private.add_notice(p_account, null, null, 'check_renewal', 'Training block removed', -- tells the tutor
        'Your first session is no longer booked, so your 2-hour training block is removed. CLG will book a new one when your first student is confirmed.', now()); -- why
    end if; -- end of that case
    return; -- finished
  end if; -- end of that case
  if b.account_id is not null and b.session_id is not distinct from se.id and b.starts_at <= now() then -- the block before this session has already started:
    return; -- it is not moved part way through
  end if; -- end of that check
  v_start := private.training_block_start(se); -- the latest 2 hours inside their available times that day
  v_outside := v_start is null; -- none fit:
  if v_outside then v_start := se.starts_at - interval '2 hours'; end if; -- uses the 2 hours straight before the session
  if b.account_id is not null and b.session_id is not distinct from se.id and b.starts_at = v_start then -- already in the right place:
    return; -- nothing to change
  end if; -- end of that check
  insert into public.training_blocks (account_id, session_id, starts_at, ends_at, outside_hours, checked_at, updated_at) -- books the block:
  values (p_account, se.id, v_start, v_start + interval '2 hours', v_outside, null, now()) -- 2 hours, ending by the session start
  on conflict (account_id) do update set session_id = excluded.session_id, starts_at = excluded.starts_at, ends_at = excluded.ends_at, -- or moves it
    outside_hours = excluded.outside_hours, checked_at = null, updated_at = now(); -- (and checks it again)
  perform private.add_notice(p_account, null, null, 'check_renewal', -- tells the tutor:
    case when b.account_id is null then 'Training block booked' else 'Training block moved' end, -- booked or moved,
    'Your 2-hour training block is ' || to_char(v_start at time zone 'Australia/Adelaide', 'FMDay FMDD FMMonth, FMHH12:MI am') -- when it starts,
      || ' to ' || to_char((v_start + interval '2 hours') at time zone 'Australia/Adelaide', 'FMHH12:MI am') || ' (Adelaide time), before your first session at ' -- when it ends,
      || to_char(se.starts_at at time zone 'Australia/Adelaide', 'FMHH12:MI am') || '.' -- and the session time
      || ' Please keep the whole 2 hours free: 30 minutes to prepare for your first student, and the rest for the compulsory training modules under Training. It is all paid.' -- what it is for
      || case when v_outside then ' This is outside your usual available times. If you cannot do it, please tell CLG straight away.' else '' end, now()); -- (and a note when outside their times)
  if v_outside then -- outside their available times:
    select full_name into v_name from public.accounts where id = p_account; -- their name
    perform private.notify_admins('Training block outside available times: ' || coalesce(v_name, 'a new tutor'), -- admins are told
      coalesce(v_name, 'A new tutor') || '''s first session is at ' || private.when_text(se.starts_at) -- who and when
      || ', but 2 hours before it do not fit their available times that day. Their training block is booked for the 2 hours straight before the session. Please check they can do it, or move the session.'); -- what to do
  end if; -- end of telling admins
end; -- end of the steps
$$; -- end of the function
revoke all on function private.training_place_block(uuid) from public, anon, authenticated; -- only used inside the database

-- ---------------------------------------------------------------------------
-- 2. Puts right any block already left behind after a first session.
-- ---------------------------------------------------------------------------
do $$ -- a one-off step
declare r record; -- each tutor found
begin -- start of the steps
  for r in select tb.account_id from public.training_blocks tb -- each block
           where tb.starts_at > now() -- that has not started yet
             and not private.training_new_casual_tutor(tb.account_id) -- of a tutor who is no longer a new casual tutor
  loop -- for each one:
    perform private.training_place_block(r.account_id); -- moves it to before their real first session (or removes it)
  end loop; -- end of the loop
end; -- end of the steps
$$; -- end of the one-off step
