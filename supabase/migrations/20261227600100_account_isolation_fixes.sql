-- Summary: three small privacy fixes from the 27 Dec 2026 check that a
-- family or student login only reaches its own information (Carla asked
-- whether a hacked family account could be a way into other clients' data;
-- it cannot, and these fixes close the small gaps the check found).
--   1. The "pay rate not entered" list is for billing admins only. Families
--      could read it for their own child's sessions (the tutor's name and
--      that their pay rate was missing).
--   2. Optional two-step sign-in for families and students. Once someone has
--      turned it on, nothing in the database answers them until they have
--      entered their code, so a stolen password alone is not enough.
--   3. A new password cancels the person's private calendar links, so a link
--      copied by someone else stops working.
-- Safe to run twice. Brief: docs/features/account-isolation.md.

-- ---------------------------------------------------------------------------
-- 1. The pay problems list: billing admins (and the server) only
-- ---------------------------------------------------------------------------
-- Same list as before (sessions waiting on a tutor's pay rate), with one more
-- condition: the person asking must be an Owner, Operations or Finance admin,
-- or the server's own jobs. Anyone else gets an empty list.
create or replace view public.billing_pay_problems -- replaces the list,
with (security_invoker = true) as -- still read with the reader's own access rules
select se.id as session_id, -- the session,
       se.tutor_id as account_id, -- the tutor,
       a.full_name, -- the tutor's name,
       (se.starts_at at time zone 'Australia/Adelaide')::date as work_date, -- the day worked (Adelaide time),
       'No ' || se.level_kind || ' pay rate entered yet' as problem -- and what is missing
from public.sessions se -- from the sessions
join public.accounts a on a.id = se.tutor_id -- with the tutor's account
left join public.billing_staff_pay p on p.account_id = se.tutor_id -- and their pay rates, if any
where se.status::text in ('completed', 'no_show', 'cancelled') -- sessions that are paid for
  and se.starts_at > now() - interval '60 days' -- in the last 60 days
  and (case se.level_kind when 'tertiary' then p.tertiary_rate_cents else p.school_rate_cents end) is null -- with no rate for that kind of work
  and ((select private.is_finance_admin()) or (select private.is_backend())); -- only for billing admins or the server (checked once per read)

revoke all on public.billing_pay_problems from anon; -- nobody signed out reads it (as before)

-- ---------------------------------------------------------------------------
-- 2. Optional two-step sign-in for families and students
-- ---------------------------------------------------------------------------
-- True when the signed-in person may use the app at their current sign-in
-- level: nobody signed in (the sign-in pages and the public links), the
-- server, anyone who has entered their two-step code this time, and anyone
-- who has not turned two-step sign-in on. False only for someone who has it
-- turned on but has only entered their password so far.
create or replace function private.two_step_met() -- the check
returns boolean -- gives back yes or no
language plpgsql -- written in PL/pgSQL (so an error can be caught)
stable -- reads only, same answer within one request
security definer -- runs with the owner's rights, so it can read the sign-in factors list
set search_path = '' -- names every schema in full (safe against look-alike names)
as $$ -- the code
begin -- starts the code
  if auth.uid() is null -- nobody signed in,
     or coalesce(auth.jwt() ->> 'role', '') = 'service_role' -- or the server itself,
     or coalesce(auth.jwt() ->> 'aal', 'aal1') = 'aal2' then -- or the code has been entered this time:
    return true; -- nothing more to check (no table read, so most requests cost nothing)
  end if; -- end of the quick cases
  return not exists ( -- otherwise, allowed only if they have no
    select 1 from auth.mfa_factors f -- sign-in factor
    where f.user_id = auth.uid() and f.status::text = 'verified' -- of their own that is turned on
  ); -- end of the look-up (uses Supabase's index on user_id)
exception when others then -- the factors list could not be read (for example a Supabase change):
  return true; -- lets the request through rather than lock every family out; the app still sends them to the code page
end; -- ends the code
$$; -- end of the function
revoke all on function private.two_step_met() from public; -- nobody by default,
grant execute on function private.two_step_met() to authenticated, service_role; -- then the signed-in and server roles (the gate below runs it for everyone else)

-- Runs before every request to the database through the app's connection
-- (tables, lists and functions alike). Stops the request, with a plain
-- message, when the person has turned two-step sign-in on but has not entered
-- their code yet. The hint "two_step_needed" tells the app to open the code page.
-- It sits in the public area because it also runs for people who are not
-- signed in (public links), who cannot use the private area; calling it on
-- its own does nothing but this check.
create or replace function public.check_two_step() -- the gate
returns void -- gives back nothing (it only stops a request)
language plpgsql -- written in PL/pgSQL
stable -- reads only
security definer -- runs with the owner's rights, so it can use the private check for everyone
set search_path = '' -- names every schema in full
as $$ -- the code
begin -- starts the code
  if not private.two_step_met() then -- two-step sign-in is on but the code is not entered yet:
    raise exception 'Please enter the code from your authenticator app to finish signing in.' -- plain message,
      using errcode = '42501', hint = 'two_step_needed'; -- refused, with the hint the app looks for
  end if; -- end of the check
end; -- ends the code
$$; -- end of the function
revoke all on function public.check_two_step() from public; -- nobody by default,
grant execute on function public.check_two_step() to anon, authenticated, service_role; -- then the three app roles

-- Tells the app's database connection to run the gate before every request,
-- then asks it to reload its settings. Only on Supabase (the test database
-- has no such connection role).
do $$ -- a short block
begin -- starts the block
  if exists (select 1 from pg_catalog.pg_roles where rolname = 'authenticator') then -- on Supabase:
    alter role authenticator set pgrst.db_pre_request = 'public.check_two_step'; -- runs the gate before every request
    notify pgrst, 'reload config'; -- and makes the change take effect now
  end if; -- end of the Supabase case
end; -- ends the block
$$; -- end of the block

-- Files go through a different door, so the same rule is added to stored
-- files: a "must also be true" rule on top of each file store's own rules.
drop policy if exists "two-step sign-in finished" on storage.objects; -- removes an older copy (safe to run twice)
create policy "two-step sign-in finished" on storage.objects -- the rule:
  as restrictive -- must hold as well as the store's own rules,
  for all -- for opening, adding, changing and removing files,
  to authenticated -- for anyone signed in,
  using ((select private.two_step_met())) -- when reading or removing (checked once per request),
  with check ((select private.two_step_met())); -- and when adding or changing

-- ---------------------------------------------------------------------------
-- 3. A new password cancels private calendar links
-- ---------------------------------------------------------------------------
-- When someone's password changes (a reset, or choosing a new one), their
-- private calendar links stop working. Whoever owns the account makes a new
-- link from their Weekly calendar page when they want one.
create or replace function private.cancel_calendar_links_on_new_password() -- the step
returns trigger -- runs when a sign-in account changes
language plpgsql -- written in PL/pgSQL
security definer -- runs with the owner's rights (the person may not be signed in yet)
set search_path = '' -- names every schema in full
as $$ -- the code
begin -- starts the code
  if new.encrypted_password is distinct from old.encrypted_password then -- the password really changed:
    delete from public.family_calendar_links where account_id = new.id; -- cancels their family calendar link,
    delete from public.tutor_calendar_links where tutor_id = new.id; -- and their tutor calendar link
  end if; -- end of the check
  return new; -- lets the change carry on
end; -- ends the code
$$; -- end of the function
revoke all on function private.cancel_calendar_links_on_new_password() from public; -- only the trigger runs it

drop trigger if exists on_auth_user_password_changed on auth.users; -- removes an older copy (safe to run twice)
create trigger on_auth_user_password_changed -- the trigger:
  after update of encrypted_password on auth.users -- after a password is saved,
  for each row -- for that person,
  execute function private.cancel_calendar_links_on_new_password(); -- cancels their calendar links
