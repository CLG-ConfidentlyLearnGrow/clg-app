-- Summary: announcements to all families (Carla, 30 Nov 2026).
--
-- Full admins (owner and operations, with two-step sign-in) write one
-- announcement, for example the 2027 cancellation policy notice, and send it
-- to every family contact at once. Each person gets:
--   * an email that starts "Hi Courtney," with their own first name;
--   * a notice on their Overview page in the app, which they mark as read;
--   * a pop-up on their phone or computer, if they turned pop-ups on.
--
-- Who receives it (decided here in the database, not only in the app):
--   * "family_contacts": every parent linked to a learner, plus every bill
--     payer and extra payer (this covers adult learners who pay for
--     themselves);
--   * "payers": only bill payers and extra payers.
-- A student's own login never receives an announcement unless that student
-- pays for themselves, so billing and policy news goes to the adults.
--
-- Steps: the admin saves a draft, checks the preview (who it goes to, how
-- many people, and the email as it will look), then sends. Sending needs the
-- number of people shown in the preview, so if a family joins or leaves in
-- between, the admin is asked to check the preview again.
--
-- Law: the email is a service message about each family's existing CLG
-- sessions, not marketing, so the Spam Act 2003 does not require an
-- unsubscribe link; it still names CLG Tutoring, its ABN and how to contact
-- CLG. Emails wait until quiet hours end (9pm to 5am in the person's own
-- time). Exporting the family contact list is recorded in the audit log
-- (Privacy Act, APP 11: know who used personal information).
--
-- Safe to run more than once.

-- ---------------------------------------------------------------------------
-- 1. The tables
-- ---------------------------------------------------------------------------

-- One row per announcement (a draft until it is sent).
create table if not exists public.announcements ( -- one row per announcement
  id uuid primary key default gen_random_uuid(), -- its id
  title text not null check (char_length(title) between 3 and 150), -- the heading, also the email's subject line
  body text not null check (char_length(body) between 10 and 8000), -- the message itself
  audience text not null default 'family_contacts' check (audience in ('family_contacts', 'payers')), -- who it goes to (see the summary above)
  send_email boolean not null default true, -- whether each person is emailed
  send_app boolean not null default true, -- whether it shows in the app (and as a pop-up)
  status text not null default 'draft' check (status in ('draft', 'sent')), -- still being written, or sent
  recipient_count integer, -- how many people it was sent to (set when sent)
  created_by uuid references public.accounts (id) on delete set null, -- the admin who wrote it
  sent_by uuid references public.accounts (id) on delete set null, -- the admin who sent it
  created_at timestamptz not null default now(), -- when it was started
  updated_at timestamptz not null default now(), -- when it last changed
  sent_at timestamptz, -- when it was sent
  check (send_email or send_app), -- it must go somewhere
  check (status = 'draft' or sent_at is not null) -- a sent announcement always has a sent time
); -- end of the table
create index if not exists announcements_sent on public.announcements (sent_at desc) where status = 'sent'; -- finds the newest sent announcements quickly
alter table public.announcements enable row level security; -- turns on access rules
revoke all on public.announcements from anon, authenticated; -- no direct changes: everything goes through the functions below
grant select on public.announcements to authenticated; -- signed-in people may read, but only the rows the rules below allow

-- One row per person an announcement was sent to.
create table if not exists public.announcement_recipients ( -- one row per person per announcement
  announcement_id uuid not null references public.announcements (id) on delete cascade, -- the announcement (removed with it)
  account_id uuid not null references public.accounts (id) on delete cascade, -- the person (removed with their account)
  email_due_at timestamptz, -- when their email may go (after quiet hours); empty when not emailed
  email_id uuid unique, -- the id the email sender uses for this email (set when it is taken to send)
  emailed_at timestamptz, -- when the email was handed to Resend
  read_at timestamptz, -- when they marked it as read in the app
  created_at timestamptz not null default now(), -- when it was sent to them
  primary key (announcement_id, account_id) -- each person once per announcement
); -- end of the table
create index if not exists announcement_recipients_email_due on public.announcement_recipients (email_due_at) where emailed_at is null and email_due_at is not null; -- finds emails still to send quickly
create index if not exists announcement_recipients_unread on public.announcement_recipients (account_id) where read_at is null; -- finds a person's unread notices quickly
alter table public.announcement_recipients enable row level security; -- turns on access rules
revoke all on public.announcement_recipients from anon, authenticated; -- no direct changes: everything goes through the functions below
grant select on public.announcement_recipients to authenticated; -- people may read their own rows (rule below)

-- Records each insert, change and delete of an announcement in the audit log.
drop trigger if exists audit on public.announcements; -- removes the old trigger first, so running again does not double it
create trigger audit after insert or update or delete on public.announcements -- after every change to an announcement
  for each row execute function private.audit_change(); -- writes who did what to the audit log

-- ---------------------------------------------------------------------------
-- 2. Access rules
-- ---------------------------------------------------------------------------

-- True when the signed-in person received this announcement. Reads past the
-- access rules (security definer), so the two rules below do not loop.
create or replace function private.announcement_received(p_announcement uuid) -- takes the announcement
returns boolean -- yes or no
language sql stable security definer -- reads the recipients directly
set search_path = '' -- only fully named tables, for safety
as $$ -- the answer
  select exists ( -- whether there is
    select 1 from public.announcement_recipients r -- a recipient row
    where r.announcement_id = p_announcement and r.account_id = (select auth.uid()) -- for this announcement and the signed-in person
  ) -- end of the check
$$; -- end of the function
revoke all on function private.announcement_received(uuid) from public; -- not for everyone by default
grant execute on function private.announcement_received(uuid) to authenticated; -- the access rule below runs it

-- Full admins see every announcement; anyone else sees only sent ones they received.
drop policy if exists "announcements read" on public.announcements; -- removes the old rule first, so running again works
create policy "announcements read" on public.announcements for select to authenticated -- who may read announcements:
  using ((select private.is_admin()) or (status = 'sent' and private.announcement_received(id))); -- full admins, or a person who received it

-- People see their own recipient rows; full admins see all (to check delivery).
drop policy if exists "announcement recipients read" on public.announcement_recipients; -- removes the old rule first
create policy "announcement recipients read" on public.announcement_recipients for select to authenticated -- who may read recipient rows:
  using (account_id = (select auth.uid()) or (select private.is_admin())); -- the person themselves, or a full admin

-- ---------------------------------------------------------------------------
-- 3. Who receives an announcement
-- ---------------------------------------------------------------------------

-- Every adult family contact for an audience, one row per person per
-- family, with why they are on the list. Read by the preview, the send and
-- the export; never shown to non-admins.
create or replace function private.announcement_contacts(p_audience text) -- takes the audience
returns table (family_id uuid, account_id uuid, contact_type text) -- one row per person per family per reason
language sql stable security definer -- reads the family and billing tables whoever asks (callers check for admins)
set search_path = '' -- only fully named tables, for safety
as $$ -- the list
  select s.family_id, l.parent_id, 'Parent'::text -- parents linked to a learner,
  from public.parent_student_links l -- from the parent-learner links
  join public.students s on s.id = l.student_id -- with the learner, for the family
  where p_audience = 'family_contacts' and s.family_id is not null -- only for the "all family contacts" audience, and learners in a family
  union -- and (union also removes repeats)
  select b.family_id, b.bill_payer_id, 'Bill payer' -- each family's main bill payer,
  from public.billing_accounts b -- from the billing accounts
  where b.bill_payer_id is not null -- where one has been set
  union -- and
  select p.family_id, p.account_id, 'Extra payer' -- any extra payers sharing a bill
  from public.billing_payers p -- from the extra payers
$$; -- end of the function
revoke all on function private.announcement_contacts(text) from public; -- only used inside other functions

-- The list of people for the preview and the spreadsheet download: one row
-- per person, with their families, first name and email. Full admins only.
-- p_export true records the download in the audit log.
create or replace function public.announcement_audience(p_audience text, p_export boolean default false) -- takes the audience and whether it is a download
returns table (account_id uuid, families text, first_name text, full_name text, email text, contact_type text, learners bigint) -- one row per person
language plpgsql security definer -- reads past the access rules after checking who is asking
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
begin -- start
  if not (select private.is_admin()) then -- not owner or operations with two-step sign-in
    raise exception 'Only the owner and operations admins can see the family contact list (with two-step sign-in).' using errcode = '42501'; -- plain message
  end if; -- end of the check
  if p_audience not in ('family_contacts', 'payers') then -- not a known audience
    raise exception 'Please choose who the announcement is for.' using errcode = '22023'; -- plain message
  end if; -- end of the check
  if p_export then -- a spreadsheet download:
    perform private.log_event('export_family_contacts', 'announcements', null, jsonb_build_object('audience', p_audience)); -- records who downloaded it, and when
  end if; -- end of the download note
  return query -- hands back:
  select c.account_id, -- the person's id
    string_agg(distinct f.name, ', ' order by f.name), -- their family names (usually one)
    private.first_name(a.full_name), -- their first name, for "Hi Courtney"
    a.full_name, -- their full name
    ap.email, -- their email address
    string_agg(distinct c.contact_type, ', ' order by c.contact_type), -- parent, bill payer and/or extra payer
    (select count(*) from public.students st where st.family_id = any (array_agg(distinct c.family_id))) -- how many learners their families have
  from private.announcement_contacts(p_audience) c -- from the contacts above
  join public.families f on f.id = c.family_id -- with each family's name
  join public.accounts a on a.id = c.account_id -- with the person's name
  join public.account_private ap on ap.account_id = c.account_id -- with their email
  group by c.account_id, a.full_name, ap.email -- one row per person
  order by 2, a.full_name; -- in family order, then by name
end; -- finish
$$; -- end of the function
revoke all on function public.announcement_audience(text, boolean) from public, anon; -- not for signed-out visitors
grant execute on function public.announcement_audience(text, boolean) to authenticated; -- signed-in people can try (the admin check is inside)

-- ---------------------------------------------------------------------------
-- 4. Writing and sending
-- ---------------------------------------------------------------------------

-- Saves a new draft (no id given) or changes a draft. Full admins only.
create or replace function public.announcement_save( -- the inputs:
  p_id uuid, -- the draft (empty for a new one)
  p_title text, -- the heading and email subject
  p_body text, -- the message
  p_audience text, -- who it goes to
  p_send_email boolean, -- email it?
  p_send_app boolean -- show it in the app?
) -- end of the inputs
returns uuid -- gives back the draft's id
language plpgsql security definer -- writes to a table people cannot write to directly
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
declare -- working values:
  v_id uuid := p_id; -- the draft's id
begin -- start
  if not (select private.is_admin()) then -- not owner or operations with two-step sign-in
    raise exception 'Only the owner and operations admins can write announcements (with two-step sign-in).' using errcode = '42501'; -- plain message
  end if; -- end of the check
  if char_length(btrim(coalesce(p_title, ''))) < 3 then -- no proper heading
    raise exception 'Please give the announcement a heading (it is also the email subject).' using errcode = '22023'; -- plain message
  end if; -- end of the check
  if char_length(btrim(coalesce(p_body, ''))) < 10 then -- no proper message
    raise exception 'Please write the message.' using errcode = '22023'; -- plain message
  end if; -- end of the check
  if coalesce(p_audience, '') not in ('family_contacts', 'payers') then -- not a known audience
    raise exception 'Please choose who the announcement is for.' using errcode = '22023'; -- plain message
  end if; -- end of the check
  if not (coalesce(p_send_email, false) or coalesce(p_send_app, false)) then -- neither way ticked
    raise exception 'Please tick email, the app, or both.' using errcode = '22023'; -- plain message
  end if; -- end of the check
  if v_id is null then -- a new draft:
    insert into public.announcements (title, body, audience, send_email, send_app, created_by) -- adds it
    values (left(btrim(p_title), 150), left(btrim(p_body), 8000), p_audience, p_send_email, p_send_app, (select auth.uid())) -- with its words, audience, ways and writer
    returning id into v_id; -- and keeps its id
  else -- changing a draft:
    update public.announcements -- changes the announcement
    set title = left(btrim(p_title), 150), body = left(btrim(p_body), 8000), audience = p_audience, -- its words and audience,
      send_email = p_send_email, send_app = p_send_app, updated_at = now() -- its ways and the time
    where id = v_id and status = 'draft'; -- only while it is still a draft
    if not found then -- nothing changed: missing or already sent
      raise exception 'This announcement has already been sent, so it cannot be changed.' using errcode = '22023'; -- plain message
    end if; -- end of the check
  end if; -- end of the choice
  return v_id; -- hands back the id
end; -- finish
$$; -- end of the function
revoke all on function public.announcement_save(uuid, text, text, text, boolean, boolean) from public, anon; -- not for signed-out visitors
grant execute on function public.announcement_save(uuid, text, text, text, boolean, boolean) to authenticated; -- signed-in people can try (the admin check is inside)

-- Deletes a draft. Sent announcements are kept as a record of what families were told.
create or replace function public.announcement_delete(p_id uuid) -- takes the draft
returns void -- gives nothing back
language plpgsql security definer -- deletes from a table people cannot change directly
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
begin -- start
  if not (select private.is_admin()) then -- not owner or operations with two-step sign-in
    raise exception 'Only the owner and operations admins can delete announcements (with two-step sign-in).' using errcode = '42501'; -- plain message
  end if; -- end of the check
  delete from public.announcements where id = p_id and status = 'draft'; -- removes it, only while it is a draft
  if not found then -- nothing removed
    raise exception 'Only drafts can be deleted. A sent announcement is kept as a record of what families were told.' using errcode = '22023'; -- plain message
  end if; -- end of the check
end; -- finish
$$; -- end of the function
revoke all on function public.announcement_delete(uuid) from public, anon; -- not for signed-out visitors
grant execute on function public.announcement_delete(uuid) to authenticated; -- signed-in people can try (the admin check is inside)

-- Sends a draft to everyone in its audience. p_expected is the number of
-- people the admin saw in the preview; if the list has changed since, it
-- stops and asks them to check again. Gives back how many it went to.
create or replace function public.announcement_send(p_id uuid, p_expected integer) -- takes the draft and the number from the preview
returns integer -- how many people it was sent to
language plpgsql security definer -- writes the recipient list after checking who is asking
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
    case when v_row.send_email then private.outside_quiet_hours_for(c.account_id, now()) end -- with their email time (after quiet hours), if it is emailed
  from private.announcement_contacts(v_row.audience) c -- everyone in the audience
  join public.account_private ap on ap.account_id = c.account_id -- who has an email on record
  on conflict do nothing; -- skipping anyone already added
  update public.announcements -- marks it sent:
  set status = 'sent', sent_at = now(), sent_by = (select auth.uid()), recipient_count = v_count, updated_at = now() -- when, by whom and to how many
  where id = v_row.id; -- this announcement
  return v_count; -- hands back how many
end; -- finish
$$; -- end of the function
revoke all on function public.announcement_send(uuid, integer) from public, anon; -- not for signed-out visitors
grant execute on function public.announcement_send(uuid, integer) to authenticated; -- signed-in people can try (the admin check is inside)

-- The person marks an announcement as read, so it leaves their Overview.
create or replace function public.announcement_mark_read(p_id uuid) -- takes the announcement
returns void -- gives nothing back
language sql security definer -- changes a row people cannot change directly
set search_path = '' -- only fully named tables, for safety
as $$ -- the change
  update public.announcement_recipients set read_at = now() -- notes the time it was read
  where announcement_id = p_id and account_id = (select auth.uid()) and read_at is null -- only the signed-in person's own row, once
$$; -- end of the function
revoke all on function public.announcement_mark_read(uuid) from public, anon; -- not for signed-out visitors
grant execute on function public.announcement_mark_read(uuid) to authenticated; -- signed-in people mark their own

-- ---------------------------------------------------------------------------
-- 5. Emails (collected by the app's email sender every 5 minutes)
-- ---------------------------------------------------------------------------

-- True when an announcement email is due now.
create or replace function private.announcement_emails_waiting() -- no inputs
returns boolean -- yes or no
language sql stable security definer -- reads the queue whoever asks
set search_path = '' -- only fully named tables, for safety
as $$ -- the answer
  select exists ( -- whether there is
    select 1 from public.announcement_recipients r -- a recipient row
    where r.emailed_at is null and r.email_due_at is not null and r.email_due_at <= now() -- whose email is due and not yet sent
  ) -- end of the check
$$; -- end of the function
revoke all on function private.announcement_emails_waiting() from public; -- only used inside other functions

-- Hands due emails to the sender and marks them sent. Each greets the person
-- by first name. Emails more than 7 days late are dropped (the notice still
-- shows in the app), so nobody gets old news by email.
create or replace function public.announcement_emails_claim(p_limit integer default 50) -- takes how many at most
returns table (id uuid, email text, first_name text, subject text, body text, link text, button text, footer text) -- one email per row
language plpgsql security definer -- reads and marks the queue
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
begin -- start
  update public.announcement_recipients r set emailed_at = now() -- first, marks very late ones as dealt with (no email):
  where r.emailed_at is null and r.email_due_at is not null and r.email_due_at <= now() - interval '7 days'; -- due more than 7 days ago
  return query -- then hands back:
  with due as ( -- the emails to send:
    select r.announcement_id, r.account_id from public.announcement_recipients r -- each recipient row
    where r.emailed_at is null and r.email_due_at is not null and r.email_due_at <= now() -- due and not yet sent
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
revoke all on function public.announcement_emails_claim(integer) from public, anon, authenticated; -- the server only
grant execute on function public.announcement_emails_claim(integer) to service_role; -- the email sender

-- Puts emails back if sending failed (only ones taken in the last hour).
create or replace function public.announcement_emails_release(p_ids uuid[]) -- takes the email ids
returns void -- gives nothing back
language sql security definer -- changes the queue
set search_path = '' -- only fully named tables, for safety
as $$ -- the change
  update public.announcement_recipients set email_id = null, emailed_at = null -- clears the email marks
  where email_id = any (p_ids) and emailed_at > now() - interval '1 hour' -- for those emails, taken in the last hour
$$; -- end of the function
revoke all on function public.announcement_emails_release(uuid[]) from public, anon, authenticated; -- the server only
grant execute on function public.announcement_emails_release(uuid[]) to service_role; -- the email sender

-- Wakes the email sender for announcement emails too. The shared check is
-- extended rather than copied, so changes other modules made to it stay.
do $$ -- a small block of code
declare -- working values:
  v_def text; -- the shared check's code
begin -- start
  if to_regprocedure('private.emails_waiting()') is null then -- the shared check is not there
    return; -- nothing to do
  end if; -- end of the check
  v_def := replace(pg_catalog.pg_get_functiondef('private.emails_waiting()'::regprocedure), chr(13), ''); -- reads its current code (without Windows line endings)
  if strpos(v_def, 'private.announcement_emails_waiting()') = 0 then -- not added yet
    v_def := regexp_replace(v_def, '\s*\$function\$\s*$', E'\n  or private.announcement_emails_waiting()\n$function$\n'); -- adds "or an announcement email is waiting" at the end
    execute v_def; -- saves the new code
  end if; -- end of the check
end; -- finish
$$; -- end of the block

-- ---------------------------------------------------------------------------
-- 6. Pop-ups (the list of pop-ups due, now including announcements)
-- ---------------------------------------------------------------------------

-- The same list as in the push_notifications migration, with one more
-- source at the end: announcements shown in the app, unread, sent in the
-- last 12 hours (so ones held overnight still go at 5am). Like every pop-up,
-- it carries no details, only "open the app".
create or replace function private.push_due(p_now timestamptz) -- takes the moment to check
returns table (source text, source_id uuid, account_id uuid, title text, body text, link text, urgent boolean) -- one row per pop-up
language sql stable security definer -- reads the notice tables whoever asks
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
      false as urgent -- never skips quiet hours
    from public.session_notices n -- from the session notices
    left join public.sessions x on x.id = n.session_id -- with the session, if there is one
    where n.deliver_at <= p_now and n.deliver_at > p_now - interval '2 hours' -- arrived in the last 2 hours
      and n.read_at is null -- not read yet
      and (n.kind not in ('reminder_first', 'reminder_final') or (x.status = 'scheduled' and x.starts_at > p_now)) -- a reminder only while its session is still on and still to come
    union all -- and
    select 'progress', n.id, n.account_id, -- progress notices (session updates and note reminders):
      'Progress update', -- the title
      'There is a new progress notice. Open the CLG app for the details.', -- the message
      '/dashboard', -- opens the dashboard, where progress notices show
      false -- never skips quiet hours
    from public.progress_notices n -- from the progress notices
    where n.deliver_at <= p_now and n.deliver_at > p_now - interval '2 hours' -- arrived in the last 2 hours
      and n.read_at is null -- not read yet
    union all -- and
    select 'help_chat', e.id, e.account_id, -- help chat "new message" notices:
      'New help chat message', -- the title
      'You have a new message in the CLG help chat. Open the CLG app to read it.', -- the message (never the message itself)
      '/help/' || e.chat_id::text, -- opens that chat
      false -- never skips quiet hours
    from public.help_chat_emails e -- from the help chat's notice queue
    where e.send_after <= p_now and e.send_after > p_now - interval '12 hours' -- due, and not more than 12 hours ago (so ones held overnight still go at 5am)
      and not exists (select 1 from public.help_chat_reads r where r.chat_id = e.chat_id and r.account_id = e.account_id and r.last_read_at >= e.created_at) -- not read in the app since
      and (exists (select 1 from public.help_chat_members m where m.chat_id = e.chat_id and m.account_id = e.account_id) -- still in the chat,
        or exists (select 1 from public.admin_profiles ap join public.account_roles ar on ar.account_id = ap.account_id and ar.role = 'admin' where ap.account_id = e.account_id)) -- or still an admin
    union all -- and
    select 'lateness', e.id, e.account_id, -- "your tutor is running late" notices:
      'Your tutor is running late', -- the title (no names)
      'Your tutor has let CLG know they are running late. Open the CLG app for the details.', -- the message
      '/dashboard', -- opens the dashboard
      false -- never skips quiet hours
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
      and c.created_at <= p_now and c.created_at > p_now - interval '12 hours' -- raised in the last 12 hours (so ones held overnight still go at 5am)
    union all -- and
    select 'announcement', r.announcement_id, r.account_id, -- announcements to families (Carla, 30 Nov 2026):
      'News from CLG', -- the title (no details)
      'CLG has sent you an important notice. Open the CLG app to read it.', -- the message (no details)
      '/home', -- opens their Overview, where the notice shows
      false -- never skips quiet hours
    from public.announcement_recipients r -- from the recipient rows
    join public.announcements a on a.id = r.announcement_id -- with the announcement
    where a.send_app -- only announcements shown in the app
      and r.read_at is null -- not read yet
      and r.created_at <= p_now and r.created_at > p_now - interval '12 hours' -- sent in the last 12 hours (so ones held overnight still go at 5am)
  ) -- end of the notices
  select n.source, n.source_id, n.account_id, n.title, n.body, n.link, n.urgent -- hands back each pop-up
  from notices n -- from the notices above
  where exists (select 1 from public.push_subscriptions s where s.account_id = n.account_id) -- only for people with a device turned on
    and not exists (select 1 from public.push_sent ps where ps.source = n.source and ps.source_id = n.source_id and ps.account_id = n.account_id) -- not sent already
    and (n.urgent or private.outside_quiet_hours_for(n.account_id, p_now) = p_now) -- outside that person's quiet hours (unless urgent)
$$; -- end of the function
revoke all on function private.push_due(timestamptz) from public; -- only used inside other functions
