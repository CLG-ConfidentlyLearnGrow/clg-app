-- Summary: removes Lauren's name from the training lessons, quiz questions
-- and handbook pages (found 2 Jan 2027 in the whole-app test). Lauren no
-- longer works at CLG, and CLG's documents name people by their role, not
-- by name (Carla's notes of 21 Dec 2026 and 27 Dec 2026). Her old jobs in
-- this wording (first contact for sessions, bookings and families, checking
-- term reviews, being told about contact requests) now say "CLG's admin
-- team" or "CLG". Carla can change these words in Training setup and
-- Handbooks at any time.
--
-- Only the exact old sentences are replaced, so any other edits Carla made
-- stay as they are. Running this file twice changes nothing more.
-- (Training and handbook content only.)

-- ---------------------------------------------------------------------------
-- 1. Training lessons.
-- ---------------------------------------------------------------------------
update public.training_lessons -- the training lessons:
set body = replace(replace(replace(body, -- swaps three old sentences:
  'Anything else goes through CLG, starting with Lauren', -- "Boundaries" and "Keeping families informed": the old sentence,
  'Anything else goes through CLG''s admin team'), -- becomes the admin team;
  'Lauren checks every review before the family sees it', -- "Term reviews: what they are": the old sentence,
  'CLG''s admin team checks every review before the family sees it'), -- becomes the admin team;
  'Lauren, CLG''s Student Success Coordinator, is your first point of contact', -- "Where to go when": the old sentence,
  'CLG''s admin team is your first point of contact (send a message in the CLG App)') -- becomes the admin team
where body like '%Lauren%'; -- only lessons that still name her

-- ---------------------------------------------------------------------------
-- 2. Quiz answers (the right answer stays in the same place).
-- ---------------------------------------------------------------------------
update public.training_questions -- the quiz questions:
set options = array_replace(array_replace(array_replace(options, -- swaps three old answers:
  'Only if Lauren agrees', 'Only if CLG agrees'), -- the AI tools question,
  'Lauren, who checks and approves it', 'CLG''s admin team, who check and approve it'), -- who sees the review first,
  'Explain that all contact goes through the CLG App, and let Lauren know', 'Explain that all contact goes through the CLG App, and let CLG know') -- the mobile number question
where options::text like '%Lauren%'; -- only questions that still name her

-- ---------------------------------------------------------------------------
-- 3. Handbook pages.
-- ---------------------------------------------------------------------------
update public.handbook_pages -- the handbook pages:
set body = replace(replace(replace(body, -- swaps three old sentences:
  'Lauren, CLG''s Student Success Coordinator, is your first point of contact (mostly Mondays and Thursdays). Carla can see these contacts and helps when time permits, and Lauren can see Carla''s contacts with tutors, so you never have to repeat yourself.', -- "Who to contact at CLG": the old sentences,
  'CLG''s admin team is your first point of contact (send a message in the CLG App). Carla and the admin team can see each other''s contacts with tutors, so you never have to repeat yourself.'), -- become the admin team;
  'Tell CLG, starting with Lauren.', -- "Running late, sick or cannot make it": the old sentence,
  'Tell CLG''s admin team.'), -- becomes the admin team;
  'Phone CLG (Lauren first, or Carla), who will call the parent.', -- "Something has happened": the old sentence,
  'Phone CLG, who will call the parent.') -- names no one
where body like '%Lauren%'; -- only pages that still name her
