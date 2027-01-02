-- Summary: lets a Finance admin do staff pay (test FI4, found 2 Jan 2027).
-- Admin > Billing > Staff pay > Pay rates showed a Finance admin only their
-- own line, because three things the pay page reads were open to the owner
-- and Operations only. This update opens each one to Finance, as narrowly as
-- the pay job needs, and nothing more:
--   1. Who is a tutor or an admin (account_roles): Finance now reads the
--      tutor and admin rows only, never family or student rows.
--   2. Staff emails (to match staff to their Xero Payroll employee): Finance
--      reads them through a function that gives only tutor and admin emails,
--      never phone numbers and never family or student details.
--   3. The "pay rate not entered" list: it reads sessions, which Finance may
--      not read (they hold children's details), so the list is now worked out
--      by a function that gives back only the tutor, the day and what is
--      missing, and only to billing admins or the server.
-- Safe to run more than once.

-- ---------------------------------------------------------------------------
-- 1. Finance sees who is a tutor or an admin
-- ---------------------------------------------------------------------------
-- The owner and Operations already see every role; this adds a read rule for
-- Finance limited to staff roles.
drop policy if exists "finance sees staff roles" on public.account_roles; -- removes the rule first, so this can run twice
create policy "finance sees staff roles" on public.account_roles -- a read rule on the roles table:
  for select to authenticated -- for signed-in people reading,
  using (role in ('tutor', 'admin') and (select private.is_pay_admin())); -- only tutor and admin rows, only for the owner and Finance (checked once per read)

-- ---------------------------------------------------------------------------
-- 2. Staff emails for matching to Xero Payroll
-- ---------------------------------------------------------------------------
-- Gives each tutor's and admin's account id and email, for billing admins
-- only. Runs with full access so Finance does not need to read the whole
-- contact details table (which also holds families' details and phone numbers).
create or replace function public.billing_staff_emails() -- the staff email list,
returns table (account_id uuid, email text) -- one row per staff member: their id and email,
language sql stable security definer -- reads with full access, after the check below,
set search_path = '' -- (names are written in full, so nothing can be swapped in)
as $$ -- the steps start here
  select p.account_id, p.email -- each person's id and email
  from public.account_private p -- from the contact details
  where exists ( -- only for people who hold
    select 1 from public.account_roles r -- a role
    where r.account_id = p.account_id and r.role in ('tutor', 'admin') -- of tutor or admin
  ) -- (end of the role check)
    and (select private.is_finance_admin()); -- and only when an Owner, Operations or Finance admin asks (anyone else gets nothing)
$$; -- the steps end here
revoke execute on function public.billing_staff_emails() from public, anon; -- nobody signed out can run it
grant execute on function public.billing_staff_emails() to authenticated, service_role; -- signed-in people and the server can (the check inside decides what they get)

-- ---------------------------------------------------------------------------
-- 3. The "pay rate not entered" list
-- ---------------------------------------------------------------------------
-- Works out the list with full access, then hands back only tutor, day and
-- what is missing, and only to billing admins or the server's own jobs.
create or replace function private.billing_pay_problem_rows() -- the list's rows,
returns table (session_id uuid, account_id uuid, full_name text, work_date date, problem text) -- the session, tutor, tutor's name, day and what is missing,
language sql stable security definer -- reads with full access, after the check below,
set search_path = '' -- (names are written in full, so nothing can be swapped in)
as $$ -- the steps start here
  select se.id, -- the session,
         se.tutor_id, -- the tutor,
         a.full_name, -- the tutor's name,
         (se.starts_at at time zone 'Australia/Adelaide')::date, -- the day worked (Adelaide time),
         'No ' || se.level_kind || ' pay rate entered yet' -- and what is missing
  from public.sessions se -- from the sessions
  join public.accounts a on a.id = se.tutor_id -- with the tutor's account
  left join public.billing_staff_pay p on p.account_id = se.tutor_id -- and their pay rates, if any
  where se.status::text in ('completed', 'no_show', 'cancelled') -- sessions that are paid for
    and se.starts_at > now() - interval '60 days' -- in the last 60 days
    and (case se.level_kind when 'tertiary' then p.tertiary_rate_cents else p.school_rate_cents end) is null -- with no rate for that kind of work
    and ((select private.is_finance_admin()) or (select private.is_backend())); -- only for billing admins or the server (anyone else gets nothing)
$$; -- the steps end here
revoke execute on function private.billing_pay_problem_rows() from public, anon; -- nobody signed out can run it
grant execute on function private.billing_pay_problem_rows() to authenticated, service_role; -- the list below runs it for signed-in people and the server

-- The list keeps its name and columns, so the pay page reads it as before.
create or replace view public.billing_pay_problems -- replaces the list,
with (security_invoker = true) as -- read with the reader's own access (the function above does the checking)
select session_id, account_id, full_name, work_date, problem -- the same columns as before
from private.billing_pay_problem_rows(); -- from the function above
revoke all on public.billing_pay_problems from anon; -- nobody signed out reads it (as before)
