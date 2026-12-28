-- Summary: "Download your information" with tick boxes (Carla, 28 Dec 2026).
--
-- Families and students tick which parts of their information they want
-- (for example session summaries, work they uploaded, documents tutors
-- uploaded, feedback they gave, the study plan) and which people it is
-- about (themselves, and each child they look after). This adds one
-- database function, my_chosen_data_export, that gathers only those parts.
--
-- It runs with the signed-in person's own rights (not security definer), so
-- every table's access rules still apply: a student never sees a sibling,
-- and only bill payers see billing. Any table not named below falls into
-- "Everything else", so new modules are never left out of a full download.
--
-- The older my_data_export() is left as it is, because older update files
-- and tests use it.

-- ---------------------------------------------------------------------------
-- 1. Which part each table belongs to
-- ---------------------------------------------------------------------------
-- A small fixed list: table name, the part it belongs to, and (for tables
-- split across two parts) which rows go to that part. Written into a
-- function (not a table), so nobody can change it from the app and reading
-- it costs nothing.
create or replace function private.export_part_rules() -- The list of which table goes to which part.
returns table (table_name text, part text, row_rule text) -- Hands back: table name, part, and which rows ("true" means all of them).
language sql immutable -- Always the same answer, so the database can keep it.
set search_path = '' -- Names everything in full.
as $$ -- (start of the list)
select * from (values -- The list:
  -- Profile and account details.
  ('accounts', 'profile', 'true'), -- the person's account,
  ('account_private', 'profile', 'true'), -- their private contact details,
  ('parent_profiles', 'profile', 'true'), -- their family profile,
  ('families', 'profile', 'true'), -- their family,
  ('students', 'profile', 'true'), -- the learners,
  ('parent_student_links', 'profile', 'true'), -- who looks after which learner,
  ('student_subjects', 'profile', 'true'), -- the learners' subjects,
  ('student_places', 'profile', 'true'), -- where and when learners can meet,
  ('student_frameworks', 'profile', 'true'), -- which curriculum each learner follows,
  ('family_notes', 'profile', 'true'), -- notes the family wrote about the learner,
  ('consent_records', 'profile', 'true'), -- agreements given,
  ('notice_settings', 'profile', 'true'), -- notification choices,
  ('privacy_requests', 'profile', 'true'), -- privacy requests made,
  ('quote_permissions', 'profile', 'true'), -- the choice about being quoted,
  -- Sessions and bookings.
  ('sessions', 'sessions', 'true'), -- sessions,
  ('bookings', 'sessions', 'true'), -- bookings,
  ('enrolments', 'sessions', 'true'), -- enrolments,
  ('tutor_assignments', 'sessions', 'true'), -- which tutor works with which learner,
  ('waitlist', 'sessions', 'true'), -- waiting list places,
  ('away_dates', 'sessions', 'true'), -- days away,
  ('session_requests', 'sessions', 'true'), -- session requests,
  ('session_move_offers', 'sessions', 'true'), -- offers to move a session,
  ('session_makeup_offers', 'sessions', 'true'), -- make-up session offers,
  ('change_cancelled_sessions', 'sessions', 'true'), -- sessions cancelled while a change waited,
  ('tutor_changes', 'sessions', 'true'), -- tutor changes,
  ('tutor_change_offers', 'sessions', 'true'), -- tutor change offers,
  ('term_renewals', 'sessions', 'true'), -- term renewals,
  ('student_own_terms', 'sessions', 'true'), -- the learner's own term dates,
  ('student_term_ends', 'sessions', 'true'), -- when the learner's bookings end,
  ('student_study_periods', 'sessions', 'true'), -- the learner's school calendar,
  -- Session summaries, plans and term reviews.
  ('session_notes', 'summaries', 'true'), -- session summaries,
  ('session_plans', 'summaries', 'true'), -- plans for the next session,
  ('term_reviews', 'summaries', 'true'), -- term reviews,
  ('term_review_offers', 'summaries', 'true'), -- term review offers,
  ('progress_notices', 'summaries', 'true'), -- progress notices sent,
  ('student_reflections', 'summaries', 'written_by is distinct from (select auth.uid())'), -- reflections written by someone else (the person's own go to "feedback"),
  -- Work and reports the family or student uploaded.
  ('learning_evidence', 'own_uploads', 'uploaded_by_role in (''student'', ''parent'')'), -- uploads by a student or family member,
  -- Documents tutors uploaded.
  ('learning_evidence', 'tutor_uploads', 'uploaded_by_role is distinct from ''student'' and uploaded_by_role is distinct from ''parent'''), -- uploads by a tutor,
  ('session_note_files', 'tutor_uploads', 'true'), -- files tutors added to session summaries,
  -- Feedback the person gave.
  ('match_check_ins', 'feedback', 'respondent_id = (select auth.uid())'), -- check-in answers they gave,
  ('student_reflections', 'feedback', 'written_by = (select auth.uid())'), -- reflections they wrote,
  -- Study plan and goals.
  ('year_plans', 'study_plan', 'true'), -- year plans,
  ('year_plan_terms', 'study_plan', 'true'), -- the term-by-term focus,
  ('year_plan_versions', 'study_plan', 'true'), -- earlier versions of the plan,
  ('learning_goals', 'study_plan', 'true'), -- learning goals,
  ('roadmap_targets', 'study_plan', 'true'), -- roadmap targets,
  ('roadmap_steps', 'study_plan', 'true'), -- roadmap steps,
  ('student_skill_levels', 'study_plan', 'true'), -- skill levels,
  ('senior_subjects', 'study_plan', 'true'), -- senior (SACE) subjects,
  -- Messages with CLG.
  ('help_chats', 'messages', 'true'), -- help chats,
  ('help_messages', 'messages', 'true'), -- help chat messages,
  -- Bills and payments (the database only shows these to bill payers).
  ('billing_accounts', 'billing', 'true'), -- the billing account,
  ('billing_payers', 'billing', 'true'), -- who pays,
  ('billing_invoices', 'billing', 'true'), -- invoices,
  ('billing_invoice_lines', 'billing', 'true'), -- invoice lines,
  ('billing_invoice_shares', 'billing', 'true'), -- each payer's share,
  ('billing_payments', 'billing', 'true'), -- payments,
  ('billing_credits', 'billing', 'true'), -- credits,
  ('billing_family_rates', 'billing', 'true'), -- the family's rates,
  ('billing_payment_reminders', 'billing', 'true'), -- payment reminders,
  ('billing_term_followups', 'billing', 'true'), -- term payment follow-ups,
  ('billing_booking_deposits', 'billing', 'true'), -- booking deposits,
  ('billing_cancel_waivers', 'billing', 'true'), -- late-cancel waivers,
  ('billing_shop_orders', 'billing', 'true'), -- add-on orders,
  ('ssp_enrolments', 'billing', 'true'), -- Student Success Program places,
  ('ssp_invoices', 'billing', 'true') -- Student Success Program invoices.
) v (table_name, part, row_rule); -- (names for the three columns)
$$; -- (end of the list)

revoke all on function private.export_part_rules() from public, anon; -- Not for people who are not signed in.
grant execute on function private.export_part_rules() to authenticated; -- Signed-in people's downloads read it.

-- ---------------------------------------------------------------------------
-- 2. The chosen download
-- ---------------------------------------------------------------------------
-- p_parts: the parts ticked. Allowed: profile, sessions, summaries,
--   own_uploads, tutor_uploads, feedback, study_plan, messages, billing,
--   other ("Everything else"). Empty or null means every part.
-- p_people: who it is about. The person's own account id means "me" (their
--   own account, and their own learner profile if they have one); a child's
--   learner id means that child. Empty or null means everyone they look after.
-- Hands back { about, made_at, account_id, parts: { part: { table: [rows] } }, not_included }.
create or replace function public.my_chosen_data_export(p_parts text[] default null, p_people uuid[] default null) -- The function, with both choices optional.
returns jsonb language plpgsql stable -- Hands back one block of data and changes nothing.
set search_path = '' -- Names every table in full, so nothing can be swapped in.
as $$ -- (start of the steps)
declare -- The working values:
  v_me uuid := (select auth.uid()); -- who is signed in,
  v_all_parts text[] := array['profile', 'sessions', 'summaries', 'own_uploads', 'tutor_uploads', 'feedback', 'study_plan', 'messages', 'billing', 'other']; -- every part,
  v_parts text[]; -- the parts chosen,
  v_include_me boolean; -- whether "me" is chosen,
  v_students uuid[]; -- the learners chosen,
  v_families uuid[]; -- those learners' families,
  v_out jsonb := '{}'; -- the result, by part,
  v_skipped text[] := '{}'; -- tables the person may not read,
  t record; -- each table in turn,
  m record; -- each part a table goes to,
  v_cols text; -- the columns the person may read,
  v_where text; -- which rows are about the chosen people,
  v_rows jsonb; -- the rows found.
begin -- Starts the steps.
  if v_me is null then -- Nobody signed in:
    raise exception 'Please sign in first' using errcode = '42501'; -- plain message.
  end if; -- (end of that check)

  -- The parts chosen (only known ones; none means all).
  select coalesce(array_agg(p), '{}') into v_parts -- Keeps only the known part names:
  from unnest(coalesce(p_parts, '{}')) p where p = any (v_all_parts); -- (from those asked for)
  if cardinality(v_parts) = 0 then -- None chosen:
    v_parts := v_all_parts; -- means every part.
  end if; -- (end of that)

  -- Whether "me" is chosen (no choice means everyone, so yes).
  v_include_me := p_people is null or cardinality(p_people) = 0 or v_me = any (p_people); -- True if "me" is wanted.

  -- The learners chosen: their own learner profile (when "me" is chosen)
  -- and the children they look after (when chosen), never anyone else's.
  select coalesce(array_agg(distinct s.id), '{}'), -- the learner ids,
         coalesce(array_agg(distinct s.family_id) filter (where s.family_id is not null), '{}') -- and their families,
  into v_students, v_families -- (kept for below)
  from public.students s -- from the learners
  where ((s.account_id = v_me and v_include_me) -- that are the person themselves (if "me" is chosen),
     or exists (select 1 from public.parent_student_links l where l.parent_id = v_me and l.student_id = s.id)) -- or a child they look after,
    and (p_people is null or cardinality(p_people) = 0 or s.id = any (p_people) or (s.account_id = v_me and v_include_me)); -- and only those chosen.

  -- Goes through every table the app has.
  for t in -- For each table:
    select c.oid, c.relname, -- its id and name,
           array_agg(a.attname::text) filter (where a.attname in -- the columns that point at the person themselves,
             ('account_id', 'parent_id', 'tutor_id', 'payer_id', 'bill_payer_id', 'requested_by')) as self_cols, -- (these names)
           bool_or(a.attname = 'student_id') as has_student, -- whether it has a learner column,
           bool_or(a.attname = 'family_id') as has_family -- and whether it has a family column.
    from pg_catalog.pg_class c -- (from the list of tables)
    join pg_catalog.pg_namespace n on n.oid = c.relnamespace -- (with their area)
    join pg_catalog.pg_attribute a on a.attrelid = c.oid and a.attnum > 0 and not a.attisdropped -- (and their columns)
    where n.nspname = 'public' and c.relkind in ('r', 'p') -- only the app's own tables,
      and c.relname not in ('audit_log', 'privacy_incidents', 'retention_log') -- never the records CLG keeps about its own work,
    group by c.oid, c.relname -- one line per table,
    order by c.relname -- in name order.
  loop -- (start of each table)
    -- Which rows are about the chosen people.
    v_where := case t.relname -- A few tables are found by their own id:
      when 'accounts' then case when v_include_me then format('id = %L', v_me) end -- their own account (if "me" is chosen),
      when 'students' then format('id = any (%L::uuid[])', v_students) -- the chosen learners,
      when 'families' then format('id = any (%L::uuid[])', v_families) -- their families,
      when 'feedback' then null -- feedback forms are read below through my_feedback() (it hides staff notes),
      else null end; -- others are worked out below.
    if v_where is null and t.relname not in ('accounts', 'feedback') then -- Every other table:
      select string_agg(x, ' or ') into v_where from ( -- rows matching any of:
        select case when t.has_student -- a column pointing at the person, which (if the table is about a learner)
                    then format('(%I = %L and (student_id is null or student_id = any (%L::uuid[])))', col, v_me, v_students) -- must also be about a chosen learner,
                    else format('%I = %L', col, v_me) end as x -- or otherwise just points at them,
        from unnest(coalesce(t.self_cols, '{}')) col where v_include_me -- (only when "me" is chosen)
        union all -- or
        select format('student_id = any (%L::uuid[])', v_students) where t.has_student -- about a chosen learner,
        union all -- or
        select case when t.has_student -- about their family as a whole (never a sibling who is not chosen):
                    then format('(student_id is null and family_id = any (%L::uuid[]))', v_families) -- (rows not about one learner)
                    else format('family_id = any (%L::uuid[])', v_families) end -- (or any family row)
        where t.has_family -- (only for tables with a family column)
      ) w; -- (end of the list)
    end if; -- (end of that)
    continue when v_where is null; -- Not about anyone chosen: skips the table.

    -- Only the columns this person may read (some tables hide some columns).
    select string_agg(format('%I', a.attname), ', ' order by a.attnum) into v_cols -- The readable columns, in order:
    from pg_catalog.pg_attribute a -- (from the table's columns)
    where a.attrelid = t.oid and a.attnum > 0 and not a.attisdropped -- (real columns of this table)
      and pg_catalog.has_column_privilege(t.oid, a.attnum, 'SELECT'); -- that the person may read.
    continue when v_cols is null; -- None readable: skips the table.

    -- Each part this table goes to (tables not in the list go to "other").
    for m in -- For each part:
      select e.part, e.row_rule from private.export_part_rules() e where e.table_name = t.relname -- the parts listed for this table,
      union all -- or, if it is not listed,
      select 'other', 'true' where not exists (select 1 from private.export_part_rules() e where e.table_name = t.relname) -- "Everything else".
    loop -- (start of each part)
      continue when not (m.part = any (v_parts)); -- Part not chosen: skips it.
      begin -- Reads the rows (a table the person may not read is noted, not an error):
        execute format('select coalesce(jsonb_agg(to_jsonb(r)), ''[]'') from (select %s from public.%I where (%s) and (%s)) r', -- every matching row as data,
                       v_cols, t.relname, v_where, m.row_rule) -- (the columns, table, people and part rule)
          into v_rows; -- (kept here)
        if jsonb_array_length(v_rows) > 0 then -- Some rows found:
          v_out := jsonb_set(v_out, array[m.part], coalesce(v_out -> m.part, '{}') || jsonb_build_object(t.relname, v_rows)); -- adds them under their part.
        end if; -- (end of that)
      exception when insufficient_privilege then -- Not allowed to read this table:
        v_skipped := v_skipped || t.relname::text; -- notes it.
      end; -- (end of the read)
    end loop; -- (end of each part)
  end loop; -- (end of each table)

  -- Feedback forms the person gave, read the same way as their Feedback page
  -- (their own words and CLG's status, never staff notes).
  if 'feedback' = any (v_parts) and v_include_me then -- When "Feedback you gave" and "me" are chosen:
    select coalesce(jsonb_agg(to_jsonb(f)), '[]') into v_rows from public.my_feedback() f; -- reads their feedback forms.
    if jsonb_array_length(v_rows) > 0 then -- If there are any,
      v_out := jsonb_set(v_out, '{feedback}', coalesce(v_out -> 'feedback', '{}') || jsonb_build_object('feedback', v_rows)); -- adds them.
    end if; -- (end of that)
  end if; -- (end of the feedback forms)

  -- Birth dates of the chosen learners, read through the check that hides them from everyone else.
  if 'profile' = any (v_parts) then -- When the profile part is chosen:
    select coalesce(jsonb_agg(to_jsonb(b)), '[]') into v_rows -- reads the birth dates,
    from public.student_birth_dates() b where b.student_id = any (v_students); -- for the chosen learners only.
    if jsonb_array_length(v_rows) > 0 then -- If there are any,
      v_out := jsonb_set(v_out, '{profile}', coalesce(v_out -> 'profile', '{}') || jsonb_build_object('student_birth_dates', v_rows)); -- adds them.
    end if; -- (end of that)
  end if; -- (end of the birth dates)

  return jsonb_build_object( -- Hands back:
    'about', 'The parts of your CLG information you chose to download, as the app lets you see them. ' -- what this is,
             || 'Staff notes and anything else not shown here can be asked for through a privacy request.', -- and how to ask for more,
    'made_at', now(), -- when it was made,
    'account_id', v_me, -- whose it is,
    'parts_chosen', to_jsonb(v_parts), -- the parts chosen,
    'parts', v_out, -- the information, by part,
    'not_included', to_jsonb(v_skipped) -- and tables left out.
  ); -- (end of the result)
end; -- End of the steps.
$$; -- (end of the function)

revoke all on function public.my_chosen_data_export(text[], uuid[]) from public, anon; -- Not for people who are not signed in.
grant execute on function public.my_chosen_data_export(text[], uuid[]) to authenticated; -- Signed-in people can use it.
