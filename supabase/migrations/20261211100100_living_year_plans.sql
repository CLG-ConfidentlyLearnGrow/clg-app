-- Summary: Progress (module: progress): the living yearly study plan
-- (Carla's notes, 3 Dec 2026, "Store yearly and weekly study plans"; Carla
-- chose "Living plan written in the app" on 11 Dec 2026, because the plan
-- is adjusted throughout the year). See docs/features/yearly-study-plans.md.
--
-- Weekly plans already exist: the tutor writes the plan for the next session
-- with every session summary. This adds the plan for the whole year:
--   * year_plans: one plan for each student and calendar year, with a short
--     overview of the year.
--   * year_plan_terms: what each term (1 to 4) focuses on: topics and skills.
--   * year_plan_term_targets: goals and assessments already on the student's
--     roadmap, linked to the term they belong to.
--   * year_plan_versions: a dated copy of the whole plan every time it is
--     saved, with who changed it and an optional note on what changed, so
--     the family and CLG can look back at earlier versions.
--   * public.save_year_plan: the only way to write a plan. The student's
--     current tutor (with the study plan training finished) or an admin can
--     save it, and only while the student has the study plans add-on (free
--     for everyone for now). The family (and a student who manages their
--     own account) is told each time it changes.
--   * Everyone who can see the student can read the plan and its versions.
--   * The concerning-words check reads the overview, the term focus and the
--     change note.
--
-- Access rules wrap private.is_admin() in (select ...), so the database
-- works it out once per query, not once per row.
-- Progress reads roadmap goals and assessments (its own) and tutor
-- assignments (shared core), and writes only its own tables.
--
-- Safe to run more than once. Run after 20261123300100_training_goals_study_plans.sql.

-- ---------------------------------------------------------------------------
-- 1. Tables
-- ---------------------------------------------------------------------------
-- One plan for each student and year.
create table if not exists public.year_plans ( -- the yearly plans table:
  id uuid primary key default gen_random_uuid(), -- the plan's own id
  student_id uuid not null references public.students (id) on delete cascade, -- the student (goes with the student under automatic deletion)
  plan_year int not null check (plan_year between 2026 and 2100), -- the calendar year it covers
  overview text not null default '' check (char_length(overview) <= 1500), -- a short overview of the year (aims, subjects, big dates)
  version int not null default 1 check (version >= 1), -- how many times it has been saved (the newest version number)
  updated_by uuid references public.accounts (id) on delete set null, -- who saved it last
  updated_at timestamptz not null default now(), -- when it was saved last
  created_at timestamptz not null default now(), -- when it was first saved
  unique (student_id, plan_year) -- one plan for each student and year
); -- end of the table
create index if not exists year_plans_updated_by on public.year_plans (updated_by); -- keeps account deletions fast

-- What each term focuses on.
create table if not exists public.year_plan_terms ( -- the terms table:
  plan_id uuid not null references public.year_plans (id) on delete cascade, -- the plan (goes with the plan)
  student_id uuid not null references public.students (id) on delete cascade, -- the plan's student (kept here so access rules and the concerning-words check are quick)
  term smallint not null check (term between 1 and 4), -- the term, 1 to 4
  focus text not null default '' check (char_length(focus) <= 1500), -- topics and skills for the term
  primary key (plan_id, term) -- each term once per plan
); -- end of the table

-- Roadmap goals and assessments linked to a term of the plan.
create table if not exists public.year_plan_term_targets ( -- the linked goals and assessments table:
  plan_id uuid not null references public.year_plans (id) on delete cascade, -- the plan (goes with the plan)
  student_id uuid not null references public.students (id) on delete cascade, -- the plan's student (kept here so access rules are quick)
  term smallint not null check (term between 1 and 4), -- the term it belongs to
  target_id uuid not null references public.roadmap_targets (id) on delete cascade, -- the roadmap goal or assessment (the link goes if it is deleted)
  primary key (plan_id, term, target_id) -- each goal or assessment once per term
); -- end of the table
create index if not exists year_plan_term_targets_target on public.year_plan_term_targets (target_id); -- keeps roadmap deletions fast
create index if not exists year_plan_term_targets_student on public.year_plan_term_targets (student_id); -- keeps student deletions fast

-- A dated copy of the whole plan each time it is saved.
create table if not exists public.year_plan_versions ( -- the versions table:
  id uuid primary key default gen_random_uuid(), -- the version's own id
  plan_id uuid not null references public.year_plans (id) on delete cascade, -- the plan (goes with the plan)
  student_id uuid not null references public.students (id) on delete cascade, -- the plan's student (kept here so access rules and the concerning-words check are quick)
  version int not null check (version >= 1), -- its number (1 is the first)
  content jsonb not null, -- the plan as it was: overview, and each term's focus and linked goals and assessments
  change_note text check (char_length(change_note) <= 300), -- what changed and why (optional)
  changed_by uuid references public.accounts (id) on delete set null, -- who saved it
  changed_at timestamptz not null default now(), -- when
  unique (plan_id, version) -- each number once per plan
); -- end of the table
create index if not exists year_plan_versions_changed_by on public.year_plan_versions (changed_by); -- keeps account deletions fast
create index if not exists year_plan_versions_student on public.year_plan_versions (student_id); -- keeps student deletions fast
create index if not exists year_plan_terms_student on public.year_plan_terms (student_id); -- keeps student deletions fast

-- Access rules on; no direct changes (plans are saved only through
-- public.save_year_plan); nothing for people who are not signed in.
alter table public.year_plans enable row level security; -- plans: access rules on
alter table public.year_plan_terms enable row level security; -- terms: access rules on
alter table public.year_plan_term_targets enable row level security; -- linked goals: access rules on
alter table public.year_plan_versions enable row level security; -- versions: access rules on
revoke all on public.year_plans, public.year_plan_terms, public.year_plan_term_targets, public.year_plan_versions from anon; -- nothing for people not signed in
revoke insert, update, delete, truncate on public.year_plans, public.year_plan_terms, public.year_plan_term_targets, public.year_plan_versions from authenticated; -- no direct changes

-- Every change is logged.
drop trigger if exists audit on public.year_plans; -- removes the old log trigger if the file is run again
create trigger audit after insert or update or delete on public.year_plans -- logs every change to plans
  for each row execute function private.audit_change(); -- using the app's shared change log
drop trigger if exists audit on public.year_plan_terms; -- removes the old log trigger if the file is run again
create trigger audit after insert or update or delete on public.year_plan_terms -- logs every change to terms
  for each row execute function private.audit_change(); -- using the app's shared change log

-- ---------------------------------------------------------------------------
-- 2. Who can read: everyone who can see the student
-- ---------------------------------------------------------------------------
drop policy if exists "see year plans" on public.year_plans; -- removes the old rule if the file is run again
create policy "see year plans" on public.year_plans -- who can read plans:
  for select to authenticated -- for signed-in people reading,
  using ((select private.is_admin()) or private.can_view_student(student_id)); -- admins, or anyone who can see the student
drop policy if exists "see year plan terms" on public.year_plan_terms; -- removes the old rule if the file is run again
create policy "see year plan terms" on public.year_plan_terms -- who can read terms:
  for select to authenticated -- for signed-in people reading,
  using ((select private.is_admin()) or private.can_view_student(student_id)); -- the same people as the plan
drop policy if exists "see year plan targets" on public.year_plan_term_targets; -- removes the old rule if the file is run again
create policy "see year plan targets" on public.year_plan_term_targets -- who can read linked goals:
  for select to authenticated -- for signed-in people reading,
  using ((select private.is_admin()) or private.can_view_student(student_id)); -- the same people as the plan
drop policy if exists "see year plan versions" on public.year_plan_versions; -- removes the old rule if the file is run again
create policy "see year plan versions" on public.year_plan_versions -- who can read versions:
  for select to authenticated -- for signed-in people reading,
  using ((select private.is_admin()) or private.can_view_student(student_id)); -- the same people as the plan

-- ---------------------------------------------------------------------------
-- 3. Families hear when the plan changes (a new kind of progress notice)
-- ---------------------------------------------------------------------------
do $$ -- a one-off block
declare -- working values
  v_def text; -- the current rule
begin -- start
  select pg_get_constraintdef(c.oid) into v_def -- reads the current rule
  from pg_constraint c -- from the list of rules
  where c.conrelid = 'public.progress_notices'::regclass and c.conname = 'progress_notices_kind_check'; -- the kinds rule on progress notices
  if v_def is null then -- no rule found:
    raise exception 'The progress notice kinds rule is missing. Ask for an updated file.'; -- stops, so nothing half-changes
  end if; -- end of the check
  if strpos(v_def, '''year_plan_changed''') > 0 then return; end if; -- already added: nothing to do
  if strpos(v_def, 'ARRAY[') = 0 then -- the rule is in an unexpected shape:
    raise exception 'The progress notice kinds rule has changed shape. Ask for an updated file.'; -- stops
  end if; -- end of the check
  execute 'alter table public.progress_notices drop constraint progress_notices_kind_check'; -- removes the old rule
  execute 'alter table public.progress_notices add constraint progress_notices_kind_check ' -- adds it back
    || replace(v_def, 'ARRAY[', 'ARRAY[''year_plan_changed''::text, '); -- with "year_plan_changed" first in the list
end; -- finish
$$; -- end of the block

-- ---------------------------------------------------------------------------
-- 4. Saving the plan
-- ---------------------------------------------------------------------------
-- Saves the whole plan for a student and year: the overview, and for each
-- term its focus and the roadmap goals and assessments linked to it. p_terms
-- is a list such as [{"term": 1, "focus": "...", "targets": ["<id>", ...]}].
-- Keeps a dated copy as a new version and tells the family. Gives back the
-- plan's id.
create or replace function public.save_year_plan( -- takes:
  p_student uuid, -- the student,
  p_year int, -- the year,
  p_overview text, -- the overview,
  p_terms jsonb, -- each term's focus and linked goals and assessments,
  p_change_note text default null -- what changed (optional)
) -- (end of the inputs)
returns uuid language plpgsql security definer -- gives back the plan's id; checks who is asking below
set search_path = '' -- no hidden schema lookups (safety)
as $$ -- the code
declare -- working values:
  v_admin boolean := private.is_admin(); -- whether an admin is asking
  v_this_year int := extract(year from (now() at time zone 'Australia/Adelaide'))::int; -- this year, in Adelaide
  v_overview text := left(btrim(coalesce(p_overview, '')), 1500); -- the overview, tidied
  v_note text := left(nullif(btrim(coalesce(p_change_note, '')), ''), 300); -- the change note, tidied (or none)
  v_term jsonb; -- one term from the list
  v_n smallint; -- its number
  v_target uuid; -- one linked goal or assessment
  v_plan uuid; -- the plan's id
  v_version int; -- the new version number
  v_first boolean; -- whether this is the first save
  v_name text; -- the student's first name
  v_has_focus boolean := false; -- whether any term has a focus
begin -- start
  if not v_admin and not private.is_tutor_of(p_student) then -- not an admin, and not the student's current tutor:
    raise exception 'Only this student''s tutor or CLG can change the yearly plan' using errcode = '42501'; -- plain message
  end if; -- (end of the check)
  if not private.has_add_on('study_plans', p_student) then -- the student does not have study plans:
    raise exception 'This student does not have study plans with CLG, so the yearly plan cannot be changed' using errcode = '22023'; -- plain message
  end if; -- (end of the check)
  if not v_admin and exists (select 1 from private.training_job_missing(auth.uid(), 'study_plan')) then -- a tutor who has not finished the study plan training:
    raise exception 'Please finish the study plan training before writing a yearly plan: %', -- plain message, naming the modules
      (select string_agg(x.title, ', ') from private.training_job_missing(auth.uid(), 'study_plan') x) using errcode = '22023'; -- (the modules still to do)
  end if; -- (end of the check)
  if p_year is null or p_year not between v_this_year - 1 and v_this_year + 1 then -- not last year, this year or next year:
    raise exception 'Choose last year, this year or next year for the plan' using errcode = '22023'; -- plain message
  end if; -- (end of the check)
  if p_terms is null or jsonb_typeof(p_terms) <> 'array' or jsonb_array_length(p_terms) > 4 then -- not a list of up to 4 terms:
    raise exception 'Something went wrong with the terms. Please reload the page and try again.' using errcode = '22023'; -- plain message
  end if; -- (end of the check)
  for v_term in select * from jsonb_array_elements(p_terms) loop -- checks each term:
    v_n := (v_term ->> 'term')::smallint; -- its number
    if v_n is null or v_n not between 1 and 4 then -- not 1 to 4:
      raise exception 'Each term must be 1, 2, 3 or 4' using errcode = '22023'; -- plain message
    end if; -- (end of the check)
    if char_length(coalesce(v_term ->> 'focus', '')) > 1500 then -- too long:
      raise exception 'Keep each term''s focus under 1500 letters' using errcode = '22023'; -- plain message
    end if; -- (end of the check)
    if char_length(btrim(coalesce(v_term ->> 'focus', ''))) > 0 then v_has_focus := true; end if; -- notes that a term has a focus
    for v_target in select (t #>> '{}')::uuid from jsonb_array_elements(coalesce(v_term -> 'targets', '[]'::jsonb)) t loop -- checks each linked goal or assessment:
      if not exists (select 1 from public.roadmap_targets rt where rt.id = v_target and rt.student_id = p_student) then -- not on this student's roadmap:
        raise exception 'One of those goals or assessments is not on this student''s roadmap' using errcode = '22023'; -- plain message
      end if; -- (end of the check)
    end loop; -- next goal or assessment
  end loop; -- next term
  if char_length(v_overview) < 3 and not v_has_focus then -- nothing written:
    raise exception 'Write an overview of the year or a focus for at least one term' using errcode = '22023'; -- plain message
  end if; -- (end of the check)

  select id into v_plan from public.year_plans where student_id = p_student and plan_year = p_year for update; -- finds the plan (holding it while it changes)
  v_first := v_plan is null; -- no plan yet: this is the first save
  if v_first then -- first save:
    insert into public.year_plans (student_id, plan_year, overview, version, updated_by) -- makes the plan
    values (p_student, p_year, v_overview, 1, auth.uid()) -- version 1
    returning id, version into v_plan, v_version; -- keeps its id and number
  else -- a change:
    update public.year_plans set version = version + 1, updated_by = auth.uid(), updated_at = now() -- counts the version, with who and when
    where id = v_plan -- this plan
    returning version into v_version; -- keeps the new number
    update public.year_plans set overview = v_overview -- saves the overview,
    where id = v_plan and overview is distinct from v_overview; -- only when it changed (so unchanged words are not checked again)
  end if; -- (end of first save or change)

  delete from public.year_plan_terms yt -- removes terms no longer in the list:
  where yt.plan_id = v_plan and yt.term not in (select (t ->> 'term')::smallint from jsonb_array_elements(p_terms) t); -- (any term not sent)
  delete from public.year_plan_term_targets where plan_id = v_plan; -- clears the old links (added again below)
  insert into public.year_plan_terms as yt (plan_id, student_id, term, focus) -- saves each term's focus:
  select distinct on ((t ->> 'term')::smallint) v_plan, p_student, (t ->> 'term')::smallint, left(btrim(coalesce(t ->> 'focus', '')), 1500) -- the term and its focus (once per term),
  from jsonb_array_elements(p_terms) t -- from the list
  on conflict (plan_id, term) do update set focus = excluded.focus -- a term already there gets the new focus,
  where yt.focus is distinct from excluded.focus; -- only when it changed (so unchanged words are not checked again)
  insert into public.year_plan_term_targets (plan_id, student_id, term, target_id) -- saves the links:
  select v_plan, p_student, (t ->> 'term')::smallint, (g #>> '{}')::uuid -- the term and the goal or assessment,
  from jsonb_array_elements(p_terms) t, jsonb_array_elements(coalesce(t -> 'targets', '[]'::jsonb)) g -- from each term's list
  on conflict do nothing; -- each once

  insert into public.year_plan_versions (plan_id, student_id, version, content, change_note, changed_by) -- keeps a dated copy:
  select v_plan, p_student, v_version, jsonb_build_object( -- this version, with:
    'overview', v_overview, -- the overview,
    'terms', coalesce((select jsonb_agg(jsonb_build_object( -- and each term:
      'term', yt.term, -- its number,
      'focus', yt.focus, -- its focus,
      'targets', coalesce((select jsonb_agg(jsonb_build_object('kind', rt.kind, 'title', rt.title, 'due_on', rt.due_on) order by rt.due_on nulls last, rt.title) -- and its goals and assessments as they were named then
                           from public.year_plan_term_targets yl join public.roadmap_targets rt on rt.id = yl.target_id -- (the linked ones)
                           where yl.plan_id = v_plan and yl.term = yt.term), '[]'::jsonb) -- (for this term)
    ) order by yt.term) from public.year_plan_terms yt where yt.plan_id = v_plan), '[]'::jsonb) -- (terms in order)
  ), v_note, auth.uid(); -- the change note and who saved it

  select split_part(btrim(full_name), ' ', 1) into v_name from public.students where id = p_student; -- the student's first name
  insert into public.progress_notices (account_id, student_id, kind, title, body, deliver_at) -- tells the family:
  select f.account_id, p_student, 'year_plan_changed', -- each person who answers for the student,
         left(case when v_first then 'Yearly plan ready: ' else 'Yearly plan updated: ' end || coalesce(v_name, 'your student'), 200), -- titled "ready" or "updated",
         left(format('The %s study plan for %s has been %s. Open the progress page to see it under Yearly study plan.%s', -- what happened and where to look,
           p_year, coalesce(v_name, 'your student'), case when v_first then 'written' else 'updated' end, -- (the year, name and what happened)
           case when v_note is not null then ' What changed: ' || v_note else '' end), 1000), -- (and the change note, if any)
         now() -- sent now (the quiet hours rule holds it overnight)
  from private.term_review_family(p_student) f -- the managing parents, or the student who manages their own account
  where f.account_id is distinct from auth.uid(); -- (not the person who saved it)
  return v_plan; -- gives back the plan's id
end; -- finish
$$; -- end of the function
revoke all on function public.save_year_plan(uuid, int, text, jsonb, text) from public, anon; -- not for people who are not signed in
grant execute on function public.save_year_plan(uuid, int, text, jsonb, text) to authenticated; -- signed-in people (the function checks who)

-- ---------------------------------------------------------------------------
-- 5. The concerning-words check also reads yearly plans
-- ---------------------------------------------------------------------------
do $$ -- a one-off block
begin -- start
  if to_regprocedure('private.scan_watch_words()') is null then return; end if; -- the check is not installed: nothing to do
  drop trigger if exists watch_words_scan on public.year_plans; -- removes the old check if the file is run again
  create trigger watch_words_scan after insert or update of overview on public.year_plans -- after a new plan or a changed overview,
    for each row execute function private.scan_watch_words('overview'); -- checks the overview
  drop trigger if exists watch_words_scan on public.year_plan_terms; -- removes the old check if the file is run again
  create trigger watch_words_scan after insert or update of focus on public.year_plan_terms -- after a new term or a changed focus,
    for each row execute function private.scan_watch_words('focus'); -- checks its focus
  drop trigger if exists watch_words_scan on public.year_plan_versions; -- removes the old check if the file is run again
  create trigger watch_words_scan after insert on public.year_plan_versions -- after each saved version,
    for each row execute function private.scan_watch_words('change_note'); -- checks the change note
end; -- finish
$$; -- end of the block
