-- Summary: adds a new kind of check, Victoria's mandatory child safety
-- training for Working with Children Check holders (Carla, 27 Dec 2026).
-- Victoria started this training on 19 October 2026: workers complete it
-- (free, about 45 minutes) when they apply for or renew a Victorian check.
-- It is the nearest thing outside South Australia to RRHAN-EC, which only
-- SA has. See https://www.vic.gov.au/mandatory-child-safety-training-working-children-clearance-holders
--
-- A new kind must be added in its own file, before any file that uses it,
-- because the database cannot use a new kind in the same step that adds it.
-- The next file (20261227100200) uses it. Safe to run more than once.

alter type public.tutor_check_kind add value if not exists 'vic_wwc_training'; -- the new kind: Victoria's mandatory child safety training
