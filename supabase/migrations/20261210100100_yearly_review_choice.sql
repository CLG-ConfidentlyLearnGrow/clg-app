-- Summary: the family chooses a Term 4 review or a yearly review (progress
-- module, with billing reading the choice), Carla, 10 Dec 2026: "The client
-- chooses whether it is a term 4 report, or a year report - these are
-- different amounts of work, so are different costs."
--
--   * When the review offer is for the last term of the year (a school term
--     or study period ending in November or December), and the "Yearly
--     review" price in Billing, Prices is in use, the offer also carries the
--     yearly review price. The family then chooses: Term 4 review, yearly
--     review, or no thanks. The offer notice says a yearly review is also
--     available.
--   * A yearly review is charged at the yearly review price (price item
--     addon_year_review, $220 to start) and is called an "End-of-year
--     report" for the family, tutor and CLG. A Term 4 review stays a term
--     review at the term review price.
--   * The tutor's notice says it is a yearly review, and tutors are paid
--     longer for writing one (private.billing_year_review_minutes).
--   * Replaces the earlier rule (20261209200100) that called every review
--     ending in November or December an end-of-year report: if that version
--     ran, its automatic column is replaced by a plain yes/no column.
--
-- Progress writes only its own tables; billing only reads term reviews.
-- Changes to existing functions are made in place, only where the old words
-- are still there, so it is safe to run more than once. Run after
-- 20261209200100_check_queue_end_of_year.sql.

-- ---------------------------------------------------------------------------
-- 1. Term reviews: whether the review is a yearly review (end-of-year report)
-- ---------------------------------------------------------------------------
do $$ -- a one-off block
begin -- start
  if exists ( -- the column from the earlier rule is still the automatic (date-based) kind:
    select 1 from pg_catalog.pg_attribute a -- from the list of table columns
    where a.attrelid = 'public.term_reviews'::regclass and a.attname = 'end_of_year' and a.attgenerated <> '' -- on term reviews, named end_of_year, worked out automatically
  ) then -- (end of the check)
    alter table public.term_reviews drop column end_of_year; -- removes it, so the family's choice can be stored instead
  end if; -- done
end; -- finish
$$; -- end of the block
alter table public.term_reviews add column if not exists end_of_year boolean not null default false; -- whether it is a yearly review (end-of-year report); no to start

-- ---------------------------------------------------------------------------
-- 2. Offers: the yearly review price, and what the family chose
-- ---------------------------------------------------------------------------
alter table public.term_review_offers add column if not exists year_price_cents int check (year_price_cents is null or year_price_cents > 0); -- the yearly review price shown (blank when a yearly review is not offered)
alter table public.term_review_offers add column if not exists year_gst boolean not null default false; -- whether that price includes GST
alter table public.term_review_offers add column if not exists chosen text check (chosen is null or chosen in ('term', 'year')); -- which review the family chose (blank before a yes; blank also means a term review)

-- Fills in the yearly review price on a new offer for the last term of the
-- year, when that price is in use. Runs before each new offer is saved.
create or replace function private.offer_year_review_price() -- runs before an offer is added
returns trigger language plpgsql security definer -- reads billing's price list (read only)
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
declare -- working values:
  v_price int; -- the yearly review price in cents
  v_gst boolean; -- whether it includes GST
begin -- start
  if new.period_kind in ('term', 'study_period') and extract(month from new.period_ends_on) >= 11 then -- the last term or study period of the year:
    select amount_cents, gst_applies into v_price, v_gst -- reads the yearly review price
    from public.billing_price_items -- from billing's price list (read only)
    where code = 'addon_year_review' and active and amount_cents > 0; -- only when it is in use with a price
    if v_price is not null then -- in use:
      new.year_price_cents := v_price; -- the offer keeps today's yearly price (so the family pays what they saw)
      new.year_gst := v_gst; -- and whether it includes GST
    end if; -- (end of the price check)
  end if; -- (end of the term check)
  return new; -- saves the offer
end; -- finish
$$; -- end of the function
revoke all on function private.offer_year_review_price() from public; -- only the trigger runs it
drop trigger if exists year_review_price on public.term_review_offers; -- removes the old trigger if the file is run again
create trigger year_review_price before insert on public.term_review_offers -- before each new offer
  for each row execute function private.offer_year_review_price(); -- fills in the yearly price

-- ---------------------------------------------------------------------------
-- 3. Notices: the offer says a yearly review is available, and the tutor's
--    notice says when it is a yearly review
-- ---------------------------------------------------------------------------
create or replace function private.year_review_notice_words() -- runs before a progress notice is added
returns trigger language plpgsql security definer -- reads offers and reviews past the access rules
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
declare -- working values:
  v_o public.term_review_offers; -- the offer the notice is about
begin -- start
  if new.kind = 'review_offer' and new.offer_id is not null then -- an offer notice to the family:
    select * into v_o from public.term_review_offers where id = new.offer_id; -- reads the offer
    if v_o.year_price_cents is not null then -- a yearly review is offered too:
      new.title := left(replace(new.title, 'Term review for', 'Term 4 or yearly review for'), 200); -- says so in the title
      new.body := left(new.body || format(' You can also choose a yearly review (an end-of-year report covering the whole year) for $%s%s.', -- adds the choice
        to_char(v_o.year_price_cents / 100.0, 'FM999990.00'), -- (the yearly price in dollars)
        case when v_o.year_gst then ' including GST' else '' end), 1000); -- (and whether GST is included)
    end if; -- (end of the yearly check)
  elsif new.kind = 'review_due' and new.review_id is not null then -- a "review to write" notice to the tutor:
    if exists (select 1 from public.term_reviews r where r.id = new.review_id and r.end_of_year) then -- for a yearly review:
      new.title := left(replace(new.title, 'Term review to write', 'End-of-year report to write'), 200); -- says so in the title
      new.body := left('This is a yearly review: it covers the whole year, not just the last term. ' || new.body, 1000); -- and in the words
    end if; -- (end of the yearly check)
  end if; -- (end of the kinds)
  return new; -- saves the notice
end; -- finish
$$; -- end of the function
revoke all on function private.year_review_notice_words() from public; -- only the trigger runs it
drop trigger if exists year_review_words on public.progress_notices; -- removes the old trigger if the file is run again
create trigger year_review_words before insert on public.progress_notices -- before each new progress notice
  for each row execute function private.year_review_notice_words(); -- adjusts the words for yearly reviews

-- ---------------------------------------------------------------------------
-- 4. A review made from a yearly choice is an end-of-year report
-- ---------------------------------------------------------------------------
create or replace function private.term_review_year_from_offer() -- runs before a term review is added
returns trigger language plpgsql security definer -- reads the offer past the access rules
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
begin -- start
  if new.offer_id is not null then -- made from a family's offer:
    new.end_of_year := coalesce((select o.chosen = 'year' from public.term_review_offers o where o.id = new.offer_id), false); -- yearly when they chose a yearly review
  end if; -- (end of the check)
  return new; -- saves the review
end; -- finish
$$; -- end of the function
revoke all on function private.term_review_year_from_offer() from public; -- only the trigger runs it
drop trigger if exists year_from_offer on public.term_reviews; -- removes the old trigger if the file is run again
create trigger year_from_offer before insert on public.term_reviews -- before each new term review
  for each row execute function private.term_review_year_from_offer(); -- sets whether it is yearly

-- ---------------------------------------------------------------------------
-- 5. Charging a yearly review at its own price (the answer function, changed
--    in place)
-- ---------------------------------------------------------------------------
select private.retarget_function('public.answer_term_review_offer', -- the price item:
  'v_student.id, ''term_review'',', -- old: always the term review price item,
  'v_student.id, case when v_o.chosen = ''year'' then ''addon_year_review'' else ''term_review'' end,'); -- new: the yearly one when chosen
select private.retarget_function('public.answer_term_review_offer', -- the words on the invoice:
  '''Term review, '' || v_o.period_label', -- old,
  'case when v_o.chosen = ''year'' then ''Yearly review (end-of-year report), '' else ''Term review, '' end || v_o.period_label'); -- new
select private.retarget_function('public.answer_term_review_offer', -- the amount:
  'v_o.price_cents, v_o.gst_applies);', -- old: the term price,
  'case when v_o.chosen = ''year'' then v_o.year_price_cents else v_o.price_cents end, case when v_o.chosen = ''year'' then v_o.year_gst else v_o.gst_applies end);'); -- new: the yearly price when chosen
select private.retarget_function('public.answer_term_review_offer', -- the notice to CLG's admins:
  'left(''Term review booked: '' || v_student', -- old,
  'left(case when v_o.chosen = ''year'' then ''Yearly review booked: '' else ''Term review booked: '' end || v_student'); -- new

-- The family (or CLG for them) answers with a choice: a term review, a
-- yearly review, or no. Records the choice, then uses the existing answer
-- function, which checks who is asking, charges and makes the tutor's draft.
-- Gives back the invoice number, if one was made.
create or replace function public.answer_review_offer(p_offer uuid, p_choice text, p_no_charge boolean default false) -- takes the offer, the choice and "no charge"
returns text -- the invoice number (or nothing)
language plpgsql security definer -- writes the offer after its own checks
set search_path = '' -- only fully named tables, for safety
as $$ -- the code
declare -- working values:
  v_o public.term_review_offers; -- the offer
begin -- start
  if p_choice is null or p_choice not in ('term', 'year', 'no') then -- no choice, or an odd one:
    raise exception 'Please choose a term review, a yearly review or no thanks' using errcode = '22023'; -- plain message
  end if; -- (end of the check)
  select * into v_o from public.term_review_offers where id = p_offer for update; -- reads the offer, holding it while it changes
  if v_o.id is null or not (private.is_front_desk() or private.is_finance_admin() -- no such offer, or the person is not a CLG admin
                            or private.can_answer_term_review(v_o.student_id)) then -- or the family member who answers:
    raise exception 'Offer not found' using errcode = 'P0002'; -- says it was not found (without saying whether it exists)
  end if; -- (end of the check)
  if p_choice = 'year' and v_o.year_price_cents is null then -- a yearly review that was not offered:
    raise exception 'A yearly review is not offered for this period. Please choose a term review.' using errcode = '22023'; -- plain message
  end if; -- (end of the check)
  if v_o.answer = 'yes' then -- already booked:
    raise exception 'This review is already booked. To change it, please contact CLG.' using errcode = '22023'; -- refuses (it may already be invoiced)
  end if; -- (end of the check)
  update public.term_review_offers -- records the choice:
  set chosen = case p_choice when 'no' then null else p_choice end -- term or year (blank for no)
  where id = p_offer; -- on this offer
  return public.answer_term_review_offer(p_offer, p_choice <> 'no', p_no_charge); -- answers it (checks, invoice and draft as before)
end; -- finish
$$; -- end of the function
revoke all on function public.answer_review_offer(uuid, text, boolean) from public, anon; -- not for signed-out visitors
grant execute on function public.answer_review_offer(uuid, text, boolean) to authenticated; -- signed-in people (it checks who they are)

-- ---------------------------------------------------------------------------
-- 6. Billing: tutors are paid longer for a yearly review (pay function
--    changed in place; billing only reads term reviews)
-- ---------------------------------------------------------------------------
-- How long a yearly review is paid for (a term review stays 1 hour).
create or replace function private.billing_year_review_minutes() -- no inputs
returns int language sql immutable -- always gives the same answer
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the answer:
  select 120 -- 120 minutes, 2 hours (change this number if CLG changes the time)
$$; -- end of the function
revoke all on function private.billing_year_review_minutes() from public, anon, authenticated; -- only used inside the database

do $$ -- a one-off block
declare -- working values:
  v_def text; -- the pay function's current code
begin -- start
  if to_regprocedure('public.billing_build_term_review_pay(date, date)') is null then return; end if; -- not there: nothing to do
  v_def := pg_catalog.pg_get_functiondef('public.billing_build_term_review_pay(date, date)'::regprocedure); -- reads its current code
  if strpos(v_def, 'billing_year_review_minutes') > 0 then return; end if; -- already changed (the file ran before): nothing to do
  v_def := replace(v_def, 'select tr.id, tr.tutor_id, tr.student_id, tr.term_label,', -- each review it reads also gets:
    'select tr.id, tr.tutor_id, tr.student_id, tr.term_label, tr.end_of_year, case when tr.end_of_year then private.billing_year_review_minutes() else v_minutes end as minutes,'); -- whether it is yearly, and its paid time
  v_def := replace(v_def, 'r.id, v_minutes, v_rate,', 'r.id, r.minutes, v_rate,'); -- the line uses that review's paid time
  v_def := replace(v_def, 'round(v_rate * v_minutes / 60.0)::int', 'round(v_rate * r.minutes / 60.0)::int'); -- and pays for that time
  v_def := replace(v_def, ''' (writing the term review)''', 'case when r.end_of_year then '' (writing the yearly review)'' else '' (writing the term review)'' end'); -- and says which kind it was
  execute v_def; -- saves the changed function
end; -- finish
$$; -- end of the block

-- ---------------------------------------------------------------------------
-- 7. The Progress number no longer counts reviews (the Check queue does).
--    The same change as 20261209200100, repeated here in case that file was
--    skipped.
-- ---------------------------------------------------------------------------
do $$ -- a one-off block
declare -- working values:
  v_def text; -- the function's current code
  v_old text := 'n := (select count(*) from public.term_reviews where status = ''submitted'')'; -- the part to change
begin -- start
  if to_regprocedure('public.to_do_counts()') is null then return; end if; -- not there: nothing to do
  v_def := pg_catalog.pg_get_functiondef('public.to_do_counts()'::regprocedure); -- reads its current code
  if strpos(v_def, v_old) > 0 then -- still counting reviews under Progress:
    v_def := replace(v_def, v_old, 'n := 0 -- term reviews are counted on the Check queue tab (9 Dec 2026)'); -- stops counting them there
    execute v_def; -- saves the changed function
  end if; -- done
end; -- finish
$$; -- end of the block

-- ---------------------------------------------------------------------------
-- 8. Work and reports: families can upload a school learning plan (Carla,
--    10 Dec 2026: "The parents/student should be uploading any school made
--    plans to their account"). Like school reports, it comes from a parent
--    (or a student who manages their own account), never from a tutor.
-- ---------------------------------------------------------------------------
alter table public.learning_evidence drop constraint if exists learning_evidence_kind_check; -- replaces the list of kinds
alter table public.learning_evidence add constraint learning_evidence_kind_check -- the new list:
  check (kind in ('graded_work', 'school_report', 'naplan', 'other_assessment', 'work_sample', 'task_sheet', 'rubric', 'school_plan')); -- the same kinds, plus a school learning plan
select private.retarget_function('private.guard_evidence', -- who may upload it: the same people as school reports,
  'new.kind in (''school_report'', ''naplan'') and', -- old: school reports and NAPLAN results,
  'new.kind in (''school_report'', ''naplan'', ''school_plan'') and'); -- new: and school learning plans
select private.retarget_function('private.guard_evidence', -- and the message:
  'School reports and NAPLAN results are uploaded by a parent', -- old words,
  'School reports, NAPLAN results and school learning plans are uploaded by a parent'); -- new words
