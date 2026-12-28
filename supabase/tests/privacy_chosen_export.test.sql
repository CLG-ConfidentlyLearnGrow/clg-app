-- Summary: tests "Download your information" with tick boxes (Carla, 28 Dec
-- 2026). A family ticks which parts they want and which people it is
-- about. Checks that each part holds only what it should (work the family
-- uploaded apart from documents tutors uploaded, feedback the person gave
-- apart from feedback by others), that leaving a child unticked leaves out
-- everything about that child, that another family gets nothing, and that
-- a student's own login never gets a sibling's information.
-- Reuses tutor T1 (...11) from access_rules.test.sql.
-- Adds parent Gina (...e5) with children Gus and Gwen, Gwen's own login
-- (...e6), and parent Hal (...e7) from another family.

-- Keeps psql quiet so only problems are printed.
\set QUIET on
-- Runs everything in one step that is undone at the end, so later tests start clean.
begin;

-- ---------------------------------------------------------------------------
-- Setting up: two families, one with two children
-- ---------------------------------------------------------------------------
select tests.claims(null); -- Signs out, so no one is signed in.
insert into auth.users (id, email, raw_user_meta_data) values -- Adds the test people:
  ('00000000-0000-0000-0000-0000000000e5', 'gina@example.com', '{"signup_as":"parent","full_name":"Gina Export"}'), -- parent Gina,
  ('00000000-0000-0000-0000-0000000000e7', 'hal@example.com', '{"signup_as":"parent","full_name":"Hal Other"}'); -- and parent Hal (another family).

select tests.claims('00000000-0000-0000-0000-0000000000e5'); -- Signs in as Gina.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select public.add_my_child('Gus Export', (current_date - interval '10 years')::date, 'SA', 'Year 5', 'Hill PS', '[{"subject": "English"}]') as gus \gset
reset role; -- Goes back to the all-powerful test user (access rules off).

-- Gwen (17) signs up with her own login, then joins Gina's family.
insert into auth.users (id, email, raw_user_meta_data) values -- Gwen signs up as a learner:
  ('00000000-0000-0000-0000-0000000000e6', 'gwen@example.com', -- (account ...e6)
   json_build_object('signup_as', 'learner', 'full_name', 'Gwen Export', 'date_of_birth', (current_date - interval '17 years')::date, -- aged 17,
                     'state', 'SA', 'year_level', 'Year 11', 'school', 'Hill HS')); -- (state, year level and school).
select id as gwen from public.students where account_id = '00000000-0000-0000-0000-0000000000e6' \gset

-- Test records, added with the database's own checks paused so the test
-- can say exactly who uploaded or wrote each one.
set session_replication_role = replica; -- Pauses triggers (test set-up only).
update public.students set family_id = (select family_id from public.students where id = :'gus') where id = :'gwen'; -- puts Gwen in Gus's family,
insert into public.parent_student_links (parent_id, student_id, can_manage) values ('00000000-0000-0000-0000-0000000000e5', :'gwen', true); -- and links her to Gina.
insert into storage.objects (bucket_id, name) values -- Three files in storage:
  ('learning-evidence', :'gus' || '/11111111-1111-1111-1111-111111111111.pdf'), -- Gus's school report,
  ('learning-evidence', :'gus' || '/22222222-2222-2222-2222-222222222222.pdf'), -- a tutor's marked work for Gus,
  ('learning-evidence', :'gwen' || '/33333333-3333-3333-3333-333333333333.pdf'); -- Gwen's school report.
insert into public.learning_evidence (student_id, kind, title, file_path, file_type, uploaded_by, uploaded_by_role) values -- Their records:
  (:'gus', 'school_report', 'Gus report', :'gus' || '/11111111-1111-1111-1111-111111111111.pdf', 'application/pdf', '00000000-0000-0000-0000-0000000000e5', 'parent'), -- uploaded by Gina,
  (:'gus', 'graded_work', 'Gus marked work', :'gus' || '/22222222-2222-2222-2222-222222222222.pdf', 'application/pdf', '00000000-0000-0000-0000-000000000011', 'tutor'), -- uploaded by the tutor,
  (:'gwen', 'school_report', 'Gwen report', :'gwen' || '/33333333-3333-3333-3333-333333333333.pdf', 'application/pdf', '00000000-0000-0000-0000-0000000000e6', 'student'); -- uploaded by Gwen.
insert into public.session_notes (id, student_id, tutor_id, session_date, minutes, attendance, went_well, next_step) values -- A session summary for each child:
  ('00000000-0000-0000-0000-00000000ee01', :'gus', '00000000-0000-0000-0000-000000000011', current_date, 60, 'attended', 'Gus summary', 'Next'), -- Gus,
  ('00000000-0000-0000-0000-00000000ee02', :'gwen', '00000000-0000-0000-0000-000000000011', current_date, 60, 'attended', 'Gwen summary', 'Next'); -- Gwen.
insert into public.student_reflections (note_id, student_id, confidence, what_was_hard, written_by) values -- Reflections:
  ('00000000-0000-0000-0000-00000000ee01', :'gus', 3, 'Gina wrote this', '00000000-0000-0000-0000-0000000000e5'), -- one Gina wrote for Gus,
  ('00000000-0000-0000-0000-00000000ee02', :'gwen', 4, 'Gwen wrote this', '00000000-0000-0000-0000-0000000000e6'); -- one Gwen wrote herself.
insert into public.feedback (given_by, given_by_name, area_id, kind, comment) values -- Feedback forms:
  ('00000000-0000-0000-0000-0000000000e5', 'Gina Export', 'app_other', 'idea', 'Gina feedback'), -- one from Gina,
  ('00000000-0000-0000-0000-0000000000e7', 'Hal Other', 'app_other', 'idea', 'Hal feedback'); -- one from Hal.
set session_replication_role = origin; -- Turns triggers back on.

-- ---------------------------------------------------------------------------
-- Gina ticks parts and people
-- ---------------------------------------------------------------------------
select tests.claims('00000000-0000-0000-0000-0000000000e5'); -- Signs in as Gina.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.

-- Only "Work and reports you uploaded": her own upload, nothing else.
select public.my_chosen_data_export(array['own_uploads'], null) as d \gset
select tests.eq((select count(*) from jsonb_object_keys((:'d'::jsonb) -> 'parts')), 1, 'only the ticked part comes back'); -- Checks: one part only.
select tests.eq(jsonb_array_length((:'d'::jsonb) #> '{parts,own_uploads,learning_evidence}'), 2, 'family uploads for both children'); -- Checks: Gina's and Gwen's uploads.
select tests.eq(position('Gus marked work' in :'d'), 0, 'tutor upload is not in the family uploads part'); -- Checks: no tutor upload.

-- Only "Documents tutors uploaded": the tutor's upload, not the family's.
select public.my_chosen_data_export(array['tutor_uploads'], null) as d \gset
select tests.eq(jsonb_array_length((:'d'::jsonb) #> '{parts,tutor_uploads,learning_evidence}'), 1, 'tutor uploads part has the tutor''s upload'); -- Checks: one tutor upload.
select tests.eq(position('Gus report' in :'d'), 0, 'family upload is not in the tutor uploads part'); -- Checks: no family upload.

-- Only "Feedback you gave": her own feedback and reflection, never Hal's or Gwen's.
select public.my_chosen_data_export(array['feedback'], null) as d \gset
select tests.eq(jsonb_array_length((:'d'::jsonb) #> '{parts,feedback,feedback}'), 1, 'own feedback form included'); -- Checks: Gina's feedback.
select tests.eq(jsonb_array_length((:'d'::jsonb) #> '{parts,feedback,student_reflections}'), 1, 'reflection she wrote included'); -- Checks: Gina's reflection.
select tests.eq(position('Hal feedback' in :'d') + position('Gwen wrote this' in :'d'), 0, 'feedback by others left out'); -- Checks: nothing by others.

-- Summaries: reflections someone else wrote go with the summaries.
select public.my_chosen_data_export(array['summaries'], null) as d \gset
select tests.eq(jsonb_array_length((:'d'::jsonb) #> '{parts,summaries,session_notes}'), 2, 'summaries for both children'); -- Checks: both summaries.
select tests.eq((position('Gwen wrote this' in :'d') > 0)::int, 1, 'reflection by the student is with the summaries'); -- Checks: Gwen's reflection is there.
select tests.eq(position('Gina wrote this' in :'d'), 0, 'her own reflection is not repeated'); -- Checks: no double-up.

-- Only Gus ticked: nothing about Gwen in any part.
select public.my_chosen_data_export(null, array[:'gus']::uuid[]) as d \gset
select tests.eq(position(:'gwen' in :'d') + position('Gwen' in :'d'), 0, 'unticked child is left out of every part'); -- Checks: no Gwen.
select tests.eq((position('Gus summary' in :'d') > 0)::int, 1, 'ticked child is included'); -- Checks: Gus is there.
select tests.eq((((:'d'::jsonb) #> '{parts,profile,accounts}') is null)::int, 1, 'her own account is left out when "me" is not ticked'); -- Checks: no account.

-- Nothing ticked: every part, everyone (the same as a full download).
select public.my_chosen_data_export() as d \gset
select tests.eq(jsonb_array_length((:'d'::jsonb) #> '{parts,profile,students}'), 2, 'full download has both children'); -- Checks: both children.
select tests.eq(jsonb_array_length((:'d'::jsonb) #> '{parts,profile,student_birth_dates}'), 2, 'full download has their birth dates'); -- Checks: birth dates.
select tests.eq(jsonb_array_length((:'d'::jsonb) #> '{parts,profile,accounts}'), 1, 'full download has her own account'); -- Checks: own account.

-- Someone else's child named as a person: ignored, never shown.
reset role; -- Goes back to the test user, to change who is signed in.
select tests.claims('00000000-0000-0000-0000-0000000000e7'); -- Signs in as Hal.
set role authenticated; -- Acts as a signed-in user.
select public.my_chosen_data_export(null, array[:'gus']::uuid[]) as d \gset
select tests.eq(position(:'gus' in :'d') + position('Gus' in :'d') + position('Gina' in :'d'), 0, 'another family gets nothing by naming a child'); -- Checks: Hal sees nothing of Gina's family.
select public.my_chosen_data_export(array['feedback'], null) as d \gset
select tests.eq(position('Gina feedback' in :'d'), 0, 'another family''s feedback is never included'); -- Checks: only Hal's own feedback.

-- Gwen's own login: her own information, never her brother's.
reset role; -- Goes back to the test user, to change who is signed in.
select tests.claims('00000000-0000-0000-0000-0000000000e6', 'aal2'); -- Signs in as Gwen (with two-step sign-in, the most access she could have).
set role authenticated; -- Acts as a signed-in user.
select public.my_chosen_data_export() as d \gset
select tests.eq(position(:'gus' in :'d') + position('Gus' in :'d'), 0, 'a student''s download leaves out a sibling'); -- Checks: no Gus.
select tests.eq((position('Gwen summary' in :'d') > 0)::int, 1, 'a student''s download has their own summaries'); -- Checks: Gwen's own summary.
select public.my_chosen_data_export(null, array[:'gus']::uuid[]) as d \gset
select tests.eq(position(:'gus' in :'d') + position('Gus' in :'d'), 0, 'a student cannot name a sibling to get their information'); -- Checks: still no Gus.
reset role; -- Goes back to the all-powerful test user (access rules off).

-- Signed out: refused.
select tests.claims(null); -- Signs out.
set role authenticated; -- Acts as a signed-in user with no one signed in.
select tests.fails($$select public.my_chosen_data_export()$$, 'signed-out chosen download'); -- Checks this is refused.
reset role; -- Goes back to the test user.

-- An unknown part name is ignored (treated as nothing ticked), never an error.
select tests.claims('00000000-0000-0000-0000-0000000000e7'); -- Signs in as Hal.
set role authenticated; -- Acts as a signed-in user.
select tests.eq((select jsonb_array_length(public.my_chosen_data_export(array['not_a_part']) -> 'parts_chosen')), 10, 'unknown part means every part'); -- Checks: all ten parts.
reset role; -- Goes back to the all-powerful test user.
-- Undoes everything this test added.
rollback;
-- Says the test passed.
\echo '  chosen data download: all checks passed'
