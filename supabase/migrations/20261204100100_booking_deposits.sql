-- Summary: the booking deposit (billing module), from Carla's notes of
-- 3 Dec 2026 (plan "App changes from Carla's notes", approved by Carla on
-- 3 Dec 2026) and her pricing document (section 5):
--
--   * Families on weekly, monthly or per term plans pay a booking deposit
--     when a new student's first booking is confirmed. It equals 2 weeks of
--     that student's sessions (so it grows with session length).
--   * CLG holds it as credit and uses it for the student's last 2 weeks of
--     sessions, so families who stay pay nothing extra.
--   * If the family stops with less than 2 weeks' notice, CLG keeps it.
--   * If CLG or the tutor ends the sessions, the family gets it all back as
--     credit.
--   * Yearly packages (Student Success Program) keep their own $500 deposit,
--     so program students never pay this one.
--
-- It is SWITCHED OFF until Carla sets a start date in Billing, Prices and
-- settings ("Booking deposits from"). It stays off until the family terms
-- wording for it has been checked by the lawyer. Students who already had
-- sessions with CLG before that date never pay it.
--
-- How the daily billing run handles each deposit (billing_run_booking_deposits):
--   invoiced  -> the deposit invoice was made and is waiting to be paid
--   held      -> it is paid, and CLG holds it
--   used      -> the student's sessions are ending (2 weeks or less left, or
--                the family stopped with at least 2 weeks' notice), so it
--                became credit for the last sessions
--   returned  -> CLG or the tutor ended the sessions, so it became credit
--   kept      -> the family stopped with under 2 weeks' notice, so CLG kept it
--   void      -> the invoice was cancelled before it was paid
--
-- Only billing's own tables are written: billing_booking_deposits,
-- billing_invoices (through billing's own invoice functions),
-- billing_credits and the shared notice list. Bookings and sessions are
-- only read.

-- ===========================================================================
-- 1. A new kind of notice, and a new kind of credit
-- ===========================================================================
-- Adds "booking_deposit" to the list of notice kinds, keeping every kind
-- already allowed.
do $$ -- a one-off block
declare -- working values:
  v_def text; -- the current list of kinds, as the database writes it
begin -- start
  select pg_get_constraintdef(oid) into v_def from pg_constraint where conname = 'session_notices_kind_check'; -- reads the current list
  if v_def is null or strpos(v_def, 'booking_deposit') > 0 then return; end if; -- no list, or already added: nothing to do
  if strpos(v_def, 'ARRAY[') = 0 then -- the list is written in an unexpected way:
    raise exception 'The notice kinds list has changed since this update was written. Ask for an updated file.'; -- stops, so nothing half-changes
  end if; -- end of the check
  alter table public.session_notices drop constraint session_notices_kind_check; -- removes the old list
  execute 'alter table public.session_notices add constraint session_notices_kind_check ' -- adds the list back,
    || replace(v_def, 'ARRAY[', 'ARRAY[''booking_deposit''::text, '); -- with the new kind at the front
end; -- finish
$$; -- end of the block

-- A deposit that becomes credit is its own kind of credit, so it is easy to
-- tell apart on the family's credit list and in Xero.
alter type public.billing_credit_kind add value if not exists 'booking_deposit'; -- adds the new credit kind (safe to run again)

-- ===========================================================================
-- 2. Settings and the price item
-- ===========================================================================
alter table public.billing_settings add column if not exists booking_deposit_from date; -- deposits are taken for bookings confirmed on or after this day (empty = switched off)
alter table public.billing_settings add column if not exists booking_deposit_weeks integer not null default 2 -- how many weeks of sessions the deposit equals
  check (booking_deposit_weeks between 1 and 4); -- between 1 and 4 weeks

-- The price item used for the deposit's invoice line. The amount is worked
-- out for each student, so the price here is not used. GST-free, like the
-- curriculum tutoring it pays for.
insert into public.billing_price_items (code, name, unit, amount_cents, gst_applies, active, description) values -- adds the price item:
  ('booking_deposit', 'Booking deposit', 'once', 0, false, false, -- named "Booking deposit", worked out per student, GST-free, not picked by hand
   'Used for the line of a booking deposit invoice. The amount is 2 weeks of the student''s sessions, worked out by the app, so this price is not used.') -- what it is, for admins
on conflict (code) do nothing; -- leaves it alone if it is already there

-- ===========================================================================
-- 3. The deposits table
-- ===========================================================================
create table if not exists public.billing_booking_deposits ( -- one row per deposit
  id uuid primary key default gen_random_uuid(), -- the deposit's id
  family_id uuid not null references public.families (id) on delete cascade, -- the family that pays it
  student_id uuid not null references public.students (id) on delete cascade, -- the student it is for
  booking_id uuid references public.bookings (id) on delete set null, -- the booking that started it
  weeks integer not null check (weeks between 1 and 4), -- how many weeks of sessions it equals
  amount_cents integer not null check (amount_cents > 0), -- the amount, in cents
  invoice_id uuid references public.billing_invoices (id) on delete set null, -- the deposit's invoice
  status text not null default 'invoiced' -- where it is up to (see the list at the top)
    check (status in ('invoiced', 'held', 'used', 'returned', 'kept', 'void')), -- the allowed steps
  held_at timestamptz, -- when it was paid
  closed_at timestamptz, -- when it was used, returned, kept or cancelled
  credit_id uuid references public.billing_credits (id) on delete set null, -- the credit it became (if it did)
  note text check (char_length(note) <= 500), -- why it ended the way it did, in plain words
  created_at timestamptz not null default now() -- when it was made
); -- end of the table
create index if not exists billing_booking_deposits_student on public.billing_booking_deposits (student_id, status); -- finds a student's deposits quickly
create index if not exists billing_booking_deposits_family on public.billing_booking_deposits (family_id); -- finds a family's deposits quickly (and keeps the family link fast)
create index if not exists billing_booking_deposits_invoice on public.billing_booking_deposits (invoice_id) where invoice_id is not null; -- finds the deposit for an invoice quickly
create unique index if not exists billing_booking_deposits_one_open on public.billing_booking_deposits (student_id) -- never two open deposits for one student:
  where status in ('invoiced', 'held'); -- only one waiting or held at a time
create index if not exists billing_booking_deposits_booking on public.billing_booking_deposits (booking_id) where booking_id is not null; -- keeps the booking link fast
create index if not exists billing_booking_deposits_credit on public.billing_booking_deposits (credit_id) where credit_id is not null; -- keeps the credit link fast

alter table public.billing_booking_deposits enable row level security; -- every read goes through the rule below
revoke all on public.billing_booking_deposits from anon; -- signed-out visitors see nothing
revoke insert, update, delete, truncate on public.billing_booking_deposits from authenticated; -- only the database functions below change deposits
drop policy if exists "see own booking deposits" on public.billing_booking_deposits; -- replaces the rule if run again
create policy "see own booking deposits" on public.billing_booking_deposits for select to authenticated -- who can read deposits:
  using ( -- (the rule)
    (select private.is_finance_admin()) -- the owner, operations and Finance admins (who see billing),
    or (select private.is_family_payer(family_id)) -- and the person (or people) who pay for the family; nobody else sees money details
  ); -- end of the rule
grant select on public.billing_booking_deposits to authenticated; -- reading is allowed, within the rule above
grant all on public.billing_booking_deposits to service_role; -- the server can do everything

-- ===========================================================================
-- 4. An unpaid booking deposit counts like an unpaid session invoice
-- ===========================================================================
-- The deposit holds the student's spot, so an overdue one puts the family on
-- hold in the same way (with the usual 48-hour warning before any session is
-- cancelled). A Student Success Program invoice still never does. Changes
-- only the one line that picks which invoices count, so it is safe to run
-- again.
do $$ -- a one-off block
declare -- working values:
  v_def text; -- the function's current code
  v_old text := 'and i.kind = ''sessions'' -- for sessions (never a program invoice, Carla 22 Nov 2026)'; -- the line to change
  v_new text := 'and (i.kind = ''sessions'' or exists (select 1 from public.billing_booking_deposits bd where bd.invoice_id = i.id)) -- for sessions or a booking deposit (never a Student Success Program invoice, Carla 22 Nov 2026 and 3 Dec 2026)'; -- what it becomes
begin -- start
  select pg_get_functiondef('private.billing_should_pause(uuid, date)'::regprocedure) into v_def; -- reads the current code
  if strpos(v_def, 'billing_booking_deposits') > 0 then return; end if; -- already changed: nothing to do
  if strpos(v_def, v_old) = 0 then -- the line is not there as expected:
    raise exception 'The overdue payment check has changed since this update was written. Ask for an updated file.'; -- stops, so nothing half-changes
  end if; -- end of the check
  execute replace(v_def, v_old, v_new); -- saves the changed function
end; -- finish
$$; -- end of the block

-- ===========================================================================
-- 5. Helpers
-- ===========================================================================

-- One week of a student's booked sessions, in cents, at the family's rates.
-- Adds up every confirmed booking that still has sessions to come.
create or replace function private.booking_deposit_week_cents(p_student uuid, p_today date) -- takes the student and the day
returns integer -- gives back cents
language sql stable security definer -- reads bookings and prices for billing
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
  select coalesce(sum(round(r.hourly_cents * private.billing_minutes(b.minutes) / 60.0)), 0)::int -- each booking's weekly session price, added up
  from public.bookings b -- from the bookings
  join public.students st on st.id = b.student_id -- with their student
  cross join lateral private.billing_rate( -- and the family's hourly rate
    st.family_id, -- for this family
    case when st.year_level in ('University or TAFE', 'Adult learner') then 'tertiary' else 'school' end -- at the student's level (as sessions are priced)
  ) r -- (named "r")
  where b.student_id = p_student -- this student's bookings
    and b.status = 'confirmed' -- that are confirmed
    and b.last_date >= p_today -- and not finished
    and exists ( -- and that still have
      select 1 from public.sessions se -- a session
      where se.booking_id = b.id and se.status = 'scheduled' -- booked
        and (se.starts_at at time zone 'Australia/Adelaide')::date >= p_today -- today or later
    ); -- end of the bookings
$$; -- end of the function
revoke all on function private.booking_deposit_week_cents(uuid, date) from public; -- only database functions use it

-- Tells the person who pays for a family, with an app notice.
create or replace function private.booking_deposit_tell_payer(p_family uuid, p_title text, p_body text) -- takes the family, title and words
returns void -- gives back nothing
language sql security definer -- writes the notice for the database
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
  select private.add_notice(a.bill_payer_id, null, null, 'booking_deposit', p_title, p_body, now()) -- an app notice, now (or after quiet hours)
  from public.billing_accounts a -- from the family's billing account
  where a.family_id = p_family and a.bill_payer_id is not null; -- to the bill payer, if there is one
$$; -- end of the function
revoke all on function private.booking_deposit_tell_payer(uuid, text, text) from public; -- only database functions use it

-- Tells the owner and Finance admins (money matters stay with them).
create or replace function private.booking_deposit_tell_finance(p_title text, p_body text) -- takes the title and words
returns void -- gives back nothing
language sql security definer -- writes the notices for the database
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
  select private.add_notice(x.account_id, null, null, 'staff_alert', p_title, p_body, now()) -- an app notice to each of them
  from ( -- the people to tell:
    select distinct ar.account_id from public.account_roles ar -- admins
    left join public.admin_profiles ap on ap.account_id = ar.account_id -- with their admin level
    where ar.role = 'admin' and coalesce(ap.level::text, 'owner') in ('owner', 'finance') -- the owner and Finance admins
  ) x; -- (named "x")
$$; -- end of the function
revoke all on function private.booking_deposit_tell_finance(text, text) from public; -- only database functions use it

-- Turns a held deposit into credit (used or returned), and tells the payer.
-- If the student has no unbilled sessions left to use it on, the owner and
-- Finance admins are asked to refund it or keep it for the family's next
-- invoice.
create or replace function private.booking_deposit_to_credit(p_deposit uuid, p_status text, p_note text) -- takes the deposit, "used" or "returned", and why
returns void -- gives back nothing
language plpgsql security definer -- writes billing tables for the database
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
declare -- working values:
  v_d public.billing_booking_deposits; -- the deposit
  v_credit uuid; -- the new credit's id
  v_name text; -- the student's first name
begin -- start
  select * into v_d from public.billing_booking_deposits where id = p_deposit for update; -- reads the deposit (and locks it)
  if v_d.status <> 'held' then return; end if; -- only a held deposit can become credit
  select split_part(trim(full_name), ' ', 1) into v_name from public.students where id = v_d.student_id; -- the student's first name
  insert into public.billing_credits (family_id, kind, amount_cents, invoice_id, note) -- adds the credit:
  values (v_d.family_id, 'booking_deposit', v_d.amount_cents, v_d.invoice_id, -- for the family, the full deposit, linked to the deposit invoice,
          left('Booking deposit for ' || coalesce(v_name, 'your child') || ' (' || p_note || ')', 500)) -- with plain words
  returning id into v_credit; -- keeps its id
  update public.billing_booking_deposits -- closes the deposit:
  set status = p_status, closed_at = now(), credit_id = v_credit, note = left(p_note, 500) -- used or returned, now, with the credit and why
  where id = p_deposit; -- (this deposit)
  perform private.booking_deposit_tell_payer(v_d.family_id, 'Your booking deposit is now credit', -- tells the payer:
    'The booking deposit of $' || to_char(v_d.amount_cents / 100.0, 'FM999990.00') || ' for ' || coalesce(v_name, 'your child') -- the amount and who,
      || ' is now credit on your account (' || p_note || '). It comes off your next invoice.'); -- what happened
  if not exists ( -- no sessions left to use it on:
    select 1 from public.sessions se -- a session
    where se.student_id = v_d.student_id and se.status = 'scheduled' -- booked for this student
      and se.starts_at > now() -- still to come
      and not exists (select 1 from public.billing_invoice_lines l where l.session_id = se.id and l.active) -- and not on an invoice yet
  ) then -- (end of the check)
    perform private.booking_deposit_tell_finance('Booking deposit credit to check', -- asks the owner and Finance admins:
      'The booking deposit of $' || to_char(v_d.amount_cents / 100.0, 'FM999990.00') || ' for ' || coalesce(v_name, 'a student') -- the amount and who,
        || ' is now credit, but their remaining sessions are already invoiced. Please refund it, or keep it for the family''s next invoice if they are staying with CLG for another service.'); -- what to do
  end if; -- end of the check
end; -- finish
$$; -- end of the function
revoke all on function private.booking_deposit_to_credit(uuid, text, text) from public; -- only database functions use it

-- ===========================================================================
-- 6. The daily run
-- ===========================================================================
-- Called by the daily billing run (before invoices are built, so a deposit
-- that becomes credit comes off the invoice for the last sessions). An owner
-- or Finance admin can also run it. Gives back how many deposits changed.
create or replace function public.billing_run_booking_deposits(p_today date default null) -- takes the day (today in Adelaide if left out)
returns integer -- how many deposits were made or changed
language plpgsql security definer -- reads bookings and writes billing tables for the database
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
declare -- working values:
  v_today date := coalesce(p_today, private.billing_today()); -- the day to work for
  v_from date; -- the start date setting (empty = switched off)
  v_weeks int; -- weeks of sessions the deposit equals
  v_count int := 0; -- how many deposits changed
  v_rows int; -- rows changed by one step
  r record; -- one student or deposit at a time
  v_amount int; -- a new deposit's amount
  v_first date; -- the student's next session day
  v_due date; -- a new deposit's due day
  v_invoice uuid; -- a new deposit's invoice
  v_name text; -- the student's first name
  v_last date; -- the student's last booked session day
  v_stop_id uuid; -- a booking stopped before its booked end (if any)
  v_stop_at timestamptz; -- when it was stopped
  v_stop_role text; -- who stopped it ('family', 'tutor' or 'admin')
  v_stop_first date; -- the first session it took away
begin -- start
  if not (private.is_backend() or private.is_pay_admin()) then -- only the server, the owner or a Finance admin:
    raise exception 'Only the owner or a Finance admin can run booking deposits' using errcode = '42501'; -- anyone else is refused
  end if; -- end of the check
  select booking_deposit_from, booking_deposit_weeks into v_from, v_weeks from public.billing_settings; -- reads the settings

  -- Step 1: paid deposits are now held; cancelled invoices cancel the deposit.
  update public.billing_booking_deposits d set status = 'held', held_at = now() -- marks it held, now
  from public.billing_invoices i -- using the invoice
  where i.id = d.invoice_id and d.status = 'invoiced' and i.status = 'paid'; -- for waiting deposits whose invoice is paid
  get diagnostics v_rows = row_count; v_count := v_count + v_rows; -- counts them
  update public.billing_booking_deposits d set status = 'void', closed_at = now(), note = 'The deposit invoice was cancelled' -- cancels the deposit
  from public.billing_invoices i -- using the invoice
  where i.id = d.invoice_id and d.status = 'invoiced' and i.status = 'void'; -- for waiting deposits whose invoice was cancelled
  get diagnostics v_rows = row_count; v_count := v_count + v_rows; -- counts them

  -- Step 2: an unpaid deposit for a student whose sessions have all stopped
  -- is cancelled, so the family is never charged for a spot they gave up.
  for r in -- each such deposit:
    select d.id, d.invoice_id from public.billing_booking_deposits d -- deposits
    where d.status = 'invoiced' -- still waiting to be paid
      and not exists (select 1 from public.sessions se where se.student_id = d.student_id and se.status = 'scheduled' and se.starts_at > now()) -- with no sessions to come
      and not exists (select 1 from public.bookings b where b.student_id = d.student_id and b.status = 'requested') -- and no booking waiting for an answer
  loop -- for each one:
    if exists (select 1 from public.billing_invoices i where i.id = r.invoice_id and i.status = 'open') -- the invoice is still unpaid
       and not exists (select 1 from public.billing_payments p where p.invoice_id = r.invoice_id and p.status in ('processing', 'succeeded')) then -- with no payment on its way:
      perform public.billing_void_invoice(r.invoice_id, 'Booking deposit no longer needed: the sessions stopped before it was paid'); -- cancels the invoice
    end if; -- end of the check
    update public.billing_booking_deposits set status = 'void', closed_at = now(), note = 'The sessions stopped before the deposit was paid' -- cancels the deposit
    where id = r.id and status = 'invoiced'; -- (still waiting)
    v_count := v_count + 1; -- counts it
  end loop; -- next one

  -- Step 3: new deposits (only when switched on, from the start date).
  if v_from is not null and v_today >= v_from then -- switched on:
    for r in -- each student who needs one:
      select st.id as student_id, st.family_id, split_part(trim(st.full_name), ' ', 1) as first_name, -- the student, family and first name,
        (select b.id from public.bookings b where b.student_id = st.id and b.status = 'confirmed' -- and the newest confirmed booking
           and b.confirmed_at >= (v_from::timestamp at time zone 'Australia/Adelaide') -- confirmed on or after the start date
         order by b.confirmed_at desc limit 1) as booking_id -- (the one that started it)
      from public.students st -- from the students
      join public.billing_accounts a on a.family_id = st.family_id -- with their family's billing account
      where a.plan in ('weekly', 'monthly', 'term') -- on a weekly, monthly or per term plan (all upfront pays everything first)
        and a.bill_payer_id is not null -- with someone named to pay
        and not exists (select 1 from public.billing_booking_deposits d where d.student_id = st.id and d.status in ('invoiced', 'held')) -- no deposit waiting or held already
        and not exists (select 1 from public.ssp_enrolments e where e.student_id = st.id and e.status in ('approved', 'secured', 'enrolled')) -- not in the Student Success Program (it has its own deposit)
        and exists ( -- a confirmed booking that started it:
          select 1 from public.bookings b -- a booking
          where b.student_id = st.id and b.status = 'confirmed' -- for this student, confirmed
            and b.confirmed_at >= (v_from::timestamp at time zone 'Australia/Adelaide') -- on or after the start date
            and b.confirmed_at > coalesce((select max(d.closed_at) from public.billing_booking_deposits d where d.student_id = st.id), '-infinity'::timestamptz) -- and after any earlier deposit ended
            and exists (select 1 from public.sessions se where se.booking_id = b.id and se.status = 'scheduled' and se.starts_at > now()) -- with sessions to come
        ) -- end of the booking check
        and ( -- and either
          exists (select 1 from public.billing_booking_deposits d where d.student_id = st.id) -- they paid a deposit before (and have now booked again)
          or not exists ( -- or they were not already with CLG before the start date:
            select 1 from public.bookings o -- an earlier booking
            where o.student_id = st.id and o.status in ('confirmed', 'ended') -- that went ahead
              and o.confirmed_at < (v_from::timestamp at time zone 'Australia/Adelaide') -- confirmed before the start date
              and o.last_date >= v_from - 28 -- and running within 4 weeks of it
          ) -- end of the earlier booking check
        ) -- end of "either"
    loop -- for each student:
      v_amount := private.booking_deposit_week_cents(r.student_id, v_today) * v_weeks; -- the deposit: weeks of their sessions
      if v_amount <= 0 then continue; end if; -- nothing to charge: skips
      select min((se.starts_at at time zone 'Australia/Adelaide')::date) into v_first -- their next session day
      from public.sessions se where se.student_id = r.student_id and se.status = 'scheduled' and se.starts_at > now(); -- (booked, still to come)
      v_due := greatest(v_today, least(v_today + 3, v_first - 1)); -- due within 3 days, or the day before their first session if sooner (never in the past)
      v_invoice := private.billing_program_invoice( -- asks billing for the invoice:
        r.family_id, r.student_id, 'deposit', 'booking_deposit', -- for the family and student, as a deposit,
        left('Booking deposit for ' || coalesce(r.first_name, 'your child') || ': ' || v_weeks || ' weeks of sessions, used for the last ' || v_weeks || ' weeks', 300), -- with plain words,
        v_amount, null, v_due, v_due); -- for the amount, no plan fee, due and charged on the due day
      insert into public.billing_booking_deposits (family_id, student_id, booking_id, weeks, amount_cents, invoice_id) -- records the deposit:
      values (r.family_id, r.student_id, r.booking_id, v_weeks, v_amount, v_invoice); -- with its family, student, booking, weeks, amount and invoice
      perform private.booking_deposit_tell_payer(r.family_id, 'Booking deposit', -- tells the payer:
        'Thank you for booking with CLG. A booking deposit of $' || to_char(v_amount / 100.0, 'FM999990.00') || ' for ' || coalesce(r.first_name, 'your child') -- the amount and who,
          || ' (' || v_weeks || ' weeks of sessions) is due on ' || to_char(v_due, 'FMDD Month YYYY') -- when it is due,
          || '. CLG holds it and uses it to pay for the last ' || v_weeks || ' weeks of sessions, so it is not an extra cost if you stay. If you stop with less than ' || v_weeks || ' weeks'' notice, CLG keeps it, as set out in the family terms.'); -- how it works
      v_count := v_count + 1; -- counts it
    end loop; -- next student
  end if; -- end of new deposits

  -- Step 4: held deposits whose sessions are ending.
  for r in -- each held deposit:
    select d.id, d.held_at, d.created_at, d.student_id, d.family_id from public.billing_booking_deposits d where d.status = 'held' -- (paid and held)
  loop -- for each one:
    if exists (select 1 from public.bookings b where b.student_id = r.student_id and b.status = 'requested') then continue; end if; -- a booking is waiting for an answer: still going
    select max((se.starts_at at time zone 'Australia/Adelaide')::date) into v_last -- their last booked session day
    from public.sessions se where se.student_id = r.student_id and se.status = 'scheduled' and se.starts_at > now(); -- (booked, still to come)
    if v_last is not null and v_last > v_today + 7 * v_weeks then continue; end if; -- more than 2 weeks of sessions left: still going

    v_stop_id := null; v_stop_at := null; v_stop_role := null; v_stop_first := null; -- starts with nothing stopped
    if v_last is null then -- nothing left: did the sessions stop early?
      select b.id, b.ended_at into v_stop_id, v_stop_at -- the booking that stopped, and when
      from public.bookings b -- from the bookings
      where b.student_id = r.student_id and b.status = 'ended' -- this student's stopped bookings
        and b.ended_at >= coalesce(r.held_at, r.created_at) -- stopped after the deposit was paid
        and (b.ended_at at time zone 'Australia/Adelaide')::date < b.last_date -- before their booked end
      order by b.ended_at desc limit 1; -- the latest one
      if v_stop_id is not null then -- one was stopped early:
        select se.cancelled_by_role into v_stop_role from public.sessions se -- who stopped it,
        where se.booking_id = v_stop_id and se.status = 'cancelled' and se.cancelled_at = v_stop_at -- from the sessions cancelled when it stopped (stopping a booking stamps both with the same time)
        order by se.cancelled_at limit 1; -- (the first of them)
        select min((se.starts_at at time zone 'Australia/Adelaide')::date) into v_stop_first from public.sessions se -- and the first session it took away
        where se.booking_id = v_stop_id and se.status = 'cancelled' and se.cancelled_at = v_stop_at; -- (cancelled when it stopped)
      end if; -- end of the details
    end if; -- end of the check

    if v_stop_id is not null and v_stop_role in ('admin', 'tutor') then -- CLG or the tutor stopped the sessions:
      perform private.booking_deposit_to_credit(r.id, 'returned', 'returned in full because CLG ended the sessions'); -- all of it back as credit
    elsif v_stop_id is not null and v_stop_first is not null -- the family stopped the sessions
          and v_stop_first - (v_stop_at at time zone 'Australia/Adelaide')::date < 7 * v_weeks then -- with less than 2 weeks' notice:
      update public.billing_booking_deposits -- CLG keeps the deposit:
      set status = 'kept', closed_at = now(), note = 'Kept because the sessions stopped with less than ' || v_weeks || ' weeks'' notice' -- with the reason
      where id = r.id; -- (this deposit)
      select split_part(trim(full_name), ' ', 1) into v_name from public.students where id = r.student_id; -- the student's first name
      perform private.booking_deposit_tell_payer(r.family_id, 'Booking deposit kept', -- tells the payer:
        'The sessions for ' || coalesce(v_name, 'your child') || ' stopped with less than ' || v_weeks || ' weeks'' notice, so CLG has kept the booking deposit, as set out in the family terms. If you think this is wrong, please contact CLG.'); -- what happened and what to do
      perform private.booking_deposit_tell_finance('Booking deposit kept', -- tells the owner and Finance admins:
        'The booking deposit for ' || coalesce(v_name, 'a student') || ' was kept because the family stopped with less than ' || v_weeks || ' weeks'' notice. Check it if the family asks.'); -- what happened
    else -- the sessions are ending as booked (or stopped with enough notice):
      perform private.booking_deposit_to_credit(r.id, 'used', 'used for the last ' || v_weeks || ' weeks of sessions'); -- it pays for the last sessions
    end if; -- end of the choice
    v_count := v_count + 1; -- counts it
  end loop; -- next deposit

  return v_count; -- gives back how many changed
end; -- finish
$$; -- end of the function
revoke all on function public.billing_run_booking_deposits(date) from public, anon; -- nobody by default, and never someone signed out
grant execute on function public.billing_run_booking_deposits(date) to authenticated, service_role; -- signed-in admins (checked inside) and the daily run
