-- Summary: six fixes from testing on 2 Jan 2027.
--   1. The database now works in Adelaide time. It ran on UTC time, so
--      "today" in the database (current_date, and any time turned into a
--      date) was still yesterday in Adelaide between midnight and 10:30 am
--      (9:30 am in winter). For example Matching > Gaps and Students waiting
--      showed "-1 days", and check expiry, under-18 checks, booking end
--      dates, renewals and deletion warning dates could be a day out in the
--      morning. CLG is based in South Australia, so the database's clock
--      setting is now Australia/Adelaide. Stored times do not change (they
--      are kept as exact moments); only "today" and dates worked out from a
--      time now follow Adelaide, and summer time is handled automatically.
--   2. Admin > Billing > Family billing showed "No billing plan yet" for
--      every family, because signed-in admins were never allowed to read
--      when and by whom a plan was chosen, so the whole read failed. They
--      can now read those two columns (the table's own rules still decide
--      which families each person sees).
--   3. Matching found no tutor when the tutor and the family wrote the same
--      subject in different ways (for example "Essential Mathematics" and
--      "Mathematics: Essential"), so Matching > Gaps listed a student with
--      no tutor although one teaches it. Subjects are now compared the same
--      tidied way the curriculum matching already uses (private.norm_subject),
--      which also covers every subject tutors have already entered.
--   4. Reports counted a new learner who has not chosen a subject yet (for
--      example a new adult learner) as "Did not go ahead". They now count as
--      still waiting until they choose a subject.
--   5. A make-up session on a public holiday (or in school holidays) was
--      announced as booked but never made: the rule that skips holiday weeks
--      of a weekly booking also silently dropped the agreed make-up. Now that
--      rule only skips the weekly sessions; a make-up at a time the family
--      picked and the tutor confirmed is kept (agreed, as the family terms
--      allow). A make-up at a library that is closed that day is refused with
--      a plain message when the time is offered, and booking now stops with
--      a message instead of reporting a session that was never made.
--   6. Saying no to offered times without a reason asked "why neither time
--      works" even when only one time was offered. It now says "that time"
--      for one time and "none of the times offered" for more.
-- Safe to run more than once.

-- ---------------------------------------------------------------------------
-- 1. Adelaide time for the whole database
-- ---------------------------------------------------------------------------
do $$ -- runs this step once:
begin -- Starts the step.
  execute format('alter database %I set timezone to %L', current_database(), 'Australia/Adelaide'); -- sets this database's clock to Adelaide (for every new connection)
end; -- Ends the step.
$$; -- (end of the step)
set timezone to 'Australia/Adelaide'; -- and uses Adelaide time for the rest of this run too

-- ---------------------------------------------------------------------------
-- 2. Admins can read when a billing plan was chosen
-- ---------------------------------------------------------------------------
grant select (plan_chosen_at, plan_chosen_by) on public.billing_accounts to authenticated; -- lets signed-in people read these two columns (row rules still limit whose)

-- ---------------------------------------------------------------------------
-- 3. Tutor and student subjects compared the same tidied way
-- ---------------------------------------------------------------------------
-- Whether a tutor teaches a subject at a level (used by matching, offers,
-- bookings and tutor changes). Same as before, except the subject names are
-- tidied on both sides before comparing.
create or replace function private.tutor_teaches(p_tutor uuid, p_subject text, p_level text) -- the tutor, the subject and the level asked about,
returns boolean -- yes or no
language sql stable security definer -- reads with full access (it only answers yes or no)
set search_path = '' -- (names are written in full, so nothing can be swapped in)
as $$ -- the steps start here
  select exists ( -- yes when there is
    select 1 from public.tutor_teaching t -- a subject the tutor teaches
    where t.tutor_id = p_tutor -- for this tutor,
      and private.norm_subject(t.subject) = private.norm_subject(p_subject) -- with the same subject once both names are tidied,
      and private.year_level_rank(p_level) -- and the level asked about
          between private.year_level_rank(t.from_level) and private.year_level_rank(t.to_level) -- inside the tutor's range
  ) -- (end of the check)
$$; -- the steps end here

-- The level a student works at in a subject: their working level for that
-- subject if one is set, otherwise their year level. Same as before, except
-- the subject names are tidied on both sides before comparing.
create or replace function private.matching_level(p_student uuid, p_subject text) -- the student and the subject,
returns text -- the level, as text
language sql stable security definer -- reads with full access (it only gives back a level)
set search_path = '' -- (names are written in full, so nothing can be swapped in)
as $$ -- the steps start here
  select coalesce( -- the first of:
    (select ss.working_level from public.student_subjects ss -- the working level
     where ss.student_id = p_student and private.norm_subject(ss.subject) = private.norm_subject(p_subject) -- for this student and subject (names tidied),
       and ss.working_level is not null -- when one is set,
     limit 1), -- (just one)
    (select s.year_level from public.students s where s.id = p_student) -- otherwise the student's year level
  ) -- (end of the choice)
$$; -- the steps end here

-- ---------------------------------------------------------------------------
-- 4. Reports: a learner with no subject yet is still waiting
-- ---------------------------------------------------------------------------
-- Changes one line of the monthly report figures in place: a learner counts
-- as waiting when they have no subject yet, as well as when matching is still
-- finding them a tutor. (A second run finds the old words gone and changes nothing.)
select private.retarget_function( -- changes the report figures function:
  'private.report_figures', -- this function,
  'exists (select 1 from private.matching_rows() r where r.student_id = s.id', -- where it only asked "is matching still finding a tutor",
  'not exists (select 1 from public.student_subjects ss0 where ss0.student_id = s.id) or exists (select 1 from private.matching_rows() r where r.student_id = s.id' -- to also count "no subject chosen yet" as waiting
); -- (end of the change)

-- ---------------------------------------------------------------------------
-- 5. Make-up sessions are never silently dropped
-- ---------------------------------------------------------------------------
-- The public holiday rule: only the weekly sessions of a booking are skipped
-- on a holiday; an agreed make-up (it has makeup_for set) is kept, and a
-- make-up at a closed library is refused with the plain message.
select private.retarget_function( -- changes the public holiday rule:
  'private.skip_public_holiday_session', -- this function,
  'if new.booking_id is not null then -- part of a weekly booking:', -- where any session of a booking at a closed library was skipped,
  'if new.booking_id is not null and new.makeup_for is null then -- part of a weekly booking (an agreed make-up gets the plain message below instead):' -- to skip only the weekly ones
) where pg_catalog.pg_get_functiondef('private.skip_public_holiday_session'::regproc) not like '%new.booking_id is not null and new.makeup_for is null%' -- (only if not changed already, so a second run changes nothing)
; -- (end of the change)
select private.retarget_function( -- changes the public holiday rule again:
  'private.skip_public_holiday_session', -- this function,
  'if new.booking_id is null -- if the session is not part of a booking,', -- where only sessions outside a booking were kept on a holiday,
  'if new.booking_id is null or new.makeup_for is not null -- if the session is not part of a booking, or is a make-up everyone agreed,' -- to keep agreed make-ups too
) where pg_catalog.pg_get_functiondef('private.skip_public_holiday_session'::regproc) not like '%new.booking_id is null or new.makeup_for is not null%' -- (only if not changed already, so a second run changes nothing)
; -- (end of the change)
-- The school holiday rule: the same, only weekly sessions are skipped.
select private.retarget_function( -- changes the school holiday rule:
  'private.skip_holiday_session', -- this function,
  'if new.booking_id is null', -- where only sessions outside a booking were kept in the holidays,
  'if new.booking_id is null or new.makeup_for is not null' -- to keep agreed make-ups too
) where pg_catalog.pg_get_functiondef('private.skip_holiday_session'::regproc) not like '%new.makeup_for is not null%' -- (only if not changed already, so a second run changes nothing)
; -- (end of the change)
-- Booking a make-up stops with a plain message if no session was made, so
-- nobody is told "booked" for a session that does not exist.
select private.retarget_function( -- changes the make-up booking:
  'private.book_makeup', -- this function,
  ') returning id into v_new; -- keeps its id', -- right after the session is added,
  ') returning id into v_new; -- keeps its id
  if v_new is null then -- no session was made (a rule refused it):
    raise exception ''That make-up time could not be booked. Please offer another time.'' using errcode = ''23514''; -- stops with a plain message, so nothing says it was booked
  end if; -- (end of that check)' -- (the check added)
) where pg_catalog.pg_get_functiondef('private.book_makeup'::regproc) not like '%if v_new is null then%' -- (only if not changed already, so a second run changes nothing)
; -- (end of the change)
-- Offering a make-up time: a library closed that day is refused straight away.
select private.retarget_function( -- changes the make-up time checks:
  'private.makeup_time_problem', -- this function,
  '  return null; -- all fine', -- at the end of its checks,
  '  if p_session.delivery = ''library'' and p_session.library_id is not null and private.library_closed_on(p_session.library_id, v_local::date) then -- the library is closed that day:
    return ''The library is closed on '' || trim(to_char(v_local, ''Dy FMDD Mon'')) || ''. Please choose another day, or online.''; -- plain message
  end if; -- (end of that check)
  return null; -- all fine' -- (the check added before "all fine")
) where pg_catalog.pg_get_functiondef('private.makeup_time_problem'::regproc) not like '%The library is closed on%' -- (only if not changed already, so a second run changes nothing)
; -- (end of the change)

-- ---------------------------------------------------------------------------
-- 6. "Neither time" only when there is more than one time
-- ---------------------------------------------------------------------------
-- Answering make-up times (up to three offered). (A second run finds the old words gone and changes nothing.)
select private.retarget_function( -- changes the make-up answer:
  'public.answer_makeup_times', -- this function,
  'raise exception ''Please say why neither time works'' using', -- where the reason request always said "neither time",
  'raise exception ''%'', case when v_o.option_2 is null then ''Please say why that time does not work.'' else ''Please say why none of the times offered works.'' end using' -- to fit one time or several
); -- (end of the change)
-- Answering a session move (one or two times offered).
select private.retarget_function( -- changes the move answer:
  'public.answer_session_move', -- this function,
  'raise exception ''Please say why neither time works.'' using', -- where the reason request always said "neither time",
  'raise exception ''%'', case when v_o.option_2 is null then ''Please say why that time does not work.'' else ''Please say why neither time works.'' end using' -- to fit one time or two
); -- (end of the change)

-- ---------------------------------------------------------------------------
-- 7. Times written "3:01am", the same as the rest of the app
-- ---------------------------------------------------------------------------
-- Some messages the database writes (the child safety concern email, flagged
-- words, training block, take a break and others) wrote times as "3:01 am",
-- while the app writes "3:01am" (test finding, 2 Jan 2027). This finds every
-- function that still uses the spaced format and removes the space. A second
-- run finds none left and changes nothing.
select private.retarget_function( -- changes each function found:
  n.nspname || '.' || p.proname, -- by its full name,
  'FMHH12:MI am', -- the spaced time format,
  'FMHH12:MIam' -- to the app's usual one
) -- (end of the change)
from pg_catalog.pg_proc p -- looking through every function
join pg_catalog.pg_namespace n on n.oid = p.pronamespace -- with its schema,
where n.nspname in ('public', 'private') -- in CLG's own schemas,
  and p.prokind = 'f' -- that is a plain function,
  and pg_catalog.pg_get_functiondef(p.oid) like '%FMHH12:MI am%'; -- and still uses the spaced format.

-- ---------------------------------------------------------------------------
-- 8. One notice when CLG cancels a session for the tutor's away dates
-- ---------------------------------------------------------------------------
-- The family got two notices for the same session: the general "Session
-- cancelled" and CLG's own "Your tutor is away" (test finding, 2 Jan 2027).
-- The away cancel now marks the session for this step only, and the general
-- notice skips the family for that session (the tutor still gets it).
select private.retarget_function( -- changes the away cancel:
  'public.cancel_for_tutor_away', -- this function,
  '  update public.sessions -- cancels the session:', -- just before it cancels the session,
  '  perform pg_catalog.set_config(''clg.own_cancel_notice'', p_session::text, true); -- notes that this step sends the family its own notice (for this step only)
  update public.sessions -- cancels the session:' -- then cancels it as before
) -- (end of the change)
where pg_catalog.pg_get_functiondef('public.cancel_for_tutor_away'::regproc) not like '%clg.own_cancel_notice%'; -- only once, so a second run changes nothing.
-- The general cancel notice: skips the family when the cancel step sends its own.
select private.retarget_function( -- changes the general notice:
  'private.notice_on_cancel', -- this function,
  'where account_id is distinct from new.cancelled_by -- except whoever cancelled', -- where it picks who to tell,
  'where account_id is distinct from new.cancelled_by -- except whoever cancelled,
      and (is_tutor or coalesce(pg_catalog.current_setting(''clg.own_cancel_notice'', true), '''') <> new.id::text) -- and the family when the cancel step sends its own notice' -- skips the family then
) -- (end of the change)
where pg_catalog.pg_get_functiondef('private.notice_on_cancel'::regproc) not like '%clg.own_cancel_notice%'; -- only once, so a second run changes nothing.
-- The reason in brackets no longer ends with ".)." when it already has a full stop.
select private.retarget_function( -- changes the general notice:
  'private.notice_on_cancel', -- this function,
  'coalesce('' ('' || new.cancel_reason || '')'', '''')', -- where the reason sat in brackets as written,
  'coalesce('' ('' || pg_catalog.rtrim(new.cancel_reason, ''.'') || '')'', '''')' -- without its last full stop
); -- (a second run finds the old words gone and changes nothing)

-- ---------------------------------------------------------------------------
-- 9. No "Book again?" for a one-off session
-- ---------------------------------------------------------------------------
-- A single extra session (a booking whose first and last dates are the same)
-- got its own "Book again?" notice and card (test finding, 2 Jan 2027).
-- Only weekly bookings with more than one date are asked about now.
select private.retarget_function( -- changes the renewal questions:
  'private.queue_renewals', -- this function,
  'where b.status = ''confirmed'' -- Only confirmed bookings,', -- where it picks the bookings,
  'where b.status = ''confirmed'' -- Only confirmed bookings,
      and b.last_date > b.first_date -- that are weekly, not a single one-off session,' -- leaving out one-off sessions
) -- (end of the change)
where pg_catalog.pg_get_functiondef('private.queue_renewals'::regproc) not like '%b.last_date > b.first_date%'; -- only once, so a second run changes nothing.

-- ---------------------------------------------------------------------------
-- 10. Menu names in notices, and blocks by adult learners
-- ---------------------------------------------------------------------------
-- The menu is called Sessions, not Schedule (test finding, 2 Jan 2027).
select private.retarget_function('public.block_match', 'Schedule > Blocks', 'Sessions > Blocks'); -- the block notice to CLG,
select private.retarget_function('public.make_session_request', 'Schedule > Requests', 'Sessions > Requests'); -- the session request notice,
select private.retarget_function('public.suggest_library', 'Schedule > Libraries', 'Sessions > Libraries'); -- and the library suggestion notice.
-- An adult learner who blocks a tutor is named as doing it, not "their family".
select private.retarget_function( -- changes the block notice:
  'public.block_match', -- this function,
  'else coalesce(v_student, ''A student'') || ''''''s family has blocked ''', -- where a family block always said "family",
  'else coalesce(v_student, ''A student'') || case when exists (select 1 from public.students s0 where s0.id = p_student and s0.account_id = (select auth.uid())) then '' has blocked '' else ''''''s family has blocked '' end' -- to say the learner did it when they did
); -- (a second run finds the old words gone and changes nothing)

-- ---------------------------------------------------------------------------
-- 11. Adult learners do not need a school
-- ---------------------------------------------------------------------------
-- An adult learner not currently studying was asked for a school, university
-- or TAFE (test finding, 2 Jan 2027). Everyone else still needs one.
select private.retarget_function( -- changes adding your own student profile:
  'public.add_me_as_learner', -- this function,
  'if nullif(trim(p_school), '''') is null then', -- where a school was always needed,
  'if nullif(trim(p_school), '''') is null and p_year_level is distinct from ''Adult learner'' then' -- to leave it out for adult learners
); -- (a second run finds the old words gone and changes nothing)

-- ---------------------------------------------------------------------------
-- 12. Invoices and Student Success Program places work on Supabase again
-- ---------------------------------------------------------------------------
-- Supabase refuses a DELETE or UPDATE with no WHERE when the app calls the
-- database (a safety setting called safeupdate). Building an invoice cleared
-- its working list with "delete from ... ;", so Run billing, the daily
-- billing job and Build an invoice by hand all failed with "DELETE requires a
-- WHERE clause" (test finding, 2 Jan 2027). Saving the Student Success
-- Program places had the same problem with its one settings row. Both now
-- say "where true" (every row, as before), which the setting accepts.
select private.retarget_function( -- changes building an invoice:
  'public.billing_build_invoice', -- this function,
  'delete from pg_temp.billing_new_lines;', -- where it cleared its working list (twice),
  'delete from pg_temp.billing_new_lines where true;' -- to clear it in a way Supabase allows
); -- (a second run finds the old words gone and changes nothing)
select private.retarget_function( -- changes saving the program places:
  'public.ssp_set_places', -- this function,
  'updated_by = auth.uid(), updated_at = now(); -- saves them', -- where it saved the one settings row,
  'updated_by = auth.uid(), updated_at = now() where true; -- saves them (on the one settings row)' -- in a way Supabase allows
); -- (a second run finds the old words gone and changes nothing)

-- ---------------------------------------------------------------------------
-- 13. Finance sees each family's students and parents on the billing page
-- ---------------------------------------------------------------------------
-- Finance admins cannot read student records (only the owner and Operations
-- can), so Family billing showed "Students: none" and an empty Bill payer
-- list, and Save plan cleared the bill payer (test finding, 2 Jan 2027).
-- This helper gives billing admins only what billing needs: each family's
-- student names and their parents' names, nothing else about the child.
create or replace function public.billing_family_people() -- each family's students and their parents, for billing:
returns table (family_id uuid, student_id uuid, student_name text, parent_id uuid, parent_name text) -- family, student, student's name, parent, parent's name
language sql -- a plain query
stable -- reads only
security definer -- reads past the student access rules, with the check below
set search_path = '' -- uses full names only, for safety
as $$ -- the query:
  select s.family_id, s.id, s.full_name, l.parent_id, a.full_name -- the family, student, parent and names,
  from public.students s -- from the students,
  left join public.parent_student_links l on l.student_id = s.id -- with each of their parents (if any),
  left join public.accounts a on a.id = l.parent_id -- and that parent's name,
  where (select private.is_finance_admin()) -- only for the owner, Operations and Finance admins,
    and s.family_id is not null; -- for students in a family.
$$; -- (end of the query)
revoke all on function public.billing_family_people() from public, anon; -- nobody else may call it,
grant execute on function public.billing_family_people() to authenticated; -- signed-in people may (the check above decides what they get).

-- ---------------------------------------------------------------------------
-- 14. Late cancellations are billed even when the invoice is built afterwards
-- ---------------------------------------------------------------------------
-- A session cancelled late (under 24 hr, or under 2 hr) before its invoice
-- was built was left off the invoice, so the family was not charged at all
-- (test finding, 2 Jan 2027). Such a session now goes on the invoice like
-- any other, and the usual cancellation credit (50% or none) then follows
-- on the same billing run. Sessions that get full credit (cancelled more
-- than 24 hr ahead, or by the tutor or CLG) are still left off.
select private.retarget_function( -- changes building an invoice:
  'public.billing_build_invoice', -- this function,
  'and se.status::text in (''scheduled'', ''completed'', ''no_show'') -- that are booked, done or missed', -- where it picked the sessions,
  'and (se.status::text in (''scheduled'', ''completed'', ''no_show'') -- that are booked, done or missed,
         or (se.status::text = ''cancelled'' and private.billing_session_credit_percent(se.id) is distinct from 100)) -- or cancelled without full credit (charged, then credited by the usual rules)' -- to include late cancellations
); -- (a second run finds the old words gone and changes nothing)

-- ---------------------------------------------------------------------------
-- 15. A shared payer must be linked to every child on the invoice
-- ---------------------------------------------------------------------------
-- A family invoice lists every child's sessions (day, time and subject). A
-- parent linked to only some of the children could be added as a shared
-- payer and then saw the other children's sessions (test finding, 2 Jan 2027,
-- privacy). Sharing the payments is now refused unless the person is linked
-- to every child in the family (or is the adult learner themselves).
select private.retarget_function( -- changes sharing the payments:
  'public.billing_set_split', -- this function,
  '  if p_share is null or p_share < 1 or p_share > 99 then', -- just before the share check,
  '  if exists (select 1 from public.students s where s.family_id = p_family and s.account_id is distinct from p_payer -- a child in the family
               and not exists (select 1 from public.parent_student_links l where l.student_id = s.id and l.parent_id = p_payer)) then -- this person is not linked to:
    raise exception ''This person is not linked to every child in the family, so they cannot share the invoice. The invoice lists every child''''s sessions'' using errcode = ''22023''; -- plain message (children''s privacy)
  end if; -- end of the privacy check
  if p_share is null or p_share < 1 or p_share > 99 then' -- then the share check as before
) -- (end of the change)
where pg_catalog.pg_get_functiondef('public.billing_set_split'::regproc) not like '%not linked to every child%'; -- only once, so a second run changes nothing.
-- Any share already saved for someone not linked to every child is removed,
-- so they stop seeing the other children's sessions (the main bill payer
-- keeps paying the whole invoice).
delete from public.billing_payers bp -- removes shared payers
where exists ( -- when the family has a child
  select 1 from public.students s -- (a student in that family)
  where s.family_id = bp.family_id and s.account_id is distinct from bp.account_id -- who is not the payer themselves
    and not exists (select 1 from public.parent_student_links l where l.student_id = s.id and l.parent_id = bp.account_id) -- and is not linked to the payer.
);

-- ---------------------------------------------------------------------------
-- 16. Final check: every change above is really in place
-- ---------------------------------------------------------------------------
-- The changes above replace exact words in the live functions. If a live
-- function was written slightly differently (for example with different
-- line endings), a change could be skipped without any message. This check
-- stops with a plain message naming what is missing, so it cannot go
-- unnoticed (test thread suggestion, 2 Jan 2027).
do $$ -- runs once:
declare -- working values:
  v_missing text := ''; -- the list of anything missing
begin -- start
  if pg_catalog.pg_get_functiondef('public.billing_build_invoice'::regproc) ~* 'delete from pg_temp\.billing_new_lines\s*;' then -- the invoice builder still clears its list with no WHERE:
    v_missing := v_missing || ' billing_build_invoice (clearing its working list);'; -- notes it
  end if; -- end of that check
  if pg_catalog.pg_get_functiondef('public.billing_build_invoice'::regproc) not like '%billing_session_credit_percent(se.id) is distinct from 100%' then -- late cancellations are still left off:
    v_missing := v_missing || ' billing_build_invoice (late cancellations);'; -- notes it
  end if; -- end of that check
  if pg_catalog.pg_get_functiondef('public.ssp_set_places'::regproc) not like '%where true%' then -- program places still saved with no WHERE:
    v_missing := v_missing || ' ssp_set_places;'; -- notes it
  end if; -- end of that check
  if pg_catalog.pg_get_functiondef('public.billing_set_split'::regproc) not like '%not linked to every child%' then -- shared payers not checked:
    v_missing := v_missing || ' billing_set_split;'; -- notes it
  end if; -- end of that check
  if pg_catalog.pg_get_functiondef('private.notice_on_cancel'::regproc) not like '%clg.own_cancel_notice%' then -- the double tutor-away notice:
    v_missing := v_missing || ' notice_on_cancel;'; -- notes it
  end if; -- end of that check
  if pg_catalog.pg_get_functiondef('private.queue_renewals'::regproc) not like '%b.last_date > b.first_date%' then -- one-off sessions still asked Book again:
    v_missing := v_missing || ' queue_renewals;'; -- notes it
  end if; -- end of that check
  if pg_catalog.pg_get_functiondef('private.book_makeup'::regproc) not like '%if v_new is null then%' then -- holiday make-ups:
    v_missing := v_missing || ' book_makeup;'; -- notes it
  end if; -- end of that check
  if v_missing <> '' then -- anything missing:
    raise exception 'Some changes in this file did not apply:% Please send this message to Claude.', v_missing; -- stops with a plain message listing them
  end if; -- end of the check
end; -- finish
$$; -- (end of the final check)
