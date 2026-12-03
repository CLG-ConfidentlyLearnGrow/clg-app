-- Summary: the add-ons shop (billing module), from Carla's notes of 3 Dec
-- 2026 ("Add-ons bought in the app ... Paid add-ons added to the client
-- profile automatically; removed if payment stops"). Plan approved by Carla
-- on 4 Dec 2026, with her change: ongoing add-ons are paid on their own
-- (weekly, per term or yearly), separately from tutoring, and a family with
-- no tutoring can buy them too. Prices are the ones in section 11 of Carla's
-- pricing document; the owner can change each one in Billing, Prices.
--
-- Two kinds of add-on:
--   * One-off (drafting feedback per hour or a 5-hour block, termly review,
--     yearly review, subject selection support, holiday pack (one or all
--     four), practice exam (one or three)): one invoice straight away,
--     charged from the saved card or bank account. Once paid, CLG's admins
--     are told so they can deliver it, and they mark it delivered.
--   * Ongoing (study plan, materials access per subject, weekly question
--     sheets, things to do at home): the person who pays picks weekly, per
--     term or yearly. Each period has its own invoice. Access is added to the
--     student's profile (the shared add-ons list) once paid, runs until the
--     end of the paid period, and is renewed with a new invoice before then.
--     If a payment is not made, access stops at the end of the paid period,
--     and after 14 days unpaid the add-on ends. Families can cancel at any
--     time: it stops at the end of the period already paid for.
--
-- SWITCHED OFF until Carla sets "Add-ons shop from" in Billing, Prices and
-- settings, once the family terms include add-ons.
--
-- Billing writes its own tables (shop items, orders, order invoices,
-- invoices and notices) and the shared add-ons list (add_ons and
-- add_on_members are shared core, like the Student Success Program uses).

-- ===========================================================================
-- 1. Settings, invoice kind and prices
-- ===========================================================================
-- Adds "add_on" to the list of notice kinds, keeping every kind already
-- allowed (for the renewal and ended notices to the person who pays).
do $$ -- a one-off block
declare -- working values:
  v_def text; -- the current list of kinds, as the database writes it
begin -- start
  select pg_get_constraintdef(oid) into v_def from pg_constraint where conname = 'session_notices_kind_check'; -- reads the current list
  if v_def is null or strpos(v_def, '''add_on''') > 0 then return; end if; -- no list, or already added: nothing to do
  if strpos(v_def, 'ARRAY[') = 0 then -- the list is written in an unexpected way:
    raise exception 'The notice kinds list has changed since this update was written. Ask for an updated file.'; -- stops, so nothing half-changes
  end if; -- end of the check
  alter table public.session_notices drop constraint session_notices_kind_check; -- removes the old list
  execute 'alter table public.session_notices add constraint session_notices_kind_check ' -- adds the list back,
    || replace(v_def, 'ARRAY[', 'ARRAY[''add_on''::text, '); -- with the new kind at the front
end; -- finish
$$; -- end of the block

alter table public.billing_settings add column if not exists add_ons_shop_from date; -- the shop opens on this day (empty = switched off)

-- Allows the new invoice kind "add_on", keeping the others.
alter table public.billing_invoices drop constraint if exists billing_invoices_kind_check; -- replaces the list of kinds
alter table public.billing_invoices add constraint billing_invoices_kind_check -- the allowed kinds:
  check (kind in ('sessions', 'deposit', 'program', 'add_on')); -- sessions, a deposit, a program payment, or an add-on

-- The prices (Carla's pricing document, section 11). Each can be changed in
-- Billing, Prices. GST is off to start; each has its own GST setting.
insert into public.billing_price_items (code, name, unit, amount_cents, gst_applies, active, description) values -- the price list:
  ('addon_drafting_hour', 'Drafting feedback, 1 hour', 'once', 9500, false, true, 'Add-on: one hour of drafting feedback from the tutor.'), -- $95
  ('addon_drafting_block', 'Drafting feedback, 5-hour block', 'once', 40000, false, true, 'Add-on: five hours of drafting feedback ($80 an hour).'), -- $400
  ('addon_term_review', 'Termly review', 'once', 12000, false, true, 'Add-on: a written review of the term, checked by CLG.'), -- $120
  ('addon_year_review', 'Yearly review', 'once', 22000, false, true, 'Add-on: a written review of the year, checked by CLG.'), -- $220
  ('addon_subject_selection', 'Subject selection support', 'once', 17500, false, true, 'Add-on: help choosing subjects for next year.'), -- $175
  ('addon_holiday_pack', 'Holiday pack', 'once', 3500, false, true, 'Add-on: one holiday pack.'), -- $35
  ('addon_holiday_pack_all', 'Holiday packs, all four', 'once', 12000, false, true, 'Add-on: all four holiday packs for the year.'), -- $120
  ('addon_practice_exam', 'Practice exam with tutor comments', 'once', 12000, false, true, 'Add-on: one practice exam marked with tutor comments.'), -- $120
  ('addon_practice_exam_3', 'Practice exams with tutor comments, 3', 'once', 33000, false, true, 'Add-on: three practice exams marked with tutor comments.'), -- $330
  ('addon_study_plan_week', 'Study plan, weekly', 'week', 2500, false, true, 'Add-on: yearly and weekly study plan, paid each week.'), -- $25 a week
  ('addon_study_plan_term', 'Study plan, per term', 'term', 23000, false, true, 'Add-on: yearly and weekly study plan, paid each term.'), -- $230 a term
  ('addon_study_plan_year', 'Study plan, yearly', 'once', 85000, false, true, 'Add-on: yearly and weekly study plan, paid for a year.'), -- $850 a year
  ('addon_materials_week', 'Materials access, weekly (per subject)', 'week', 2000, false, true, 'Add-on: materials for one subject, paid each week.'), -- $20 a week
  ('addon_materials_term', 'Materials access, per term (per subject)', 'term', 18000, false, true, 'Add-on: materials for one subject, paid each term.'), -- $180 a term
  ('addon_materials_year', 'Materials access, yearly (per subject)', 'once', 64000, false, true, 'Add-on: materials for one subject, paid for a year.'), -- $640 a year
  ('addon_sheets_week', 'Weekly question sheets, weekly', 'week', 1000, false, true, 'Add-on: weekly question sheets, paid each week.'), -- $10 a week
  ('addon_sheets_term', 'Weekly question sheets, per term', 'term', 9000, false, true, 'Add-on: weekly question sheets, paid each term.'), -- $90 a term
  ('addon_sheets_year', 'Weekly question sheets, yearly', 'once', 32000, false, true, 'Add-on: weekly question sheets, paid for a year.'), -- $320 a year
  ('addon_home_week', 'Things to do at home, weekly', 'week', 1000, false, true, 'Add-on: things to do at home, paid each week.'), -- $10 a week
  ('addon_home_term', 'Things to do at home, per term', 'term', 9000, false, true, 'Add-on: things to do at home, paid each term.'), -- $90 a term
  ('addon_home_year', 'Things to do at home, yearly', 'once', 32000, false, true, 'Add-on: things to do at home, paid for a year.') -- $320 a year
on conflict (code) do nothing; -- leaves any already there alone (so a price already changed stays)

-- The new ongoing add-ons in the shared add-ons list. They are "paid", so
-- only students who bought them (or were given them) have them. The price
-- here is the weekly price, for the add-ons settings page.
insert into public.add_ons (code, name, description, mode, price_cents, price_period, gst_applies) values -- the add-ons:
  ('materials_access', 'Materials access', 'View and print CLG materials for the subjects bought.', 'paid', 2000, 'week', false), -- materials
  ('question_sheets', 'Weekly question sheets', 'A new set of practice questions each week.', 'paid', 1000, 'week', false), -- question sheets
  ('home_activities', 'Things to do at home', 'Activities to do at home each week.', 'paid', 1000, 'week', false) -- things to do at home
on conflict (code) do nothing; -- leaves any already there alone

-- ===========================================================================
-- 2. The shop list
-- ===========================================================================
create table if not exists public.billing_shop_items ( -- one row per thing a family can buy
  code text primary key check (code ~ '^[a-z0-9_]{2,40}$'), -- its short name
  name text not null check (char_length(name) between 1 and 100), -- its name, as families see it
  description text check (char_length(description) <= 500), -- what it is, in a sentence
  kind text not null check (kind in ('once', 'ongoing')), -- one-off or ongoing
  add_on text references public.add_ons (code) on delete set null, -- the access it gives (ongoing only)
  drafting_minutes integer check (drafting_minutes between 1 and 6000), -- drafting feedback time it gives (drafting only)
  per_subject boolean not null default false, -- whether a subject must be named (materials)
  once_price text references public.billing_price_items (code) on delete restrict, -- the price for a one-off
  week_price text references public.billing_price_items (code) on delete restrict, -- the weekly price (ongoing)
  term_price text references public.billing_price_items (code) on delete restrict, -- the per term price (ongoing)
  year_price text references public.billing_price_items (code) on delete restrict, -- the yearly price (ongoing)
  sort integer not null default 100, -- order on the page
  active boolean not null default true, -- whether it is offered
  check ((kind = 'once') = (once_price is not null)), -- a one-off has one price
  check (kind = 'once' or (week_price is not null and term_price is not null and year_price is not null)) -- an ongoing add-on has all three
); -- end of the table
insert into public.billing_shop_items (code, name, description, kind, add_on, drafting_minutes, per_subject, once_price, week_price, term_price, year_price, sort) values -- the shop list:
  ('drafting_hour', 'Drafting feedback, 1 hour', 'Your tutor gives written feedback on a draft (an essay or assignment).', 'once', null, 60, false, 'addon_drafting_hour', null, null, null, 10), -- 1 hour of drafting
  ('drafting_block', 'Drafting feedback, 5-hour block', 'Five hours of drafting feedback to use across the year.', 'once', null, 300, false, 'addon_drafting_block', null, null, null, 11), -- 5 hours of drafting
  ('term_review', 'Termly review', 'A written review of the term from the tutor, checked by CLG.', 'once', null, null, false, 'addon_term_review', null, null, null, 20), -- a termly review
  ('year_review', 'Yearly review', 'A written review of the year from the tutor, checked by CLG.', 'once', null, null, false, 'addon_year_review', null, null, null, 21), -- a yearly review
  ('subject_selection', 'Subject selection support', 'Help choosing subjects for next year.', 'once', null, null, false, 'addon_subject_selection', null, null, null, 30), -- subject selection
  ('holiday_pack', 'Holiday pack', 'Activities and practice for one school holiday.', 'once', null, null, false, 'addon_holiday_pack', null, null, null, 40), -- one holiday pack
  ('holiday_pack_all', 'Holiday packs, all four', 'A pack for each of the four school holidays.', 'once', null, null, false, 'addon_holiday_pack_all', null, null, null, 41), -- four holiday packs
  ('practice_exam', 'Practice exam with tutor comments', 'A practice exam, marked with comments from the tutor.', 'once', null, null, false, 'addon_practice_exam', null, null, null, 50), -- one practice exam
  ('practice_exam_3', 'Practice exams with tutor comments, 3', 'Three practice exams, marked with comments from the tutor.', 'once', null, null, false, 'addon_practice_exam_3', null, null, null, 51), -- three practice exams
  ('study_plan', 'Study plan', 'A yearly study plan and a weekly plan, kept up to date.', 'ongoing', 'study_plans', null, false, null, 'addon_study_plan_week', 'addon_study_plan_term', 'addon_study_plan_year', 60), -- study plan
  ('materials', 'Materials access (per subject)', 'View and print CLG materials for one subject.', 'ongoing', 'materials_access', null, true, null, 'addon_materials_week', 'addon_materials_term', 'addon_materials_year', 70), -- materials
  ('question_sheets', 'Weekly question sheets', 'A new set of practice questions each week.', 'ongoing', 'question_sheets', null, false, null, 'addon_sheets_week', 'addon_sheets_term', 'addon_sheets_year', 80), -- question sheets
  ('home_activities', 'Things to do at home', 'Activities to do at home each week.', 'ongoing', 'home_activities', null, false, null, 'addon_home_week', 'addon_home_term', 'addon_home_year', 90) -- things to do at home
on conflict (code) do nothing; -- leaves any already there alone
alter table public.billing_shop_items enable row level security; -- reads go through the rule below
revoke all on public.billing_shop_items from anon; -- signed-out visitors see nothing
revoke insert, update, delete, truncate on public.billing_shop_items from authenticated; -- nobody changes the list from the app
drop policy if exists "signed in people read the shop list" on public.billing_shop_items; -- replaces the rule if run again
create policy "signed in people read the shop list" on public.billing_shop_items for select to authenticated using (true); -- anyone signed in can see what is offered
grant select on public.billing_shop_items to authenticated; -- reading is allowed
grant all on public.billing_shop_items to service_role; -- the server can do everything

-- ===========================================================================
-- 3. Orders and the invoices for each period
-- ===========================================================================
create table if not exists public.billing_shop_orders ( -- one row per add-on bought
  id uuid primary key default gen_random_uuid(), -- the order's id
  family_id uuid not null references public.families (id) on delete cascade, -- the family that pays
  student_id uuid not null references public.students (id) on delete cascade, -- the student it is for
  item text not null references public.billing_shop_items (code) on delete restrict, -- what was bought
  pay_every text not null check (pay_every in ('once', 'week', 'term', 'year')), -- one-off, or how often an ongoing add-on is paid
  subject text check (char_length(subject) between 1 and 100), -- the subject (materials only)
  status text not null default 'waiting' check (status in ( -- where it is up to:
    'waiting', -- the first invoice is waiting to be paid
    'to_deliver', -- a one-off is paid and CLG needs to deliver it
    'delivered', -- a one-off was delivered
    'active', -- an ongoing add-on is running
    'cancelling', -- an ongoing add-on was cancelled and stops at the end of the paid period
    'ended')), -- it has finished (cancelled, unpaid or ended by CLG)
  paid_until date, -- the last day paid for (ongoing)
  end_note text check (char_length(end_note) <= 300), -- why it ended, in plain words
  delivered_at timestamptz, -- when a one-off was delivered
  delivered_by uuid references public.accounts (id) on delete set null, -- who marked it delivered
  delivery_note text check (char_length(delivery_note) <= 500), -- a note about the delivery
  created_by uuid references public.accounts (id) on delete set null, -- who bought it
  created_at timestamptz not null default now() -- when it was bought
); -- end of the table
create index if not exists billing_shop_orders_family on public.billing_shop_orders (family_id, created_at desc); -- a family's orders, newest first
create index if not exists billing_shop_orders_student on public.billing_shop_orders (student_id, item); -- a student's orders
create index if not exists billing_shop_orders_open on public.billing_shop_orders (status) where status in ('waiting', 'to_deliver', 'active', 'cancelling'); -- the daily run's list
create index if not exists billing_shop_orders_delivered_by on public.billing_shop_orders (delivered_by) where delivered_by is not null; -- keeps the link fast
create index if not exists billing_shop_orders_created_by on public.billing_shop_orders (created_by) where created_by is not null; -- keeps the link fast
create unique index if not exists billing_shop_orders_one_running on public.billing_shop_orders (student_id, item, coalesce(lower(subject), '')) -- one running ongoing add-on per student (and subject):
  where pay_every <> 'once' and status in ('waiting', 'active', 'cancelling'); -- (one-offs can be bought again)

create table if not exists public.billing_shop_order_invoices ( -- one row per invoice of an order (one per period)
  order_id uuid not null references public.billing_shop_orders (id) on delete cascade, -- the order
  invoice_id uuid not null references public.billing_invoices (id) on delete cascade, -- the invoice
  period_start date not null, -- the first day it pays for
  period_end date not null check (period_end >= period_start), -- the last day it pays for
  primary key (order_id, invoice_id) -- each invoice once per order
); -- end of the table
create index if not exists billing_shop_order_invoices_invoice on public.billing_shop_order_invoices (invoice_id); -- finds the order for an invoice quickly

alter table public.billing_shop_orders enable row level security; -- reads go through the rule below
alter table public.billing_shop_order_invoices enable row level security; -- reads go through the rule below
revoke all on public.billing_shop_orders, public.billing_shop_order_invoices from anon; -- signed-out visitors see nothing
revoke insert, update, delete, truncate on public.billing_shop_orders, public.billing_shop_order_invoices from authenticated; -- only the functions below change them
drop policy if exists "see own add-on orders" on public.billing_shop_orders; -- replaces the rule if run again
create policy "see own add-on orders" on public.billing_shop_orders for select to authenticated -- who can read orders:
  using ( -- (the rule)
    (select private.is_finance_admin()) -- the owner, operations and Finance admins,
    or (select private.is_front_desk()) -- the admins who deliver them,
    or (select private.is_family_payer(family_id)) -- and the person (or people) who pay for the family
  ); -- end of the rule
drop policy if exists "see own add-on order invoices" on public.billing_shop_order_invoices; -- replaces the rule if run again
create policy "see own add-on order invoices" on public.billing_shop_order_invoices for select to authenticated -- who can read them:
  using (exists (select 1 from public.billing_shop_orders o where o.id = order_id)); -- whoever can read the order (its rule above applies)
grant select on public.billing_shop_orders, public.billing_shop_order_invoices to authenticated; -- reading is allowed, within the rules
grant all on public.billing_shop_orders, public.billing_shop_order_invoices to service_role; -- the server can do everything

-- ===========================================================================
-- 4. Helpers
-- ===========================================================================

-- Makes an add-on invoice: one line, already approved, due and charged on
-- the day given. Gives back the new invoice's id.
create or replace function private.shop_invoice(p_family uuid, p_student uuid, p_price text, p_description text, p_amount int, p_due date) -- the family, student, price item, words, amount and due day
returns uuid -- the new invoice's id
language plpgsql security definer -- writes billing tables for the database
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
declare -- working values:
  v_account public.billing_accounts; -- the family's billing set-up
  v_price public.billing_price_items; -- the price item
  v_today date := private.billing_today(); -- today in Adelaide
  v_gst int; -- the GST in the amount
  v_invoice uuid; -- the new invoice
begin -- start
  select * into v_account from public.billing_accounts where family_id = p_family; -- reads the family's billing set-up
  if not found or v_account.bill_payer_id is null then -- not set up:
    raise exception 'Please set up billing first: open Billing, choose how often you pay and accept the family terms.' using errcode = '22023'; -- plain message
  end if; -- end of the check
  select * into v_price from public.billing_price_items where code = p_price; -- reads the price item
  v_gst := case when v_price.gst_applies then round(p_amount / 11.0)::int else 0 end; -- one eleventh of a GST-inclusive price, if GST applies
  insert into public.billing_invoices ( -- makes the invoice:
    family_id, family_name, plan, method, kind, period_start, period_end, first_session_on, send_on, due_on, charge_on, -- who, what and when,
    status, subtotal_cents, gst_cents, discount_cents, credit_applied_cents, total_cents, approved_at, approved_by, created_by -- ready to pay, and the money
  ) values ( -- with:
    p_family, coalesce((select name from public.families where id = p_family), 'Family'), v_account.plan, v_account.method, 'add_on', -- the family, its plan and method, as an add-on,
    v_today, greatest(p_due, v_today), greatest(p_due, v_today), v_today, greatest(p_due, v_today), greatest(p_due, v_today), -- made today, due and charged on the day given (never in the past),
    'open', p_amount, v_gst, 0, 0, p_amount, now(), auth.uid(), auth.uid() -- open, the amount, no discount or credit, approved now
  ) returning id into v_invoice; -- keeps its id
  insert into public.billing_invoice_lines (invoice_id, student_id, price_item_id, line_date, description, minutes, billed_minutes, hourly_cents, amount_cents, gst_cents) -- adds the line:
  values (v_invoice, p_student, v_price.id, v_today, left(p_description, 300), 60, 60, p_amount, p_amount, v_gst); -- one unit at the amount (Xero shows quantity 1)
  return v_invoice; -- gives back its id
end; -- finish
$$; -- end of the function
revoke all on function private.shop_invoice(uuid, uuid, text, text, int, date) from public; -- only database functions use it

-- Cancels an unpaid add-on invoice (the same steps as cancelling any
-- invoice, but allowed for the person who pays, since it is their own
-- add-on). Skips an invoice that is paid, cancelled or has a payment on its
-- way. Gives back whether it was cancelled.
create or replace function private.shop_void(p_invoice uuid, p_reason text) -- the invoice and why
returns boolean -- true when it was cancelled
language plpgsql security definer -- writes billing tables for the database
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
declare -- working values:
  v public.billing_invoices; -- the invoice
begin -- start
  select * into v from public.billing_invoices where id = p_invoice and kind = 'add_on' for update; -- reads it (add-on invoices only) and locks it
  if not found or v.status in ('paid', 'void') then return false; end if; -- not there, paid or already cancelled: nothing to do
  if exists (select 1 from public.billing_payments where invoice_id = p_invoice and status in ('processing', 'succeeded')) then return false; end if; -- a payment is on its way: left alone
  update public.billing_invoices set status = 'void', voided_at = now(), void_reason = left(p_reason, 500) where id = p_invoice; -- cancels it
  update public.billing_invoice_lines set active = false where invoice_id = p_invoice; -- and its line
  if v.credit_applied_cents > 0 then -- credit was used on it:
    insert into public.billing_credits (family_id, kind, amount_cents, invoice_id, note, created_by) -- gives the credit back
    values (v.family_id, 'returned', v.credit_applied_cents, p_invoice, 'Invoice cancelled', auth.uid()); -- (as with any cancelled invoice)
  end if; -- end of the credit
  return true; -- cancelled
end; -- finish
$$; -- end of the function
revoke all on function private.shop_void(uuid, text) from public; -- only database functions use it

-- The next period for an ongoing add-on, starting on a given day: its last
-- day, its price item and its amount. A per term period runs to the day
-- before the next term starts (so it covers the holidays after it); when
-- bought part way through a term, it costs the weekly price for the weeks
-- left, but never more than the term price.
create or replace function private.shop_period(p_item text, p_pay_every text, p_student uuid, p_start date, p_first boolean) -- the item, how often, the student, the first day and whether it is the first period
returns table (last_day date, price_item text, amount int) -- the last day, price item and amount
language plpgsql stable security definer -- reads prices and term dates for the database
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
declare -- working values:
  v_item public.billing_shop_items; -- the shop item
  v_state text; -- the student's state
  v_term_start date; -- the start of the term the period is in
  v_term_end date; -- the end of that term
  v_next_start date; -- the start of the term after it
  v_week int; -- the weekly price
  v_term int; -- the per term price
begin -- start
  select * into v_item from public.billing_shop_items where code = p_item; -- reads the item
  select coalesce(state::text, 'SA') into v_state from public.students where id = p_student; -- the student's state (term dates follow it)
  if p_pay_every = 'week' then -- weekly:
    return query select p_start + 6, v_item.week_price, (select amount_cents from public.billing_price_items where code = v_item.week_price); -- seven days at the weekly price
  elsif p_pay_every = 'year' then -- yearly:
    return query select (p_start + interval '1 year' - interval '1 day')::date, v_item.year_price, (select amount_cents from public.billing_price_items where code = v_item.year_price); -- a year at the yearly price
  else -- per term:
    select starts_on, ends_on into v_term_start, v_term_end from public.billing_school_periods -- the term the start day is in,
    where state::text = v_state and kind = 'term' and ends_on >= p_start -- (this one, or the next one if it is the holidays)
    order by starts_on limit 1; -- (the earliest that has not finished)
    if v_term_end is null then -- no term dates entered:
      raise exception 'CLG has not entered the school term dates yet, so per term payment is not available. Please choose weekly or yearly, or ask CLG.' using errcode = '22023'; -- plain message
    end if; -- end of the check
    select min(starts_on) into v_next_start from public.billing_school_periods -- the next term's first day
    where state::text = v_state and kind = 'term' and starts_on > v_term_end; -- (after this term)
    select amount_cents into v_week from public.billing_price_items where code = v_item.week_price; -- the weekly price
    select amount_cents into v_term from public.billing_price_items where code = v_item.term_price; -- the per term price
    return query select coalesce(v_next_start - 1, v_term_end), v_item.term_price, -- to the day before next term (or the term's end if not known), at the per term price:
      case when p_first and p_start > v_term_start -- bought part way through a term:
        then least(v_term, v_week * ceil((v_term_end - p_start + 1) / 7.0)::int) -- the weeks left at the weekly price, never more than the term price
        else v_term end; -- otherwise the full term price
  end if; -- end of the choice
end; -- finish
$$; -- end of the function
revoke all on function private.shop_period(text, text, uuid, date, boolean) from public; -- only database functions use it

-- Makes the invoice for an order's next period, starting on a given day.
create or replace function private.shop_bill_period(p_order uuid, p_start date) -- the order and the period's first day
returns uuid -- the new invoice's id
language plpgsql security definer -- writes billing tables for the database
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
declare -- working values:
  v_o public.billing_shop_orders; -- the order
  v_item public.billing_shop_items; -- what was bought
  v_p record; -- the period's last day, price and amount
  v_first boolean; -- whether this is the order's first period
  v_name text; -- the student's first name
  v_invoice uuid; -- the new invoice
begin -- start
  select * into v_o from public.billing_shop_orders where id = p_order; -- reads the order
  select * into v_item from public.billing_shop_items where code = v_o.item; -- reads the item
  v_first := not exists (select 1 from public.billing_shop_order_invoices where order_id = p_order); -- first period if no invoice yet
  select * into v_p from private.shop_period(v_o.item, v_o.pay_every, v_o.student_id, p_start, v_first); -- works out the period
  select split_part(trim(full_name), ' ', 1) into v_name from public.students where id = v_o.student_id; -- the student's first name
  v_invoice := private.shop_invoice(v_o.family_id, v_o.student_id, v_p.price_item, -- makes the invoice:
    v_item.name || coalesce(' (' || v_o.subject || ')', '') || ' for ' || coalesce(v_name, 'your child') -- what and who,
      || ', ' || to_char(p_start, 'FMDD Mon YYYY') || ' to ' || to_char(v_p.last_day, 'FMDD Mon YYYY'), -- and the dates it covers,
    v_p.amount, p_start); -- the amount, due on the period's first day
  insert into public.billing_shop_order_invoices (order_id, invoice_id, period_start, period_end) values (p_order, v_invoice, p_start, v_p.last_day); -- links it to the order
  return v_invoice; -- gives back its id
end; -- finish
$$; -- end of the function
revoke all on function private.shop_bill_period(uuid, date) from public; -- only database functions use it

-- Brings an order up to date after one of its invoices is paid: a one-off
-- goes to CLG to deliver, and an ongoing add-on gets access to the end of
-- its paid periods.
create or replace function private.shop_refresh(p_order uuid) -- the order
returns void -- gives back nothing
language plpgsql security definer -- writes billing and shared add-on tables for the database
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
declare -- working values:
  v_o public.billing_shop_orders; -- the order
  v_item public.billing_shop_items; -- what was bought
  v_until date; -- the last day paid for
  v_name text; -- the student's name
begin -- start
  select * into v_o from public.billing_shop_orders where id = p_order for update; -- reads the order (and locks it)
  select * into v_item from public.billing_shop_items where code = v_o.item; -- reads the item
  select max(oi.period_end) into v_until -- the last day of the latest paid period
  from public.billing_shop_order_invoices oi join public.billing_invoices i on i.id = oi.invoice_id -- from the order's invoices
  where oi.order_id = p_order and i.status = 'paid'; -- that are paid
  if v_until is null then return; end if; -- nothing paid yet: nothing to do

  if v_o.pay_every = 'once' then -- a one-off:
    if v_o.status = 'waiting' then -- just paid:
      update public.billing_shop_orders set status = 'to_deliver' where id = p_order; -- CLG needs to deliver it
      select full_name into v_name from public.students where id = v_o.student_id; -- the student's name
      perform private.notify_admins('Add-on to deliver', -- tells the owner and operations admins:
        coalesce(v_name, 'A student') || ' has paid for: ' || v_item.name || '. Please arrange it, then mark it delivered in Billing, Add-on orders.'); -- what and what to do
    end if; -- end of the check
    return; -- done
  end if; -- end of the one-off

  update public.billing_shop_orders -- an ongoing add-on:
  set paid_until = v_until, status = case when status = 'waiting' then 'active' else status end -- paid to the new day, and running
  where id = p_order; -- (this order)
  if v_item.add_on is not null and v_until >= private.billing_today() then -- it gives access (and the paid period is not already over):
    insert into public.add_on_members (add_on, student_id, starts_on, ends_on, note, created_by) -- adds it to the student's profile:
    values (v_item.add_on, v_o.student_id, private.billing_today(), v_until, 'Bought in the app', v_o.created_by) -- from today to the paid day
    on conflict (add_on, student_id) do update -- already there:
      set ends_on = greatest(public.add_on_members.ends_on, excluded.ends_on), -- runs to the later day
          note = 'Bought in the app' -- (bought in the app)
      where public.add_on_members.ends_on is not null; -- only a row with an end day (one given with no end, such as by the program, is left alone)
  end if; -- end of the access
end; -- finish
$$; -- end of the function
revoke all on function private.shop_refresh(uuid) from public; -- only database functions use it

-- When an add-on invoice is paid (however it was paid), the order is
-- brought up to date straight away.
create or replace function private.shop_invoice_changed() -- runs after an invoice's status changes
returns trigger language plpgsql security definer -- writes for the database
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
declare -- working values:
  r record; -- each order the invoice is for
begin -- start
  for r in select order_id from public.billing_shop_order_invoices where invoice_id = new.id loop -- each order for this invoice:
    perform private.shop_refresh(r.order_id); -- brings it up to date
  end loop; -- next one
  return null; -- (an "after" trigger gives nothing back)
end; -- finish
$$; -- end of the function
revoke all on function private.shop_invoice_changed() from public; -- only the trigger uses it
drop trigger if exists shop_invoice_changed on public.billing_invoices; -- replaces the trigger if run again
create trigger shop_invoice_changed after update of status on public.billing_invoices -- after an invoice's status changes
  for each row when (new.kind = 'add_on' and new.status = 'paid' and old.status is distinct from new.status) -- only add-on invoices that become paid
  execute function private.shop_invoice_changed(); -- runs the function above

-- ===========================================================================
-- 5. Buying, cancelling and delivering
-- ===========================================================================

-- The person who pays buys an add-on for a student. Gives back the order.
create or replace function public.shop_buy(p_student uuid, p_item text, p_pay_every text, p_subject text default null) -- the student, item, how often (once, week, term or year) and subject
returns uuid -- the new order's id
language plpgsql security definer -- writes billing tables for them; checks who is asking first
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
declare -- working values:
  v_from date; -- the shop's start date
  v_family uuid; -- the student's family
  v_item public.billing_shop_items; -- what they are buying
  v_mode text; -- the add-on's switch (free, paid or off)
  v_order uuid; -- the new order
  v_name text; -- the student's first name
begin -- start
  select add_ons_shop_from into v_from from public.billing_settings; -- the shop's start date
  if v_from is null or private.billing_today() < v_from then -- not open:
    raise exception 'The add-ons shop is not open yet.' using errcode = '22023'; -- plain message
  end if; -- end of the check
  select family_id, split_part(trim(full_name), ' ', 1) into v_family, v_name from public.students where id = p_student; -- the student's family and first name
  if v_family is null or not (private.is_family_payer(v_family) or private.is_pay_admin()) then -- not the person who pays (or the owner or Finance):
    raise exception 'Only the person who pays for this family can buy add-ons.' using errcode = '42501'; -- plain message
  end if; -- end of the check
  select * into v_item from public.billing_shop_items where code = p_item and active; -- reads the item
  if v_item.code is null then -- not offered:
    raise exception 'That add-on is not available.' using errcode = '22023'; -- plain message
  end if; -- end of the check
  select mode into v_mode from public.add_ons where code = v_item.add_on; -- the add-on's switch (if it gives access)
  if v_item.add_on is not null and v_mode is distinct from 'paid' then -- free for everyone, or switched off:
    raise exception 'That add-on is not for sale at the moment.' using errcode = '22023'; -- plain message
  end if; -- end of the check
  if (v_item.kind = 'once') <> (p_pay_every = 'once') or p_pay_every not in ('once', 'week', 'term', 'year') then -- a payment choice that does not fit:
    raise exception 'Please choose how often to pay: weekly, per term or yearly.' using errcode = '22023'; -- plain message
  end if; -- end of the check
  if v_item.per_subject and char_length(trim(coalesce(p_subject, ''))) = 0 then -- materials with no subject:
    raise exception 'Please name the subject.' using errcode = '22023'; -- plain message
  end if; -- end of the check
  if v_item.add_on is not null and exists ( -- the student already has it with no end day (for example in the Student Success Program):
    select 1 from public.add_on_members m where m.add_on = v_item.add_on and m.student_id = p_student and m.ends_on is null) then -- (given with no end)
    raise exception '% already has this add-on.', coalesce(v_name, 'This student') using errcode = '22023'; -- plain message
  end if; -- end of the check
  if v_item.kind = 'ongoing' and exists ( -- already running:
    select 1 from public.billing_shop_orders o where o.student_id = p_student and o.item = p_item -- this item for this student
      and coalesce(lower(o.subject), '') = coalesce(lower(trim(p_subject)), '') and o.status in ('waiting', 'active', 'cancelling')) then -- (same subject, not ended)
    raise exception '% already has this add-on. It renews by itself.', coalesce(v_name, 'This student') using errcode = '22023'; -- plain message
  end if; -- end of the check

  insert into public.billing_shop_orders (family_id, student_id, item, pay_every, subject, created_by) -- records the order:
  values (v_family, p_student, p_item, p_pay_every, case when v_item.per_subject then left(trim(p_subject), 100) end, auth.uid()) -- for the family and student
  returning id into v_order; -- keeps its id
  if p_pay_every = 'once' then -- a one-off:
    insert into public.billing_shop_order_invoices (order_id, invoice_id, period_start, period_end) -- links its invoice:
    values (v_order, private.shop_invoice(v_family, p_student, v_item.once_price, v_item.name || ' for ' || coalesce(v_name, 'your child'), -- one invoice,
            (select amount_cents from public.billing_price_items where code = v_item.once_price), private.billing_today()), -- at its price, due today
            private.billing_today(), private.billing_today()); -- (dated today)
  else -- ongoing:
    perform private.shop_bill_period(v_order, private.billing_today()); -- the first period's invoice, starting today
  end if; -- end of the choice
  return v_order; -- gives back the order
end; -- finish
$$; -- end of the function
revoke all on function public.shop_buy(uuid, text, text, text) from public, anon; -- nobody by default, and never someone signed out
grant execute on function public.shop_buy(uuid, text, text, text) to authenticated; -- signed-in people (the checks are inside)

-- The person who pays (or an admin) cancels an ongoing add-on. It stops at
-- the end of the period already paid for; an unpaid invoice for a period
-- that has not started is cancelled. A one-off can be cancelled only before
-- it is paid.
create or replace function public.shop_cancel(p_order uuid) -- the order
returns void -- gives back nothing
language plpgsql security definer -- writes billing tables for them; checks who is asking first
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
declare -- working values:
  v_o public.billing_shop_orders; -- the order
begin -- start
  select * into v_o from public.billing_shop_orders where id = p_order for update; -- reads the order (and locks it)
  if v_o.id is null or not (private.is_family_payer(v_o.family_id) or private.is_admin()) then -- not theirs:
    raise exception 'Only the person who pays for this family can cancel this add-on.' using errcode = '42501'; -- plain message
  end if; -- end of the check
  if v_o.status not in ('waiting', 'active') then -- already ending, ended or paid for as a one-off:
    raise exception 'This add-on cannot be cancelled now. Please contact CLG.' using errcode = '22023'; -- plain message
  end if; -- end of the check
  if v_o.status = 'waiting' and exists ( -- its first payment is already being taken:
    select 1 from public.billing_shop_order_invoices oi join public.billing_payments p on p.invoice_id = oi.invoice_id -- (the order's payments)
    where oi.order_id = p_order and p.status = 'processing') then -- (still processing)
    raise exception 'The payment for this add-on is being processed, so it cannot be cancelled right now. Please try again tomorrow.' using errcode = '22023'; -- plain message
  end if; -- end of the check
  perform private.shop_void(i.id, 'Add-on cancelled by the family') -- cancels each unpaid invoice of the order
  from public.billing_shop_order_invoices oi join public.billing_invoices i on i.id = oi.invoice_id -- (the order's invoices)
  where oi.order_id = p_order and i.status = 'open' -- that are unpaid
    and (v_o.status = 'waiting' or oi.period_start > private.billing_today()); -- (all of them before anything is paid, otherwise only periods not yet started)
  update public.billing_shop_orders -- marks the order:
  set status = case when v_o.status = 'waiting' then 'ended' else 'cancelling' end, -- ended if nothing was paid, otherwise stopping at the end of the paid period
      end_note = 'Cancelled' -- (why)
  where id = p_order; -- (this order)
end; -- finish
$$; -- end of the function
revoke all on function public.shop_cancel(uuid) from public, anon; -- nobody by default, and never someone signed out
grant execute on function public.shop_cancel(uuid) to authenticated; -- signed-in people (the checks are inside)

-- An admin marks a one-off add-on as delivered.
create or replace function public.shop_mark_delivered(p_order uuid, p_note text default null) -- the order and a note
returns void -- gives back nothing
language plpgsql security definer -- writes billing tables for them; checks who is asking first
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
begin -- start
  if not (private.is_front_desk() or private.is_finance_admin()) then -- not an admin who delivers:
    raise exception 'Only CLG admins can mark an add-on delivered.' using errcode = '42501'; -- plain message
  end if; -- end of the check
  update public.billing_shop_orders -- marks it delivered:
  set status = 'delivered', delivered_at = now(), delivered_by = auth.uid(), delivery_note = nullif(left(trim(coalesce(p_note, '')), 500), '') -- now, by them, with the note
  where id = p_order and status = 'to_deliver'; -- only a paid one-off waiting to be delivered
  if not found then -- nothing changed:
    raise exception 'This add-on is not waiting to be delivered.' using errcode = '22023'; -- plain message
  end if; -- end of the check
end; -- finish
$$; -- end of the function
revoke all on function public.shop_mark_delivered(uuid, text) from public, anon; -- nobody by default, and never someone signed out
grant execute on function public.shop_mark_delivered(uuid, text) to authenticated; -- signed-in people (the check is inside)

-- ===========================================================================
-- 6. The daily run
-- ===========================================================================
-- Called by the daily billing run (or by the owner or a Finance admin).
-- Renews ongoing add-ons before their paid period ends, ends add-ons unpaid
-- for 14 days, and ends cancelled add-ons once their paid period is over.
-- Gives back how many orders changed.
create or replace function public.billing_run_shop(p_today date default null) -- the day (today in Adelaide if left out)
returns integer -- how many orders changed
language plpgsql security definer -- writes billing tables for the database
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
declare -- working values:
  v_today date := coalesce(p_today, private.billing_today()); -- the day to work for
  v_count int := 0; -- how many changed
  r record; -- one order at a time
  v_last record; -- an order's latest period
  v_amount int; -- a renewal's amount
  v_name text; -- the student's first name
begin -- start
  if not (private.is_backend() or private.is_pay_admin()) then -- only the server, the owner or a Finance admin:
    raise exception 'Only the owner or a Finance admin can run the add-ons shop' using errcode = '42501'; -- anyone else is refused
  end if; -- end of the check

  -- Step 1: paid invoices the trigger has not caught (for example payments entered in bulk).
  for r in select o.id from public.billing_shop_orders o where o.status in ('waiting', 'active') loop -- each open order:
    perform private.shop_refresh(r.id); -- brings it up to date
  end loop; -- next one

  -- Step 2: unpaid for 14 days: the add-on ends and the invoice is cancelled.
  for r in -- each order with an invoice unpaid 14 days after it was due:
    select distinct o.id, o.status, o.student_id, o.family_id, o.item from public.billing_shop_orders o -- open orders
    join public.billing_shop_order_invoices oi on oi.order_id = o.id join public.billing_invoices i on i.id = oi.invoice_id -- with their invoices
    where o.status in ('waiting', 'active', 'cancelling') and i.status = 'open' and i.due_on + 14 < v_today -- unpaid more than 14 days after the due day
      and not exists (select 1 from public.billing_payments p where p.invoice_id = i.id and p.status in ('processing', 'succeeded')) -- with no payment on its way
  loop -- for each one:
    perform private.shop_void(i.id, 'Add-on not paid within 14 days') -- cancels its unpaid invoices
    from public.billing_shop_order_invoices oi join public.billing_invoices i on i.id = oi.invoice_id -- (the order's invoices)
    where oi.order_id = r.id and i.status = 'open'; -- that are unpaid (one with a payment on its way is left alone)
    update public.billing_shop_orders set status = 'ended', end_note = 'Ended because the payment was not made within 14 days' where id = r.id; -- ends it
    select split_part(trim(full_name), ' ', 1) into v_name from public.students where id = r.student_id; -- the student's first name
    perform private.add_notice(a.bill_payer_id, null, null, 'add_on', 'Add-on ended', -- tells the person who pays:
      'The ' || (select name from public.billing_shop_items where code = r.item) || ' add-on for ' || coalesce(v_name, 'your child') -- which add-on,
        || ' has ended because its payment was not made within 14 days. You can buy it again in Billing at any time.', now()) -- why, and what they can do
    from public.billing_accounts a where a.family_id = r.family_id and a.bill_payer_id is not null; -- (the bill payer)
    v_count := v_count + 1; -- counts it
  end loop; -- next one

  -- Step 3: cancelled add-ons end once the paid period is over (access ends
  -- by itself on the paid day).
  update public.billing_shop_orders set status = 'ended' -- ends them
  where status = 'cancelling' and coalesce(paid_until, v_today - 1) < v_today; -- whose paid period is over
  get diagnostics v_amount = row_count; v_count := v_count + v_amount; -- counts them

  -- Step 4: renewals. The next period's invoice is made 7 days before the
  -- paid period ends (2 days for weekly), and the person who pays is told
  -- when it will be taken.
  for r in -- each running ongoing add-on:
    select o.id, o.pay_every, o.family_id, o.student_id, o.item from public.billing_shop_orders o where o.status = 'active' -- (running, not cancelled)
  loop -- for each one:
    select max(oi.period_end) as period_end into v_last from public.billing_shop_order_invoices oi -- the last day already invoiced
    join public.billing_invoices i on i.id = oi.invoice_id where oi.order_id = r.id and i.status <> 'void'; -- (not cancelled invoices)
    if v_last.period_end is null then continue; end if; -- nothing invoiced: skips
    v_amount := case when r.pay_every = 'week' then 2 else 7 end; -- how many days ahead it renews (2 for weekly, otherwise 7)
    if v_last.period_end - v_today > v_amount then continue; end if; -- not yet time: skips
    begin -- makes the renewal (a missing term date is reported, not fatal):
      perform private.shop_bill_period(r.id, v_last.period_end + 1); -- the next period's invoice
      select i.total_cents into v_amount from public.billing_shop_order_invoices oi join public.billing_invoices i on i.id = oi.invoice_id -- its amount
      where oi.order_id = r.id order by oi.period_start desc limit 1; -- (the newest)
      select split_part(trim(full_name), ' ', 1) into v_name from public.students where id = r.student_id; -- the student's first name
      perform private.add_notice(a.bill_payer_id, null, null, 'add_on', 'Add-on renewing', -- tells the person who pays:
        'The ' || (select name from public.billing_shop_items where code = r.item) || ' add-on for ' || coalesce(v_name, 'your child') -- which add-on,
          || ' renews on ' || to_char(v_last.period_end + 1, 'FMDD Month YYYY') || '. $' || to_char(v_amount / 100.0, 'FM999990.00') -- when, and how much,
          || ' will be taken from your saved card or bank account. To stop it, cancel it in Billing before then.', now()) -- how to stop it
      from public.billing_accounts a where a.family_id = r.family_id and a.bill_payer_id is not null; -- (the bill payer)
      v_count := v_count + 1; -- counts it
    exception when sqlstate '22023' then -- no term dates for the next term:
      perform private.notify_admins('Add-on could not renew', 'An add-on paid per term could not renew because the next school term dates are missing. Please add them in Billing, Prices and settings.'); -- asks admins to add them
    end; -- end of the renewal
  end loop; -- next one

  return v_count; -- gives back how many changed
end; -- finish
$$; -- end of the function
revoke all on function public.billing_run_shop(date) from public, anon; -- nobody by default, and never someone signed out
grant execute on function public.billing_run_shop(date) to authenticated, service_role; -- signed-in admins (checked inside) and the daily run

-- ===========================================================================
-- 7. What the shop offers, for the families' Billing page
-- ===========================================================================
-- Gives back whether the shop is open and the add-ons on sale with their
-- prices in cents. Families cannot read billing settings or the add-ons
-- switches themselves, so this hands over only what the page needs. An
-- ongoing add-on that is free for everyone or switched off is left out.
create or replace function public.shop_offer() -- no inputs
returns jsonb -- {open, items: [...]}
language sql stable security definer -- reads settings and prices for them
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
  select jsonb_build_object( -- builds the answer:
    'open', coalesce((select s.add_ons_shop_from <= private.billing_today() from public.billing_settings s), false), -- open when the start date has come
    'items', coalesce((select jsonb_agg(jsonb_build_object( -- and each add-on on sale:
        'code', i.code, 'name', i.name, 'description', i.description, 'kind', i.kind, 'per_subject', i.per_subject, -- what it is,
        'once', po.amount_cents, 'week', pw.amount_cents, 'term', pt.amount_cents, 'year', py.amount_cents) -- and its prices
      order by i.sort, i.name) -- (in the page's order)
      from public.billing_shop_items i -- from the shop list
      left join public.add_ons a on a.code = i.add_on -- with its access switch (if it gives access)
      left join public.billing_price_items po on po.code = i.once_price -- the one-off price
      left join public.billing_price_items pw on pw.code = i.week_price -- the weekly price
      left join public.billing_price_items pt on pt.code = i.term_price -- the per term price
      left join public.billing_price_items py on py.code = i.year_price -- the yearly price
      where i.active and (i.add_on is null or a.mode = 'paid')), '[]'::jsonb) -- offered, and sold (not free for everyone or switched off)
  ) -- end of the answer
  where auth.uid() is not null; -- (only for someone signed in)
$$; -- end of the function
revoke all on function public.shop_offer() from public, anon; -- nobody by default, and never someone signed out
grant execute on function public.shop_offer() to authenticated; -- signed-in people
