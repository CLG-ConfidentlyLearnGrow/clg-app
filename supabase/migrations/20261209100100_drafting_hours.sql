-- Summary: drafting feedback hours (billing module), from Carla's notes of
-- 3 Dec 2026, confirmed 9 Dec 2026. Each student has a yearly balance of
-- drafting feedback time:
--   * Student Success Program students get hours each calendar year by year
--     level: Year 12 20 hr, Year 11 15 hr, Year 10 10 hr, Years 7 to 9 5 hr
--     (while their place is secured or enrolled).
--   * Hours bought in the add-ons shop (1 hour, or a 5-hour block) are added
--     straight away once paid, for the year they were bought in.
--   * The owner or a Finance admin can add hours by hand (for example as a
--     goodwill gesture).
-- A tutor teaching the student (or an admin) records drafting feedback as
-- they give it. It cannot go past the hours left: the family can buy more.
-- When a tutor records it, it also goes on their My pay hours (as "Other
-- work CLG set") for the usual approval; if that entry is declined or taken
-- back, the time is given back to the student.
--
-- Billing writes its own tables: the two drafting tables, its shop orders
-- and hour logs. Students, Student Success places and tutor assignments are
-- only read.
-- Safe to run more than once. Run after 20261204400100_add_ons_shop.sql.

-- ===========================================================================
-- 1. Hours given, and hours used
-- ===========================================================================
create table if not exists public.billing_drafting_hours ( -- extra hours added to a student's balance
  id uuid primary key default gen_random_uuid(), -- the entry's id
  student_id uuid not null references public.students (id) on delete cascade, -- the student
  year integer not null check (year between 2026 and 2100), -- the calendar year the hours are for
  minutes integer not null check (minutes between 15 and 6000), -- how much time
  source text not null check (source in ('add_on', 'admin')), -- bought in the shop, or added by an admin
  order_id uuid unique references public.billing_shop_orders (id) on delete set null, -- the shop order (bought hours only, once each)
  note text check (char_length(note) <= 300), -- why, in plain words
  created_by uuid references public.accounts (id) on delete set null, -- who added it (empty when bought)
  created_at timestamptz not null default now() -- when
); -- end of the table
create index if not exists billing_drafting_hours_student on public.billing_drafting_hours (student_id, year); -- a student's hours for a year
create index if not exists billing_drafting_hours_created_by on public.billing_drafting_hours (created_by) where created_by is not null; -- keeps the link fast

create table if not exists public.billing_drafting_uses ( -- drafting feedback given
  id uuid primary key default gen_random_uuid(), -- the entry's id
  student_id uuid not null references public.students (id) on delete cascade, -- the student
  tutor_id uuid references public.accounts (id) on delete set null, -- who gave the feedback
  work_date date not null, -- the day it was given
  minutes integer not null check (minutes between 15 and 720 and minutes % 15 = 0), -- how long, in 15-minute steps
  note text not null check (char_length(trim(note)) between 3 and 300), -- what was reviewed (for example "Year 12 English essay, second draft")
  hour_log_id uuid references public.billing_hour_logs (id) on delete cascade, -- the tutor's My pay entry (taking it back gives the time back)
  created_by uuid references public.accounts (id) on delete set null, -- who recorded it
  created_at timestamptz not null default now() -- when
); -- end of the table
create index if not exists billing_drafting_uses_student on public.billing_drafting_uses (student_id, work_date); -- a student's uses by day
create index if not exists billing_drafting_uses_tutor on public.billing_drafting_uses (tutor_id) where tutor_id is not null; -- keeps the link fast
create index if not exists billing_drafting_uses_log on public.billing_drafting_uses (hour_log_id) where hour_log_id is not null; -- keeps the link fast
create index if not exists billing_drafting_uses_created_by on public.billing_drafting_uses (created_by) where created_by is not null; -- keeps the link fast

alter table public.billing_drafting_hours enable row level security; -- reads go through the rules below
alter table public.billing_drafting_uses enable row level security; -- reads go through the rules below
revoke all on public.billing_drafting_hours, public.billing_drafting_uses from anon; -- signed-out visitors see nothing
revoke insert, update, delete, truncate on public.billing_drafting_hours, public.billing_drafting_uses from authenticated; -- only the functions below change them
drop policy if exists "see drafting hours" on public.billing_drafting_hours; -- replaces the rule if run again
create policy "see drafting hours" on public.billing_drafting_hours for select to authenticated -- who can read hours given:
  using ((select private.is_finance_admin()) or private.can_view_student(student_id)); -- CLG's billing admins, and whoever can see the student (their family, the student and their tutors)
drop policy if exists "see drafting uses" on public.billing_drafting_uses; -- replaces the rule if run again
create policy "see drafting uses" on public.billing_drafting_uses for select to authenticated -- who can read feedback given:
  using ((select private.is_finance_admin()) or private.can_view_student(student_id)); -- the same people
grant select on public.billing_drafting_hours, public.billing_drafting_uses to authenticated; -- reading is allowed, within the rules
grant all on public.billing_drafting_hours, public.billing_drafting_uses to service_role; -- the server can do everything

-- ===========================================================================
-- 2. The balance
-- ===========================================================================

-- The Student Success Program's yearly drafting time for a student, by year
-- level (Carla, 9 Dec 2026): none unless their place is secured or enrolled.
create or replace function private.drafting_program_minutes(p_student uuid) -- the student
returns integer -- minutes for the year
language sql stable security definer -- reads students and program places for the database
set search_path = '' -- only fully named tables, for safety
as $$ -- the answer
  select coalesce((select case s.year_level -- by year level:
      when 'Year 12' then 1200 -- 20 hours
      when 'Year 11' then 900 -- 15 hours
      when 'Year 10' then 600 -- 10 hours
      when 'Year 9' then 300 when 'Year 8' then 300 when 'Year 7' then 300 -- 5 hours
      else 0 end -- other year levels: none
    from public.students s join public.ssp_enrolments e on e.student_id = s.id -- the student and their program place
    where s.id = p_student and e.status in ('secured', 'enrolled')), 0) -- only with a secured or enrolled place
$$; -- end of the function
revoke all on function private.drafting_program_minutes(uuid) from public; -- only database functions use it

-- A student's drafting time for a year: from the program, bought or added,
-- used, and left. Used time on a My pay entry that was declined does not
-- count.
create or replace function private.drafting_minutes(p_student uuid, p_year integer) -- the student and the year
returns table (program_minutes integer, extra_minutes integer, used_minutes integer, left_minutes integer) -- the four figures
language sql stable security definer -- reads billing tables for the database
set search_path = '' -- only fully named tables, for safety
as $$ -- the answer
  with f as (select -- works out:
    private.drafting_program_minutes(p_student) as p, -- the program's time,
    coalesce((select sum(h.minutes) from public.billing_drafting_hours h where h.student_id = p_student and h.year = p_year), 0)::int as x, -- the time bought or added this year,
    coalesce((select sum(u.minutes) from public.billing_drafting_uses u -- and the time used this year
      left join public.billing_hour_logs l on l.id = u.hour_log_id -- (with its My pay entry, if any)
      where u.student_id = p_student and extract(year from u.work_date) = p_year -- for this student this year
        and coalesce(l.status, 'approved') <> 'declined'), 0)::int as u) -- (not declined)
  select f.p, f.x, f.u, f.p + f.x - f.u from f -- the four figures
$$; -- end of the function
revoke all on function private.drafting_minutes(uuid, integer) from public; -- only database functions use it

-- The balance for this year, for a student the person may see (their
-- family, the student, their tutor, or CLG's admins). Gives nothing for
-- anyone else.
create or replace function public.drafting_balance(p_student uuid) -- the student
returns table (program_minutes integer, extra_minutes integer, used_minutes integer, left_minutes integer) -- from the program, bought or added, used, and left
language sql stable security definer -- reads billing tables for them, after the check
set search_path = '' -- only fully named tables, for safety
as $$ -- the answer
  select d.* from private.drafting_minutes(p_student, extract(year from private.billing_today())::int) d -- this year's figures
  where private.is_finance_admin() or private.can_view_student(p_student) -- only for someone who may see the student
$$; -- end of the function
revoke all on function public.drafting_balance(uuid) from public, anon; -- nobody by default, and never someone signed out
grant execute on function public.drafting_balance(uuid) to authenticated; -- signed-in people (checked inside)

-- For CLG's admins: every student with drafting time this year, with their
-- figures, for the Drafting hours card.
create or replace function public.drafting_overview() -- no inputs
returns table (student_id uuid, student_name text, year_level text, program_minutes integer, extra_minutes integer, used_minutes integer, left_minutes integer) -- each student and their figures
language plpgsql stable security definer -- reads for them, after the check
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
declare -- working values:
  v_year int := extract(year from private.billing_today())::int; -- this year
begin -- start
  if not (private.is_finance_admin() or private.is_front_desk()) then -- not an admin:
    raise exception 'Only CLG admins can see drafting hours for every student' using errcode = '42501'; -- plain message
  end if; -- end of the check
  return query -- gives back:
    select s.id, s.full_name, s.year_level, d.program_minutes, d.extra_minutes, d.used_minutes, d.left_minutes -- each student's figures
    from public.students s cross join lateral private.drafting_minutes(s.id, v_year) d -- (worked out for each)
    where s.id in ( -- only students with drafting time or use this year:
      select e.student_id from public.ssp_enrolments e where e.status in ('secured', 'enrolled') -- in the program,
      union select h.student_id from public.billing_drafting_hours h where h.year = v_year -- given hours this year,
      union select u.student_id from public.billing_drafting_uses u where extract(year from u.work_date) = v_year) -- or who used some this year
    order by s.full_name; -- by name
end; -- finish
$$; -- end of the function
revoke all on function public.drafting_overview() from public, anon; -- nobody by default, and never someone signed out
grant execute on function public.drafting_overview() to authenticated; -- signed-in people (checked inside)

-- ===========================================================================
-- 3. Recording feedback, and adding hours
-- ===========================================================================

-- A tutor teaching the student (or an admin) records drafting feedback.
-- Refused past the hours left. A tutor must have finished the drafting
-- training first, and their time goes on their My pay hours for approval.
-- Gives back the new entry's id.
create or replace function public.drafting_log(p_student uuid, p_day date, p_minutes integer, p_note text) -- the student, day, minutes and what was reviewed
returns uuid -- the new entry's id
language plpgsql security definer -- writes billing tables for them, after the checks
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
declare -- working values:
  v_admin boolean := private.is_finance_admin() or private.is_front_desk(); -- whether they are a CLG admin
  v_tutor boolean := private.is_tutor_of(p_student); -- whether they teach this student now
  v_left int; -- the minutes left
  v_name text; -- the student's first name
  v_log uuid; -- the My pay entry
  v_id uuid; -- the new entry
begin -- start
  if not (v_admin or v_tutor) then -- neither:
    raise exception 'Only the student''s tutor or a CLG admin can record drafting feedback' using errcode = '42501'; -- plain message
  end if; -- end of the check
  if p_day is null or p_day > private.billing_today() or p_day < private.billing_today() - 60 then -- a day in the future or long ago:
    raise exception 'Please choose the day the feedback was given (within the last 60 days)' using errcode = '22023'; -- plain message
  end if; -- end of the check
  if coalesce(p_minutes, 0) < 15 or p_minutes > 720 or p_minutes % 15 <> 0 then -- not in 15-minute steps:
    raise exception 'Please enter the time in 15-minute steps (15 minutes to 12 hours)' using errcode = '22023'; -- plain message
  end if; -- end of the check
  if char_length(trim(coalesce(p_note, ''))) < 3 then -- nothing said about what was reviewed:
    raise exception 'Please say what you reviewed (for example "English essay, second draft")' using errcode = '22023'; -- plain message
  end if; -- end of the check
  if v_tutor and not v_admin and exists (select 1 from private.training_job_missing(auth.uid(), 'drafting')) then -- training not finished:
    raise exception 'Please finish the drafting training modules in Training first' using errcode = '22023'; -- plain message
  end if; -- end of the check
  perform 1 from public.students where id = p_student for update; -- locks the student, so two entries at once cannot both pass the check below
  select left_minutes into v_left from private.drafting_minutes(p_student, extract(year from p_day)::int); -- the minutes left that year
  select split_part(trim(full_name), ' ', 1) into v_name from public.students where id = p_student; -- the student's first name
  if p_minutes > coalesce(v_left, 0) then -- more than is left:
    raise exception '% has % of drafting feedback left this year. The family can buy more in Billing, Add-ons.', -- plain message, with
      coalesce(v_name, 'This student'), -- the student,
      case when coalesce(v_left, 0) <= 0 then 'no time' else rtrim(to_char(v_left / 60.0, 'FM990.99'), '.') || ' hr' end -- and the time left (with no stray dot)
      using errcode = '22023'; -- (a plain refusal)
  end if; -- end of the check
  if v_tutor and private.billing_tutoring_kind(auth.uid()) is not null then -- a tutor with a tutoring pay rate:
    insert into public.billing_hour_logs (account_id, work_date, minutes, note, work_type, work_category, achieved) -- adds it to their My pay hours:
    values (auth.uid(), p_day, p_minutes, left('Drafting feedback for ' || coalesce(v_name, 'a student'), 300), -- who, when, how long and what,
            private.billing_category_type('set_work'), 'set_work', left(trim(p_note), 1000)) -- as other work CLG set, with what was reviewed
    returning id into v_log; -- keeps its id
  end if; -- end of the pay entry
  insert into public.billing_drafting_uses (student_id, tutor_id, work_date, minutes, note, hour_log_id, created_by) -- records the feedback:
  values (p_student, auth.uid(), p_day, p_minutes, left(trim(p_note), 300), v_log, auth.uid()) -- for the student, by them
  returning id into v_id; -- keeps its id
  return v_id; -- gives it back
end; -- finish
$$; -- end of the function
revoke all on function public.drafting_log(uuid, date, integer, text) from public, anon; -- nobody by default, and never someone signed out
grant execute on function public.drafting_log(uuid, date, integer, text) to authenticated; -- signed-in people (checked inside)

-- The owner or a Finance admin adds drafting time to a student's balance
-- for this year. Gives back the new entry's id.
create or replace function public.drafting_add_hours(p_student uuid, p_minutes integer, p_note text) -- the student, minutes and why
returns uuid -- the new entry's id
language plpgsql security definer -- writes billing tables for them, after the check
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
declare -- working values:
  v_id uuid; -- the new entry
begin -- start
  if not private.is_pay_admin() then -- not the owner or Finance:
    raise exception 'Only the owner or a Finance admin can add drafting hours' using errcode = '42501'; -- plain message
  end if; -- end of the check
  if coalesce(p_minutes, 0) < 15 or p_minutes > 6000 or p_minutes % 15 <> 0 then -- not in 15-minute steps:
    raise exception 'Please enter the time in 15-minute steps (up to 100 hours)' using errcode = '22023'; -- plain message
  end if; -- end of the check
  if char_length(trim(coalesce(p_note, ''))) < 3 then -- no reason:
    raise exception 'Please give a reason' using errcode = '22023'; -- plain message
  end if; -- end of the check
  insert into public.billing_drafting_hours (student_id, year, minutes, source, note, created_by) -- adds the time:
  values (p_student, extract(year from private.billing_today())::int, p_minutes, 'admin', left(trim(p_note), 300), auth.uid()) -- for this year, by them
  returning id into v_id; -- keeps its id
  return v_id; -- gives it back
end; -- finish
$$; -- end of the function
revoke all on function public.drafting_add_hours(uuid, integer, text) from public, anon; -- nobody by default, and never someone signed out
grant execute on function public.drafting_add_hours(uuid, integer, text) to authenticated; -- signed-in people (checked inside)

-- ===========================================================================
-- 4. Hours bought in the add-ons shop go straight onto the balance
-- ===========================================================================
-- The add-ons shop's "bring an order up to date" step, as written on 4 Dec
-- 2026, with one change: a paid drafting add-on adds its hours to the
-- student's balance for this year and is marked delivered, instead of
-- asking an admin to deliver it.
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
    if v_o.status = 'waiting' and v_item.drafting_minutes is not null then -- drafting time, just paid (9 Dec 2026):
      insert into public.billing_drafting_hours (student_id, year, minutes, source, order_id, note) -- adds the time to the balance:
      values (v_o.student_id, extract(year from private.billing_today())::int, v_item.drafting_minutes, 'add_on', p_order, left(v_item.name, 300)) -- for this year
      on conflict (order_id) do nothing; -- (only once per order)
      update public.billing_shop_orders -- marks it delivered:
      set status = 'delivered', delivered_at = now(), delivery_note = 'Hours added to the drafting balance' -- now, with a note
      where id = p_order; -- (this order)
    elsif v_o.status = 'waiting' then -- anything else, just paid:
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
