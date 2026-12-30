-- Summary: quiet hours are now each person's own choice, and they only hold
-- back pop-ups and emails, never the request itself (Carla, 29 Dec 2026).
--
-- Carla's words: "even if in quiet hours, they still receive the requests
-- (such as sessions), but the notification doesn't pop up until outside of
-- quiet hours. So the 'timer' for any request still starts when it was
-- received ... because they can change when their quiet time is." Then:
-- "For quiet time, maybe default it to not be on, but it is optional." And
-- on cancellations made in quiet hours: "Use the real time".
--
-- What changes:
--   1. Quiet hours are OFF for everyone unless they turn them on. When a
--      person turns them on, 10pm to 5am is suggested, and they can pick
--      their own times (whole or half hours, at most 12 hours long). The
--      choice is saved on their own notification choices row
--      (public.notice_settings), which they already control.
--   2. CLG's shared row (public.quiet_hours_settings) now only holds the
--      default: whether quiet hours start on or off for people who have
--      not chosen (off), and the suggested times (10pm to 5am). Owner and
--      operations admins can change the default in Sessions > Notices, so
--      the "maybe" can be switched later without new code.
--   3. Notices are no longer moved to the end of quiet hours. A request or
--      notice shows in the app at its real time, and every timer starts
--      then. Only the pop-up (and the few emails CLG still sends) waits
--      until the person's quiet hours end, checked at the moment of sending
--      with the person's current choice, so a change takes effect at once.
--   4. Check-ins open at their real time (they were held until 5am).
--   5. A cancellation made in quiet hours counts from its real time, for
--      family credit, tutor late-cancel pay, the no-show hours rule and the
--      training pay check (private.counts_from now hands the time back).
--
-- Security alerts to the owner and "immediate danger" child safety alerts
-- still ignore quiet hours. Safe to run more than once.
-- See docs/features/quiet-hours-personal.md.

-- ---------------------------------------------------------------------------
-- 1. CLG's default: off, with 10pm to 5am suggested
-- ---------------------------------------------------------------------------

-- Adds the "on for people who have not chosen" switch to CLG's shared row.
alter table public.quiet_hours_settings -- the one shared row
  add column if not exists on_by_default boolean not null default false; -- quiet hours start off for everyone (Carla, 29 Dec 2026)
alter table public.quiet_hours_settings alter column starts_at set default time '22:00'; -- the suggested start is now 10pm (decided 11-12 Dec 2026)
update public.quiet_hours_settings -- the shared row:
set starts_at = time '22:00', updated_at = now() -- moves the suggested start to 10pm,
where id and starts_at = time '21:00'; -- only if it still has the old 9pm start (an admin's own choice is left alone)
update public.quiet_hours_settings set on_by_default = false where id; -- quiet hours off by default (also when this is run again)

-- ---------------------------------------------------------------------------
-- 2. Each person's own choice
-- ---------------------------------------------------------------------------

-- Three new choices on each person's own notification choices row. Empty
-- means "use CLG's default". People already edit only their own row.
alter table public.notice_settings -- each person's notification choices
  add column if not exists quiet_on boolean, -- quiet hours on (true) or off (false); empty follows CLG's default
  add column if not exists quiet_starts time, -- their own start time; empty uses the suggested time
  add column if not exists quiet_ends time; -- their own end time; empty uses the suggested time

-- The rules for those choices, checked by the database whoever saves them.
alter table public.notice_settings drop constraint if exists notice_settings_quiet_times; -- replaces the rule if this is run again
alter table public.notice_settings add constraint notice_settings_quiet_times check ( -- the times must make sense:
  (quiet_starts is null and quiet_ends is null) -- either both empty (suggested times),
  or (quiet_starts is not null and quiet_ends is not null -- or both chosen,
      and quiet_starts <> quiet_ends -- different from each other,
      and extract(minute from quiet_starts) in (0, 30) and extract(minute from quiet_ends) in (0, 30) -- on the hour or half hour,
      and extract(second from quiet_starts) = 0 and extract(second from quiet_ends) = 0 -- with no seconds,
      and (case when quiet_ends > quiet_starts then quiet_ends - quiet_starts -- and the length (same day)
                else (quiet_ends - quiet_starts) + interval '24 hours' end) <= interval '12 hours') -- (or across midnight) is 12 hours at most, so nothing is held back for too long
); -- end of the rule

-- ---------------------------------------------------------------------------
-- 3. The quiet hours check
-- ---------------------------------------------------------------------------

-- A person's quiet hours as they stand now: whether they are on, and the
-- start and end times (their own, or CLG's default where they have not
-- chosen).
create or replace function private.quiet_hours_of(p_account uuid) -- takes the person's account id
returns table (is_on boolean, starts_at time, ends_at time) -- on or off, and the two times
language sql stable security definer -- reads their choices and the default whoever asks
set search_path = '' -- only fully named tables, for safety
as $$ -- the value
  select coalesce(ns.quiet_on, q.on_by_default, false), -- on or off: their choice, else CLG's default, else off
         coalesce(ns.quiet_starts, q.starts_at, time '22:00'), -- start: their time, else the suggested time, else 10pm
         coalesce(ns.quiet_ends, q.ends_at, time '05:00') -- end: their time, else the suggested time, else 5am
  from (select true as id) one -- always one answer, even if the shared row is missing
  left join public.quiet_hours_settings q on q.id -- CLG's default
  left join public.notice_settings ns on ns.account_id = p_account -- and the person's own choices, if any
$$; -- end of the function
revoke all on function private.quiet_hours_of(uuid) from public; -- only used inside other functions

-- Moves a time out of the given quiet hours, in the given time zone. A
-- time inside them becomes the moment they end; any other time comes back
-- unchanged. Works for hours across midnight (10pm to 5am) and within one
-- day (midnight to 6am). Uses only its inputs, so it is quick to run.
create or replace function private.outside_quiet_window(p_at timestamptz, p_tz text, p_start time, p_end time) -- the moment, time zone and quiet times
returns timestamptz -- the moment it may be sent
language plpgsql immutable -- the same inputs always give the same answer
set search_path = '' -- only fully named names, for safety
as $$ -- the steps
declare -- working values
  v_tz text := coalesce(nullif(p_tz, ''), 'Australia/Adelaide'); -- the time zone (Adelaide if none was given)
  v_local timestamp; -- the moment as a local date and time
  v_t time; -- just the local time of day
begin -- start
  if p_at is null or p_start is null or p_end is null or p_start = p_end then -- no time, or no quiet hours to apply:
    return p_at; -- nothing to move
  end if; -- checked the inputs
  v_local := p_at at time zone v_tz; -- the moment in that person's local time
  v_t := v_local::time; -- the time of day there
  if p_start > p_end then -- quiet hours cross midnight (e.g. 10pm to 5am):
    if v_t >= p_start then -- late evening, after the start:
      return ((v_local::date + 1) + p_end) at time zone v_tz; -- waits until the end time tomorrow morning
    elsif v_t < p_end then -- early morning, before the end:
      return (v_local::date + p_end) at time zone v_tz; -- waits until the end time this morning
    end if; -- checked both sides of midnight
  elsif v_t >= p_start and v_t < p_end then -- quiet hours within one day, and inside them:
    return (v_local::date + p_end) at time zone v_tz; -- waits until the end time today
  end if; -- checked the quiet hours
  return p_at; -- outside quiet hours: unchanged
end; -- finish
$$; -- end of the function
revoke all on function private.outside_quiet_window(timestamptz, text, time, time) from public; -- only used inside other functions

-- The old two-input check (a moment and a time zone) now uses CLG's
-- suggested times. Kept because older migrations call it when re-run.
create or replace function private.outside_quiet_hours(p_at timestamptz, p_tz text) -- takes a moment and a time zone
returns timestamptz -- the moment, moved out of the suggested quiet hours
language sql stable security definer -- reads the default whoever asks
set search_path = '' -- only fully named tables, for safety
as $$ -- the value
  select private.outside_quiet_window(p_at, p_tz, -- moves the moment out of
    coalesce((select q.starts_at from public.quiet_hours_settings q where q.id), time '22:00'), -- the suggested start (10pm if missing)
    coalesce((select q.ends_at from public.quiet_hours_settings q where q.id), time '05:00')) -- and the suggested end (5am if missing)
$$; -- end of the function

-- The check for one person: their own quiet hours, in their own local
-- time. If their quiet hours are off, the time comes back unchanged.
create or replace function private.outside_quiet_hours_for(p_account uuid, p_at timestamptz) -- takes the person and a moment
returns timestamptz -- the moment a pop-up or email may reach them
language sql stable security definer -- reads their details whoever asks
set search_path = '' -- only fully named tables, for safety
as $$ -- the value
  select case when q.is_on -- when their quiet hours are on:
              then private.outside_quiet_window(p_at, private.account_timezone(p_account), q.starts_at, q.ends_at) -- moved out of them, in their time zone
              else p_at end -- otherwise unchanged
  from private.quiet_hours_of(p_account) q -- their quiet hours
$$; -- end of the function

-- Whether a person is in their quiet hours at a given moment. Used when a
-- pop-up or email is about to be sent, so it always uses their current
-- choice (a change takes effect straight away).
create or replace function private.in_quiet_hours(p_account uuid, p_at timestamptz) -- takes the person and a moment
returns boolean -- true when they are in quiet hours then
language sql stable security definer -- reads their details whoever asks
set search_path = '' -- only fully named tables, for safety
as $$ -- the value
  select private.outside_quiet_hours_for(p_account, p_at) is distinct from p_at -- in quiet hours if the time would be moved
$$; -- end of the function
revoke all on function private.in_quiet_hours(uuid, timestamptz) from public; -- only used inside other functions

-- ---------------------------------------------------------------------------
-- 4. Notices show at their real time (no more moving to 5am)
-- ---------------------------------------------------------------------------

-- The triggers that moved a new notice to the end of quiet hours are
-- removed: the notice now shows in the app straight away, and only the
-- pop-up waits (section 6).
drop trigger if exists quiet_hours on public.session_notices; -- session notices: no longer moved
drop trigger if exists quiet_hours on public.progress_notices; -- progress notices: no longer moved
drop function if exists private.notice_quiet_hours(); -- the trigger's code is no longer used

-- Check-ins open at their real time for everyone (they used to wait until
-- quiet hours ended). Kept as a function because the check-in list and the
-- to-do numbers call it.
create or replace function private.check_in_due_at(p_account uuid, p_opens timestamptz) -- takes the person and the opening time
returns timestamptz -- when the check-in opens for them
language sql immutable -- the same inputs always give the same answer
set search_path = '' -- only fully named names, for safety
as $$ -- the value
  select p_opens -- the real opening time (only the pop-up waits for quiet hours)
$$; -- end of the function

-- ---------------------------------------------------------------------------
-- 5. Cancellations count from their real time
-- ---------------------------------------------------------------------------

-- Carla chose "Use the real time" (29 Dec 2026): a cancellation saved in
-- quiet hours counts from when it was saved, not from 5am. Every rule that
-- uses this (family credit, tutor late-cancel pay, the no-show hours rule,
-- the training pay check) now uses the real time, with no other change.
create or replace function private.counts_from(p_at timestamptz) -- takes the moment something was done
returns timestamptz -- the moment it counts from
language sql immutable -- the same input always gives the same answer
set search_path = '' -- only fully named names, for safety
as $$ -- the value
  select p_at -- the real time
$$; -- end of the function

-- ---------------------------------------------------------------------------
-- 6. Pop-ups wait for each person's own quiet hours
-- ---------------------------------------------------------------------------

-- The pop-ups ready to send now. Same as before, except: notices are no
-- longer moved to 5am, so each source looks back 13 hours (longer than the
-- longest quiet hours allowed, 12 hours), and the quiet hours check uses
-- the person's own current choice at the moment of sending.
create or replace function private.push_due(p_now timestamptz) -- takes the moment of sending
returns table (source text, source_id uuid, account_id uuid, title text, body text, link text, urgent boolean) -- each pop-up to send
language sql stable security definer -- reads every module's notices whoever runs it
set search_path = '' -- only fully named tables, for safety
as $$ -- the list
  with notices as ( -- every notice that has arrived recently, from each module:
    select 'session'::text as source, n.id as source_id, n.account_id, -- session notices (reminders, bookings, cancellations):
      case -- a title by kind, with no details:
        when n.kind in ('reminder_first', 'reminder_final') then 'Session reminder' -- reminders
        when n.kind like 'booking%' then 'Booking update' -- booking news
        else 'Session update' -- anything else about sessions
      end as title, -- (end of the title)
      case -- the message by kind, with no details:
        when n.kind in ('reminder_first', 'reminder_final') then 'You have a session coming up. Open the CLG app for the details.' -- reminders
        else 'There is news about your sessions. Open the CLG app for the details.' -- everything else
      end as body, -- (end of the message)
      '/schedule?section=notices'::text as link, -- opens the Notices section of Sessions
      false as urgent -- waits for quiet hours
    from public.session_notices n -- from the session notices
    left join public.sessions x on x.id = n.session_id -- with the session, if there is one
    where n.deliver_at <= p_now and n.deliver_at > p_now - interval '13 hours' -- arrived in the last 13 hours (so ones held by quiet hours still go when they end)
      and n.read_at is null -- not read yet (once read in the app, no pop-up is needed)
      and (n.kind not in ('reminder_first', 'reminder_final') or (x.status = 'scheduled' and x.starts_at > p_now)) -- a reminder only while its session is still on and still to come
    union all -- and
    select 'progress', n.id, n.account_id, -- progress notices (session updates and note reminders):
      'Progress update', -- the title
      'There is a new progress notice. Open the CLG app for the details.', -- the message
      '/dashboard', -- opens the dashboard, where progress notices show
      false -- waits for quiet hours
    from public.progress_notices n -- from the progress notices
    where n.deliver_at <= p_now and n.deliver_at > p_now - interval '13 hours' -- arrived in the last 13 hours
      and n.read_at is null -- not read yet
    union all -- and
    select 'help_chat', e.id, e.account_id, -- help chat "new message" notices:
      'New help chat message', -- the title
      'You have a new message in the CLG help chat. Open the CLG app to read it.', -- the message (never the message itself)
      '/help/' || e.chat_id::text, -- opens that chat
      false -- waits for quiet hours
    from public.help_chat_emails e -- from the help chat's notice queue
    where e.send_after <= p_now and e.send_after > p_now - interval '13 hours' -- due in the last 13 hours
      and not exists (select 1 from public.help_chat_reads r where r.chat_id = e.chat_id and r.account_id = e.account_id and r.last_read_at >= e.created_at) -- not read in the app since
      and (exists (select 1 from public.help_chat_members m where m.chat_id = e.chat_id and m.account_id = e.account_id) -- still in the chat,
        or exists (select 1 from public.admin_profiles ap join public.account_roles ar on ar.account_id = ap.account_id and ar.role = 'admin' where ap.account_id = e.account_id)) -- or still an admin
    union all -- and
    select 'lateness', e.id, e.account_id, -- "your tutor is running late" notices:
      'Your tutor is running late', -- the title (no names)
      'Your tutor has let CLG know they are running late. Open the CLG app for the details.', -- the message
      '/dashboard', -- opens the dashboard
      false -- waits for quiet hours
    from public.session_lateness_emails e -- from the running-late queue
    where e.created_at <= p_now and e.created_at > p_now - interval '1 hour' -- told in the last hour (after that it is too late to help)
    union all -- and
    select 'safety_concern', c.id, c.recipient_id, -- child safety concerns, to the person they were sent to:
      case when c.immediate_danger then 'Urgent child safety alert' else 'Child safety alert' end, -- the title
      'A child safety concern was sent to you. Open the CLG app to read it.', -- the message (no details)
      '/safety/concerns', -- opens the concerns page
      c.immediate_danger -- "immediate danger" goes straight away, even in quiet hours
    from public.safety_concerns c -- from the concerns
    where c.recipient_id is not null -- sent to someone
      and c.created_at <= p_now and c.created_at > p_now - interval '13 hours' -- raised in the last 13 hours
    union all -- and
    select 'announcement', r.announcement_id, r.account_id, -- announcements to families (Carla, 30 Nov 2026):
      'News from CLG', -- the title (no details)
      'CLG has sent you an important notice. Open the CLG app to read it.', -- the message (no details)
      '/home', -- opens their Overview, where the notice shows
      false -- waits for quiet hours
    from public.announcement_recipients r -- from the recipient rows
    join public.announcements a on a.id = r.announcement_id -- with the announcement
    where a.send_app -- only announcements shown in the app
      and r.read_at is null -- not read yet
      and r.created_at <= p_now and r.created_at > p_now - interval '13 hours' -- sent in the last 13 hours
  ) -- end of the notices
  select n.source, n.source_id, n.account_id, n.title, n.body, n.link, n.urgent -- hands back each pop-up
  from notices n -- from the notices above
  where exists (select 1 from public.push_subscriptions s where s.account_id = n.account_id) -- only for people with a device turned on
    and not exists (select 1 from public.push_sent ps where ps.source = n.source and ps.source_id = n.source_id and ps.account_id = n.account_id) -- not sent already
    and (n.urgent or not private.in_quiet_hours(n.account_id, p_now)) -- not in that person's quiet hours right now (unless urgent)
$$; -- end of the function

-- ---------------------------------------------------------------------------
-- 7. Session reminders
-- ---------------------------------------------------------------------------

-- Queues reminders for sessions in the next 8 days (run every 15 min).
-- Reminders are saved at their real time (24 hr and 1 hr before). One
-- exception stays: if a person's quiet hours would hold the "1 hr before"
-- pop-up until less than 15 min before the session (a very early
-- session), that reminder comes the evening before instead, 30 min before
-- their own quiet hours start. People with quiet hours off are not affected.
create or replace function private.queue_reminders() -- no inputs
returns integer -- how many reminders were queued
language plpgsql security definer -- reads sessions and writes notices whoever runs it
set search_path = '' -- only fully named tables, for safety
as $$ -- the steps
declare -- working values
  v_count integer; -- reminders queued this time
begin -- start
  -- Reminders for sessions that were cancelled are withdrawn if not yet due.
  delete from public.session_notices n -- removes notices,
  using public.sessions x -- looking at their sessions,
  where x.id = n.session_id -- (each notice's session)
    and n.kind in ('reminder_first', 'reminder_final') -- that are reminders,
    and n.deliver_at > now() -- not yet delivered,
    and x.status <> 'scheduled'; -- for sessions no longer going ahead

  with upcoming as ( -- sessions coming up:
    select x.id, x.student_id, x.tutor_id, x.subject, x.starts_at, x.delivery, -- the session's details,
           st.full_name as student_name, tu.full_name as tutor_name, l.name as library_name -- and the names shown in the reminder
    from public.sessions x -- from sessions,
    join public.students st on st.id = x.student_id -- with the student,
    join public.accounts tu on tu.id = x.tutor_id -- the tutor,
    left join public.libraries l on l.id = x.library_id -- and the library, if any,
    where x.status = 'scheduled' -- still going ahead,
      and x.starts_at > now() -- not started yet,
      and x.starts_at <= now() + interval '8 days' -- within 8 days
  ), -- end of upcoming
  wanted as ( -- everyone who hears about each session:
    select u.*, p.account_id, p.is_tutor, -- the session, the person, and whether they are the tutor,
           24 as hours -- the first reminder is 24 hours before (decided 11-12 Dec 2026)
    from upcoming u -- for each session,
    cross join lateral private.session_people(u.student_id, u.tutor_id) p -- each person involved
  ), -- end of wanted
  rows as ( -- the reminders wanted:
    select w.account_id, w.id as session_id, 'reminder_first' as kind, -- a first reminder,
           w.starts_at - make_interval(hours => w.hours) as at, w -- 24 hours before
    from wanted w -- for each person and session
    union all -- and
    select w.account_id, w.id, 'reminder_final', -- a final reminder,
           w.starts_at - interval '1 hour', w -- 1 hr before
    from wanted w -- for each person and session
  ) -- end of rows
  insert into public.session_notices (account_id, session_id, kind, title, body, deliver_at) -- saves each reminder
  select r.account_id, r.session_id, r.kind, -- for that person, session and kind,
         case when r.kind = 'reminder_final' then 'Session in 1 hour' else 'Upcoming session' end, -- its title,
         left( -- its words (at most 1000 letters):
           case when (r.w).is_tutor -- for the tutor:
                then (r.w).subject || ' with ' || (r.w).student_name -- "Maths with Sam",
                else (r.w).student_name || ': ' || (r.w).subject || ' with ' || (r.w).tutor_name end -- for the family: "Sam: Maths with Jo",
           || ', ' || private.when_text((r.w).starts_at) || ', ' -- then when,
           || case (r.w).delivery when 'online' then 'online' when 'home' then 'at home' -- then where:
                   else coalesce((r.w).library_name, 'library') end -- online, at home, or the library
           || '.', 1000), -- (end of the words)
         case -- when it shows:
           when r.kind = 'reminder_final' -- a final reminder
                and private.outside_quiet_hours_for(r.account_id, r.at) > (r.w).starts_at - interval '15 minutes' -- whose pop-up their quiet hours would hold until too close to the start:
           then ((((r.w).starts_at at time zone private.account_timezone(r.account_id))::date - 1) -- the evening before, in their local time,
                 + ((select q.starts_at from private.quiet_hours_of(r.account_id) q) - interval '30 minutes')) -- 30 min before their quiet hours start
                at time zone private.account_timezone(r.account_id) -- (turned back into a real moment)
           else greatest(r.at, now()) -- otherwise its real time (or now, if that has passed)
         end -- end of the time
  from rows r -- for each reminder wanted
  on conflict do nothing; -- each reminder only once
  get diagnostics v_count = row_count; -- counts how many were saved
  return v_count; -- hands back the count
end; -- finish
$$; -- end of the function

-- ---------------------------------------------------------------------------
-- 8. Emails wait for each person's own quiet hours
-- ---------------------------------------------------------------------------

-- Help chat: the "new message" row is due 5 minutes from now (real time);
-- whether it is quiet hours is checked when it is sent (below).
create or replace function private.help_queue_emails(p_chat uuid, p_author uuid, p_from_clg boolean) -- the chat, who wrote, and whether CLG wrote it
returns void -- nothing back
language sql security definer -- writes the queue whoever wrote the message
set search_path = '' -- only fully named tables, for safety
as $$ -- the change
  insert into public.help_chat_emails (chat_id, account_id, send_after) -- adds an email row:
  select p_chat, who.account_id, now() + interval '5 minutes' -- for each person below, due 5 minutes from now
  from ( -- the people to tell:
    select m.account_id from public.help_chat_members m -- the members,
    where p_from_clg and m.chat_id = p_chat -- when CLG wrote it, for this chat
    union -- and
    select c.assigned_to from public.help_chats c -- the admin looking after it,
    where not p_from_clg and c.id = p_chat and c.assigned_to is not null -- when a member wrote it and someone is looking after it
    union -- and
    select ap.account_id from public.admin_profiles ap -- the owner and operations admins,
    join public.account_roles r on r.account_id = ap.account_id and r.role = 'admin' -- who still have the admin role,
    join public.help_chats c on c.id = p_chat -- (with the chat)
    where not p_from_clg and c.assigned_to is null and ap.level::text in ('owner', 'operations') -- when a member wrote it and nobody is looking after it yet
  ) who -- end of the people
  where who.account_id is not null and who.account_id is distinct from p_author -- never the writer
  on conflict (chat_id, account_id) where emailed_at is null -- when they already have one waiting for this chat:
  do update set created_at = clock_timestamp() -- keeps that one email, but marks it as about this newer message (so reading an older message does not cancel it)
$$; -- end of the function

-- Whether any help chat email can be sent now (outside each person's quiet hours).
create or replace function private.help_chat_emails_waiting() -- no inputs
returns boolean -- true when one is ready
language sql stable security definer -- reads the queue whoever asks
set search_path = '' -- only fully named tables, for safety
as $$ -- the check
  select exists ( -- is there one:
    select 1 from public.help_chat_emails -- an email row
    where emailed_at is null and send_after <= now() and created_at > now() - interval '3 days' -- not yet sent, due, and less than 3 days old
      and not private.in_quiet_hours(account_id, now()) -- and the person is not in quiet hours now
  ) -- end of the check
$$; -- end of the function

-- Hands the sender the help chat emails to send now.
create or replace function public.help_chat_emails_claim(p_limit integer default 50) -- at most this many
returns table (id uuid, email text, first_name text, subject text, body text, link text, button text, footer text) -- each email
language plpgsql security definer -- reads and marks the queue whoever runs it (the sender)
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
begin -- starts the code
  update public.help_chat_emails e -- first, skips emails no longer needed:
  set emailed_at = now() -- marked as dealt with, with no email id
  where e.emailed_at is null and e.send_after <= now() -- due ones not yet sent,
    and (exists (select 1 from public.help_chat_reads r where r.chat_id = e.chat_id and r.account_id = e.account_id and r.last_read_at >= e.created_at) -- that the person has read since,
      or not ( -- or that the person can no longer read:
        exists (select 1 from public.help_chat_members m where m.chat_id = e.chat_id and m.account_id = e.account_id) -- (a member,
        or exists (select 1 from public.admin_profiles ap join public.account_roles ar on ar.account_id = ap.account_id and ar.role = 'admin' where ap.account_id = e.account_id))); -- or still an admin)
  return query -- then hands back:
  with due as ( -- the emails to send:
    select e.id from public.help_chat_emails e -- each email row
    where e.emailed_at is null and e.send_after <= now() and e.created_at > now() - interval '3 days' -- not yet sent, due, and less than 3 days old
      and not private.in_quiet_hours(e.account_id, now()) -- and the person is not in quiet hours now
    order by e.send_after -- oldest first
    limit least(greatest(p_limit, 1), 100) -- at most the number asked for (1 to 100)
    for update skip locked -- so two senders never take the same one
  ), marked as ( -- marks them sent:
    update public.help_chat_emails e -- each row taken
    set email_id = gen_random_uuid(), emailed_at = now() -- gets a new email id and the time
    from due where e.id = due.id -- (only the ones taken)
    returning e.email_id, e.account_id, e.chat_id -- what the email needs
  ) -- end of the steps
  select m.email_id, -- the email's id
    ap.email, -- who it goes to
    private.first_name(a.full_name), -- their first name
    'New message in the CLG help chat'::text, -- the subject
    'You have a new message in the CLG help chat.' -- the message
      || E'\n\nTo keep your details private, the message is only in the app. Please sign in to read it and reply.', -- and why there are no details
    '/help/' || m.chat_id::text, -- the page the button opens (the chat)
    'Read the message'::text, -- the button's words
    'You get this email because you have a chat with CLG in the app. If you turn on quiet hours in the app, these emails wait until your quiet hours end.'::text -- the small print
  from marked m -- from the rows taken
  join public.accounts a on a.id = m.account_id -- with the person's name
  join public.account_private ap on ap.account_id = m.account_id; -- and email
end; -- ends the code
$$; -- end of the function

-- "Ask the family" emails: whether any can be sent now. (The old check
-- here no longer did anything, so these now follow each family member's
-- own quiet hours.)
create or replace function private.family_ask_emails_waiting() -- no inputs
returns boolean -- true when one is ready
language sql stable security definer -- reads the asks whoever asks
set search_path = '' -- only fully named tables, for safety
as $$ -- the check
  select exists ( -- any ask:
    select 1 from public.matching_family_asks a -- each ask
    where a.emailed_at is null -- not yet emailed
      and a.asked_at > now() - interval '3 days' -- asked in the last 3 days
      and not private.in_quiet_hours(a.account_id, now()) -- and the person is not in quiet hours now
  ) -- end of the check
$$; -- end of the function

-- Hands the sender the "Ask the family" emails to send now.
create or replace function public.family_ask_emails_claim(p_limit integer default 50) -- at most this many
returns table (id uuid, email text, first_name text, subject text, body text, link text, button text, footer text) -- each email
language plpgsql security definer -- reads and marks the asks whoever runs it (the sender)
set search_path = '' -- only fully named tables, for safety
as $$ -- the steps
begin -- start
  return query -- hand back:
  with due as ( -- the asks to email:
    select a.id from public.matching_family_asks a -- each ask
    where a.emailed_at is null -- not yet emailed
      and a.asked_at > now() - interval '3 days' -- asked in the last 3 days
      and not private.in_quiet_hours(a.account_id, now()) -- the person is not in quiet hours now
    order by a.asked_at -- oldest first
    limit least(greatest(p_limit, 1), 100) -- at most the number asked for (1 to 100)
    for update skip locked -- so two senders never take the same one
  ), marked as ( -- marks them sent:
    update public.matching_family_asks a -- each ask taken
    set email_id = gen_random_uuid(), emailed_at = now() -- a new email id and the time
    from due where a.id = due.id -- (only the ones taken)
    returning a.email_id, a.account_id, a.student_id, a.item -- what the email needs
  ) -- end of the steps
  select m.email_id, -- the email's id
    ap.email, -- who it goes to
    private.first_name(acc.full_name), -- their first name
    'Please add ' || private.first_name(s.full_name) || '''s ' || private.missing_item_label(m.item), -- the subject
    'CLG needs ' || private.first_name(s.full_name) || '''s ' || private.missing_item_label(m.item) -- the message: what is needed,
      || ' to find the right tutor and session times. Please add it in the CLG app.' -- why, and what to do,
      || E'\n\nNeed help with this? Ask CLG in the help chat in the app.', -- and where to get help
    private.missing_item_link(m.item), -- the page the button opens
    'Add it now'::text, -- the button's words
    'You are receiving this because CLG is arranging tutoring for your family.'::text -- the small print
  from marked m -- each ask taken
  join public.account_private ap on ap.account_id = m.account_id -- their email
  join public.accounts acc on acc.id = m.account_id -- their name
  join public.students s on s.id = m.student_id; -- the child's name
end; -- finish
$$; -- end of the function

-- Tutor "sessions on hold / back on" emails (switched off in the sender
-- for now): same idea, checked against the tutor's quiet hours at sending.
create or replace function public.billing_tutor_notice_emails_claim(p_limit integer default 50) -- at most this many
returns table (id uuid, email text, first_name text, subject text, body text, link text) -- each email
language sql security definer -- reads and marks the notices whoever runs it (the sender)
set search_path = '' -- only fully named tables, for safety
as $$ -- the steps
  with due as ( -- the notices to email:
    select n.id -- each notice
    from public.billing_tutor_notices n -- from the tutor notices
    join public.account_private ap on ap.account_id = n.tutor_id -- for a tutor with an email
    where n.sent_at is null -- not yet sent
      and n.created_at > now() - interval '3 days' -- made in the last 3 days
      and not private.in_quiet_hours(n.tutor_id, now()) -- and the tutor is not in quiet hours now
    order by n.created_at -- oldest first
    limit least(greatest(p_limit, 1), 100) -- at most the number asked for (1 to 100)
    for update of n skip locked -- so two senders never take the same one
  ) -- end of the list
  update public.billing_tutor_notices n -- marks them sent:
  set sent_at = now() -- with the time
  from due, public.account_private ap, public.accounts a -- (with the tutor's email and name)
  where n.id = due.id and ap.account_id = n.tutor_id and a.id = n.tutor_id -- only the ones taken
  returning n.id, ap.email, private.first_name(a.full_name), -- the id, email and first name,
    case n.kind -- the subject:
      when 'on_hold' then 'Sessions on hold: ' || coalesce((select private.first_name(s.full_name) from public.students s where s.id = n.student_id), 'a student') -- on hold
      else 'Sessions back on: ' || coalesce((select private.first_name(s.full_name) from public.students s where s.id = n.student_id), 'a student') -- or back on
    end, -- end of the subject
    case n.kind -- the message:
      when 'on_hold' then 'Sessions with ' || coalesce((select s.full_name from public.students s where s.id = n.student_id), 'this student') -- on hold:
        || ' are on hold for now. Please do not run them until CLG tells you they are back on. Your schedule in the app shows what is on.' -- what to do
      else 'Sessions with ' || coalesce((select s.full_name from public.students s where s.id = n.student_id), 'this student') -- back on:
        || ' are back on. Your schedule in the app shows the next session.' -- what to do
    end, -- end of the message
    '/schedule'::text -- the page the button opens
$$; -- end of the function

-- Announcements: each person's email is due as soon as it is sent; whether
-- it is quiet hours for them is checked when it goes (below), so it always
-- uses their current choice.
create or replace function public.announcement_send(p_id uuid, p_expected integer) -- the announcement and the number shown in the preview
returns integer -- how many people it went to
language plpgsql security definer -- writes recipient rows after checking who is asking
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
declare -- working values:
  v_row public.announcements; -- the announcement
  v_count integer; -- how many people are in the audience now
begin -- start
  if not (select private.is_admin()) then -- not owner or operations with two-step sign-in
    raise exception 'Only the owner and operations admins can send announcements (with two-step sign-in).' using errcode = '42501'; -- plain message
  end if; -- end of the check
  select * into v_row from public.announcements where id = p_id for update; -- reads it and holds it, so it cannot be sent twice at once
  if v_row.id is null then -- not there
    raise exception 'That announcement was not found.' using errcode = '22023'; -- plain message
  end if; -- end of the check
  if v_row.status <> 'draft' then -- already sent
    raise exception 'This announcement has already been sent.' using errcode = '22023'; -- plain message
  end if; -- end of the check
  select count(distinct c.account_id) into v_count -- counts each person once
  from private.announcement_contacts(v_row.audience) c -- in its audience
  join public.account_private ap on ap.account_id = c.account_id; -- who has an email on record (as the preview does)
  if v_count = 0 then -- nobody to send to
    raise exception 'There is nobody to send this to yet.' using errcode = '22023'; -- plain message
  end if; -- end of the check
  if v_count <> coalesce(p_expected, -1) then -- the list changed since the preview
    raise exception 'The number of people changed since your preview (it is now %). Please check the preview again before sending.', v_count using errcode = '22023'; -- plain message with the new number
  end if; -- end of the check
  insert into public.announcement_recipients (announcement_id, account_id, email_due_at) -- adds one row per person:
  select distinct v_row.id, c.account_id, -- this announcement, each person once,
    case when v_row.send_email then now() end -- with their email due now, if it is emailed (quiet hours are checked when it goes)
  from private.announcement_contacts(v_row.audience) c -- everyone in the audience
  join public.account_private ap on ap.account_id = c.account_id -- who has an email on record
  on conflict do nothing; -- skipping anyone already added
  update public.announcements -- marks it sent:
  set status = 'sent', sent_at = now(), sent_by = (select auth.uid()), recipient_count = v_count, updated_at = now() -- when, by whom and to how many
  where id = v_row.id; -- this announcement
  return v_count; -- hands back how many
end; -- finish
$$; -- end of the function

-- Whether any announcement email can be sent now.
create or replace function private.announcement_emails_waiting() -- no inputs
returns boolean -- true when one is ready
language sql stable security definer -- reads the recipient rows whoever asks
set search_path = '' -- only fully named tables, for safety
as $$ -- the answer
  select exists ( -- whether there is
    select 1 from public.announcement_recipients r -- a recipient row
    where r.emailed_at is null and r.email_due_at is not null and r.email_due_at <= now() -- whose email is due and not yet sent
      and not private.in_quiet_hours(r.account_id, now()) -- and the person is not in quiet hours now
  ) -- end of the check
$$; -- end of the function

-- Hands the sender the announcement emails to send now.
create or replace function public.announcement_emails_claim(p_limit integer default 50) -- at most this many
returns table (id uuid, email text, first_name text, subject text, body text, link text, button text, footer text) -- each email
language plpgsql security definer -- reads and marks the recipient rows whoever runs it (the sender)
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
begin -- start
  update public.announcement_recipients r set emailed_at = now() -- first, marks very late ones as dealt with (no email):
  where r.emailed_at is null and r.email_due_at is not null and r.email_due_at <= now() - interval '7 days'; -- due more than 7 days ago
  return query -- then hands back:
  with due as ( -- the emails to send:
    select r.announcement_id, r.account_id from public.announcement_recipients r -- each recipient row
    where r.emailed_at is null and r.email_due_at is not null and r.email_due_at <= now() -- due and not yet sent
      and not private.in_quiet_hours(r.account_id, now()) -- and the person is not in quiet hours now
    order by r.email_due_at -- oldest first
    limit least(greatest(coalesce(p_limit, 50), 1), 100) -- at most the number asked for (1 to 100)
    for update skip locked -- so two senders never take the same one
  ), marked as ( -- marks them sent:
    update public.announcement_recipients r -- each row taken
    set email_id = gen_random_uuid(), emailed_at = now() -- gets a new email id and the time
    from due where r.announcement_id = due.announcement_id and r.account_id = due.account_id -- (only the ones taken)
    returning r.email_id, r.announcement_id, r.account_id -- what the email needs
  ) -- end of the steps
  select m.email_id, -- the email's id
    ap.email, -- who it goes to
    private.first_name(a.full_name), -- their first name, for "Hi Courtney,"
    n.title, -- the subject
    n.body, -- the message
    '/home'::text, -- the page the button opens (their Overview, where the notice shows)
    'Open the CLG app'::text, -- the button's words
    ('This is a service message from CLG Tutoring (ABN 61 247 841 912) about your family''s CLG sessions. ' -- the small print: who it is from (Spam Act),
      || 'It is sent to every CLG family contact, so your reminder settings do not change it. ' -- why it arrives even with reminders off,
      || 'To contact CLG, use the help chat in the CLG app.')::text -- and how to contact CLG
  from marked m -- from the rows taken
  join public.announcements n on n.id = m.announcement_id -- with the announcement
  join public.accounts a on a.id = m.account_id -- with the person's name
  join public.account_private ap on ap.account_id = m.account_id; -- and email
end; -- finish
$$; -- end of the function

-- ---------------------------------------------------------------------------
-- 9. Owner and operations admins set CLG's default
-- ---------------------------------------------------------------------------

-- The old setter (times only) is replaced by one that also sets whether
-- quiet hours start on or off for people who have not chosen.
drop function if exists public.set_quiet_hours(time, time); -- the old two-input setter

-- Saves CLG's default quiet hours: on or off for people who have not
-- chosen, and the suggested times. People's own choices are not changed.
create or replace function public.set_quiet_hours(p_on boolean, p_starts time, p_ends time) -- on or off, and the suggested times
returns void -- nothing back
language plpgsql security definer -- writes the setting after checking who is asking
set search_path = '' -- only fully named tables, for safety
as $$ -- the steps
begin -- start
  if not (select private.is_admin()) then -- only owner and operations admins
    raise exception 'Only CLG''s owner or operations admins can change the default quiet hours' using errcode = '42501'; -- plain message
  end if; -- checked who
  if p_on is null or p_starts is null or p_ends is null then -- all three are needed
    raise exception 'Please choose on or off, and when quiet hours start and end' using errcode = '22023'; -- plain message
  end if; -- checked they are there
  if p_starts = p_ends then -- the same time would mean no quiet hours, or all day
    raise exception 'Quiet hours must start and end at different times' using errcode = '22023'; -- plain message
  end if; -- checked they differ
  if extract(minute from p_starts) not in (0, 30) or extract(minute from p_ends) not in (0, 30) -- only on the hour or half hour,
     or extract(second from p_starts) <> 0 or extract(second from p_ends) <> 0 then -- with no seconds
    raise exception 'Quiet hours start and end on the hour or half hour' using errcode = '22023'; -- plain message
  end if; -- checked the minutes
  if (case when p_ends > p_starts then p_ends - p_starts else (p_ends - p_starts) + interval '24 hours' end) > interval '12 hours' then -- longer than 12 hours:
    raise exception 'Quiet hours can be 12 hours long at most' using errcode = '22023'; -- plain message
  end if; -- checked the length
  update public.quiet_hours_settings -- saves it in the one row:
  set on_by_default = p_on, starts_at = p_starts, ends_at = p_ends, updated_at = now(), updated_by = (select auth.uid()) -- the new default, when, and who
  where id; -- (the only row)
end; -- finish
$$; -- end of the function
revoke all on function public.set_quiet_hours(boolean, time, time) from public, anon; -- not for signed-out visitors
grant execute on function public.set_quiet_hours(boolean, time, time) to authenticated; -- signed-in people (the function checks for admins)

-- ---------------------------------------------------------------------------
-- 10. Wording stored in the app
-- ---------------------------------------------------------------------------

-- The tutor training lesson "Where to go when" said notices are never sent
-- between 9pm and 5am. Only that exact sentence is replaced, so any other
-- edits Carla made to the lesson stay as they are.
update public.training_lessons -- the training lessons:
set body = replace(body, -- swaps the old sentence for the new one:
  'Notices from CLG: Sessions, then Notices. Notices are never sent between 9pm and 5am.', -- the old sentence,
  'Notices from CLG: Sessions, then Notices. Requests and notices arrive straight away, and the time to answer a request starts when it arrives. If you turn on quiet hours (Sessions, then Notices, then Your quiet hours), only pop-ups and emails wait until they end.') -- the new one
where body like '%Notices are never sent between 9pm and 5am.%'; -- only lessons that still have the old sentence

-- The two tutor contract templates, only while they are still drafts (a
-- published template and every contract already sent or signed are left
-- exactly as they are). Only the exact old sentences are replaced.
update public.employment_contract_templates -- the contract templates:
set body = replace(replace(replace(body, -- swaps three old sentences:
  ' A cancellation saved during quiet hours (3.6) counts from 5am.', -- casual 2.4: the 5am rule,
  ' This is the real time it was saved, even late at night or during anyone''s quiet hours.'), -- becomes the real time;
  'Quiet hours are 10pm to 5am by default (the family''s local time). The CLG App holds messages to families sent during quiet hours until 5am, and anything sent or done in the CLG App during quiet hours counts as sent or done at 5am.', -- casual 3.6: the old quiet hours sentence,
  'Each person can turn on quiet hours in the CLG App (10pm to 5am is suggested, in their own local time). During quiet hours, messages and requests still arrive in the CLG App straight away and any time to answer starts when they arrive; only pop-ups and emails wait until quiet hours end. Quiet hours do not change your right to disconnect described above.'), -- becomes the new one;
  'Quiet hours are 10pm to 5am by default (the family''s local time). The CLG app holds messages to families sent during quiet hours until 5am, and anything sent or done in the CLG app during quiet hours counts as sent or done at 5am.', -- part-time and full-time 3.7: the old sentence,
  'Each person can turn on quiet hours in the CLG app (10pm to 5am is suggested, in their own local time). During quiet hours, messages and requests still arrive in the CLG app straight away and any time to answer starts when they arrive; only pop-ups and emails wait until quiet hours end. Quiet hours do not change your right to disconnect described above.'), -- becomes the new one
    updated_at = now() -- and records when it changed
where status = 'draft' -- only drafts
  and (body like '%counts from 5am%' or body like '%Quiet hours are 10pm to 5am by default%'); -- that still have the old wording
