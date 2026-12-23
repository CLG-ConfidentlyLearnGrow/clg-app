-- Summary: clears every profile from the live app except the owner's, while
-- keeping the records the law says CLG must keep (Carla, 24 Dec 2026, notes
-- of 21 Dec: "Delete all profiles", "Everyone except me").
--
-- What this file adds:
--   1. public.kept_staff_records: one row per deleted staff member, holding a
--      copy of their employment and child safety records. Fair Work rules say
--      employee records (employment basis, start date, pay rates, hours) are
--      kept for 7 years, and SA Working With Children Check rules say CLG
--      keeps a record of when it checked each worker's WWCC. Only the owner
--      can read these rows, with two-step sign-in.
--   2. private.keep_staff_records(): copies one person's records into that
--      table, just before their profile is deleted.
--   3. private.purge_kept_staff_records(): removes copies once their 7 years
--      are up (Australian Privacy Principle 11.2: do not keep personal
--      information longer than needed). Runs each night.
--   4. A fix so a deleted login can come off a privacy breach record.
--   5. private.reset_profiles_except_owner(): the one-off clear-out. Carla
--      runs it herself in the Supabase SQL editor, typing her own full name.
--      It cannot be run from the app: only the database's own admin user may
--      run it.
--
-- Records that already stay without this file (their rows are not removed
-- when a profile is deleted, only the link to the login is cleared): signed
-- employment contracts (with the name and email of the person), tutor pay
-- lines (with the person's name), invoices and payments (tax records), child
-- safety concerns (with the names of the people involved), and the activity
-- log.
--
-- Safe to run more than once.

-- ---------------------------------------------------------------------------
-- 1. The kept records table
-- ---------------------------------------------------------------------------
-- One row per deleted staff member. There is no link to the login, because
-- the login is gone; the name, email and the old login id are copied in.
create table if not exists public.kept_staff_records ( -- the table, made only if it is not there yet
  id uuid primary key default gen_random_uuid(), -- the row's own id
  former_account_id uuid not null, -- the id the person's login had (kept so old records can be matched up)
  full_name text not null, -- the person's full name at the time
  email text, -- their email address at the time (if one was on file)
  roles text[] not null default '{}', -- the profiles they held (for example tutor, admin)
  reason text not null check (char_length(reason) between 3 and 300), -- why the profile was deleted
  records jsonb not null, -- the copied records, one list per kind (checks, training, hours, pay settings and so on)
  kept_at timestamptz not null default now(), -- when the copy was made
  keep_until date not null default (current_date + interval '7 years')::date -- the day after which it is removed (7 years, as Fair Work rules require)
); -- end of the table

create index if not exists kept_staff_records_until on public.kept_staff_records (keep_until); -- makes the nightly clean-up quick (it looks rows up by this date)

alter table public.kept_staff_records enable row level security; -- turns on access rules: nobody sees a row unless a rule below allows it

drop policy if exists "owner reads kept staff records" on public.kept_staff_records; -- removes an older copy of the rule, so this file can run twice
create policy "owner reads kept staff records" on public.kept_staff_records -- the only rule: reading
  for select to authenticated -- for signed-in people
  using ((select private.is_owner()) and (select private.has_aal2())); -- only the owner, signed in with two-step sign-in (wrapped in select so it is worked out once per query, for speed)

revoke insert, update, delete on public.kept_staff_records from anon, authenticated; -- nobody in the app can add, change or remove these rows; only the steps below do that

-- ---------------------------------------------------------------------------
-- 2. Copy one person's records before their profile is deleted
-- ---------------------------------------------------------------------------
-- Gathers every record the law says CLG must keep about one person into one
-- row of kept_staff_records. It makes a row only for staff (anyone with a
-- tutor or admin profile, or any employment record) and for anyone named in
-- a child safety record. Family and student test profiles hold neither, so
-- nothing of theirs is kept. Gives back true when a row was made.
create or replace function private.keep_staff_records(p_account uuid, p_reason text) -- takes: whose records, and why they are being deleted
returns boolean -- true when a copy was made
language plpgsql security definer -- reads every table past the access rules, on the database's own authority
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
declare -- the values this code keeps while it works:
  v_records jsonb; -- the copied records, built below
  v_roles text[]; -- the profiles the person holds
  v_name text; -- the person's full name
  v_email text; -- the person's email address
begin -- starts the code
  select a.full_name, p.email into v_name, v_email -- looks up the person's name and email
  from public.accounts a -- from their login details
  left join public.account_private p on p.account_id = a.id -- and their private contact details (if any)
  where a.id = p_account; -- for this person
  if v_name is null then -- no such person:
    return false; -- nothing to copy
  end if; -- end of that case

  select coalesce(array_agg(r.role::text order by r.role::text), '{}') into v_roles -- lists the profiles they hold
  from public.account_roles r where r.account_id = p_account; -- for this person

  v_records := jsonb_build_object( -- builds the copy, one list per kind of record:
    'tutor_checks', (select coalesce(jsonb_agg(to_jsonb(c) order by c.created_at), '[]') from public.tutor_checks c where c.tutor_id = p_account), -- WWCC, RRHAN-EC and first aid checks, with who verified them and when
    'training_completions', (select coalesce(jsonb_agg(to_jsonb(t) order by t.completed_at), '[]') from public.training_completions t where t.account_id = p_account), -- training finished (paid training is work time)
    'hour_logs', (select coalesce(jsonb_agg(to_jsonb(h) order by h.work_date), '[]') from public.billing_hour_logs h where h.account_id = p_account), -- hours they logged (Fair Work hours records)
    'pay_settings', (select coalesce(jsonb_agg(to_jsonb(s)), '[]') from public.billing_staff_pay s where s.account_id = p_account), -- pay rates, employment basis and start date (Fair Work employment records)
    'probations', (select coalesce(jsonb_agg(to_jsonb(b) order by b.created_at), '[]') from public.staff_probations b where b.account_id = p_account), -- introductory period records
    'departures', (select coalesce(jsonb_agg(to_jsonb(d) order by d.created_at), '[]') from public.staff_departures d where d.account_id = p_account), -- how and when they left, if they did (Fair Work termination records)
    'leaving_records', (select coalesce(jsonb_agg(to_jsonb(l) order by l.created_at), '[]') from public.leaving_records l where l.tutor_id = p_account), -- end-of-work notes for a tutor
    'job_titles', (select coalesce(jsonb_agg(to_jsonb(j)), '[]') from public.staff_job_titles j where j.account_id = p_account), -- their job title
    'policy_agreements', (select coalesce(jsonb_agg(to_jsonb(k) order by k.given_at), '[]') from public.consent_records k where k.account_id = p_account and k.student_id is null), -- when they agreed to the privacy, child safe and other policies
    'contract_ids', (select coalesce(jsonb_agg(e.id order by e.sent_at), '[]') from public.employment_contracts e where e.account_id = p_account), -- their employment contracts (the contracts themselves stay in their own table, with the name)
    'safety_concern_ids', (select coalesce(jsonb_agg(distinct x.id), '[]') from ( -- child safety concerns that name them:
        select s.id from public.safety_concerns s where p_account in (s.raised_by, s.recipient_id) -- ones they raised or were sent,
        union select p.concern_id from public.safety_concern_people p where p.account_id = p_account -- ones about them,
        union select h.concern_id from public.safety_holds h where h.tutor_id = p_account and h.concern_id is not null -- and ones that paused their work
      ) x), -- (the concerns themselves stay in their own table)
    'safety_holds', (select coalesce(jsonb_agg(to_jsonb(h) order by h.placed_at), '[]') from public.safety_holds h where h.tutor_id = p_account), -- times their work was paused for child safety
    'match_blocks', (select coalesce(jsonb_agg(to_jsonb(m)), '[]') from public.match_blocks m where m.tutor_id = p_account), -- students they must never be matched with again
    'privacy_incident_ids', (select coalesce(jsonb_agg(i.id), '[]') from public.privacy_incidents i where i.recorded_by = p_account) -- privacy breaches they recorded (the breach records themselves stay in their own table)
  ); -- end of the copy

  if not (v_roles && array['admin', 'tutor'] -- not staff,
          or exists (select 1 from jsonb_each(v_records) e where e.key <> 'policy_agreements' and jsonb_array_length(e.value) > 0)) then -- and no employment or child safety record either:
    return false; -- nothing the law says to keep, so no copy is made
  end if; -- end of that case

  insert into public.kept_staff_records (former_account_id, full_name, email, roles, reason, records) -- saves the copy
  values (p_account, v_name, v_email, v_roles, p_reason, v_records); -- with who they were and why they were deleted
  return true; -- a copy was made
end; -- end of the code
$$; -- end of the function
revoke all on function private.keep_staff_records(uuid, text) from public; -- for the database's own use only

-- ---------------------------------------------------------------------------
-- 3. Remove kept copies once their 7 years are up
-- ---------------------------------------------------------------------------
-- Deletes kept records whose keep-until day has passed, so personal
-- information is not kept longer than the law needs. Gives back how many
-- were removed.
create or replace function private.purge_kept_staff_records() -- no inputs
returns integer -- how many rows were removed
language plpgsql security definer -- removes rows people cannot remove
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
declare -- the values this code keeps while it works:
  v_count integer; -- how many were removed
begin -- starts the code
  delete from public.kept_staff_records where keep_until < current_date; -- removes copies past their keep-until day
  get diagnostics v_count = row_count; -- counts them
  return v_count; -- gives back the count
end; -- end of the code
$$; -- end of the function
revoke all on function private.purge_kept_staff_records() from public; -- for the database's own use only

do $$ -- a one-off block: schedules the nightly clean-up
begin -- starts the steps
  if exists (select 1 from pg_available_extensions where name = 'pg_cron') then -- the scheduler is available (it is on the live app, not in the test database):
    execute 'create extension if not exists pg_cron with schema pg_catalog'; -- turns it on if needed
    execute $job$ select cron.schedule('clg-purge-kept-staff-records', '20 17 * * *', 'select private.purge_kept_staff_records()') $job$; -- runs it each night at 17:20 UTC (about 3:50 am in Adelaide); the same name replaces an older schedule
  end if; -- end of that case
end; -- end of the steps
$$; -- end of the block

-- ---------------------------------------------------------------------------
-- 4. Let a deleted login's name come off a breach record
-- ---------------------------------------------------------------------------
-- The privacy breach register refuses any change to who recorded a breach.
-- When the person who recorded it has their login deleted, the database
-- clears that link, and the old rule refused it, so no such login could ever
-- be deleted. Now the link may be cleared, but only when that login is
-- really gone; every other change to who recorded it, or when the breach was
-- found, is still refused. Their name is kept in kept_staff_records (see
-- privacy_incident_ids). Same as the version in
-- 20261102000100_privacy_rights.sql apart from the marked line.
create or replace function private.stamp_privacy_incident() -- runs when a breach record is added or changed
returns trigger -- runs as part of saving
language plpgsql -- written in PL/pgSQL
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
begin -- starts the code
  if tg_op = 'INSERT' then -- a new breach record:
    new.recorded_by := auth.uid(); -- stamps who recorded it
    new.created_at := now(); -- and when
    if new.found_at > now() + interval '5 minutes' then -- the day found is in the future:
      raise exception 'The date found cannot be in the future' using errcode = '22023'; -- refuses it
    end if; -- end of that case
  else -- a change to a breach record:
    if new.found_at is distinct from old.found_at -- the day found changed,
       or (new.recorded_by is distinct from old.recorded_by -- or who recorded it changed,
           and not (new.recorded_by is null and not exists (select 1 from public.accounts a where a.id = old.recorded_by))) -- (CHANGED: unless their login was just deleted)
       or new.created_at is distinct from old.created_at then -- or when it was recorded changed:
      raise exception 'When a breach was found cannot be changed after it is recorded' using errcode = '42501'; -- refuses it
    end if; -- end of that case
  end if; -- end of the insert or change choice
  if new.serious_harm_likely is not null and new.assessed_at is null then -- the harm question was just answered:
    new.assessed_at := now(); -- stamps when it was assessed
  end if; -- end of that case
  return new; -- saves the record
end; -- end of the code
$$; -- end of the function

-- ---------------------------------------------------------------------------
-- 5. The one-off clear-out: every profile except the owner's
-- ---------------------------------------------------------------------------
-- Carla types her own full name, exactly as the app shows it. The steps:
--   a. Finds the owner with that name (there must be exactly one).
--   b. Stops, changing nothing, if anyone has a records hold (a hold means
--      records must be kept, for example for a complaint or the law).
--   c. Deletes every student record except the owner's own learner profile
--      (children with no login go here too, and families left empty).
--   d. For every other login: copies the records the law says to keep, then
--      deletes the login and everything that belongs only to it.
--   e. Removes families left with nobody in them, and unused staff invites
--      (so staff can be invited again).
-- It runs as one step: if anything fails, nothing at all is changed.
-- Gives back what it did, as a short list.
create or replace function private.reset_profiles_except_owner(p_owner_full_name text) -- takes: the owner's full name, typed to confirm
returns table (step text, how_many integer) -- the list of what was done
language plpgsql security definer -- works past the access rules, on the database's own authority
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
declare -- the values this code keeps while it works:
  v_owner uuid; -- the owner's login id
  v_count integer; -- how many owners match the name
  v_held text; -- names of anyone with a records hold
  r record; -- one record, worked through in turn
  v_students integer := 0; -- student records deleted
  v_logins integer := 0; -- logins deleted
  v_kept integer := 0; -- staff whose records were kept
  v_families integer := 0; -- empty families removed
  v_invites integer := 0; -- unused invites removed
begin -- starts the code
  -- a. Find the owner.
  select count(*), min(a.id::text)::uuid into v_count, v_owner -- counts owners with that name, and takes the id
  from public.accounts a -- from the logins
  join public.admin_profiles p on p.account_id = a.id and p.level::text = 'owner' -- who are owners
  where a.full_name = trim(p_owner_full_name); -- and whose name matches what was typed
  if v_count <> 1 then -- none, or more than one:
    raise exception 'No single owner is called "%". Type your full name exactly as the app shows it. Nothing was changed.', trim(p_owner_full_name) using errcode = '22023'; -- stops with a plain message
  end if; -- end of that case

  -- b. Stop if anyone else has a records hold.
  select string_agg(coalesce(a.full_name, s.full_name), ', ') into v_held -- lists their names
  from public.retention_holds h -- from the holds
  left join public.accounts a on a.id = h.account_id -- on a login,
  left join public.students s on s.id = h.student_id -- or on a student record,
  where h.released_at is null -- still in place
    and h.account_id is distinct from v_owner -- not on the owner,
    and (s.id is null or s.account_id is distinct from v_owner); -- and not on the owner's own learner profile
  if v_held is not null then -- someone has a hold:
    raise exception 'These records have a hold, so they must be kept: %. Release the holds first (Admin, Privacy), or ask Claude to leave these people out. Nothing was changed.', v_held using errcode = '23514'; -- stops with a plain message
  end if; -- end of that case

  -- c. Delete every student record except the owner's own.
  for r in select s.id from public.students s where s.account_id is distinct from v_owner loop -- each other student (children with no login included)
    perform private.delete_student(r.id); -- deletes them, their login if it was only a student login, and their family once it is empty
    v_students := v_students + 1; -- counts it
  end loop; -- next student

  -- d. Copy what must be kept, then delete every other login.
  for r in select a.id from public.accounts a where a.id <> v_owner loop -- each other login still here
    if private.keep_staff_records(r.id, 'Owner cleared all profiles except her own before launch (notes of 21 Dec 2026)') then -- copies their records, if the law says to keep any
      v_kept := v_kept + 1; -- counts it
    end if; -- end of that case
    delete from public.account_roles where account_id = r.id; -- removes their profiles first, while the login is still there, so the security alert for a removed admin can be saved (it emails the owner)
    delete from auth.users where id = r.id; -- deletes the login (its profile details and private details go with it)
    v_logins := v_logins + 1; -- counts it
  end loop; -- next login
  for r in select u.id from auth.users u where u.id <> v_owner and not exists (select 1 from public.accounts a where a.id = u.id) loop -- any sign-up that never finished making a profile
    delete from auth.users where id = r.id; -- deletes it too
    v_logins := v_logins + 1; -- counts it
  end loop; -- next one

  -- e. Tidy up empty families and unused invites.
  delete from public.families f -- removes families
  where not exists (select 1 from public.students s where s.family_id = f.id); -- that have no student left
  get diagnostics v_families = row_count; -- counts them
  delete from public.invitations where accepted_at is null; -- removes invites nobody used, so each person can be invited again
  get diagnostics v_invites = row_count; -- counts them

  perform private.log_event('reset_profiles', 'accounts', v_owner::text, -- notes the clear-out in the activity log
    jsonb_build_object('students', v_students, 'logins', v_logins, 'kept', v_kept)); -- with the numbers (no names)

  return query values -- gives back what was done:
    ('Student records deleted (your own learner profile kept)'::text, v_students), -- students
    ('Logins deleted (everyone except you)', v_logins), -- logins
    ('Staff whose required records were kept', v_kept), -- kept copies
    ('Empty families removed', v_families), -- families
    ('Unused invites removed', v_invites); -- invites
end; -- end of the code
$$; -- end of the function
revoke all on function private.reset_profiles_except_owner(text) from public; -- only the database's own admin user (the Supabase SQL editor) may run it; never the app
