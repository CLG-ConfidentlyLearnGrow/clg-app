-- Summary: child protection training now follows each state's own rules
-- (Carla, 27 Dec 2026, after the Child Safe Policy research of 24 Dec 2026).
--
-- Before: CLG asked for RRHAN-EC Fundamentals and Masterclass for students
-- in every state (2 Nov 2026), because RRHAN-EC was thought to have an
-- equivalent everywhere. It does not:
--   * South Australia: RRHAN-EC Fundamentals and Masterclass (kept);
--   * Victoria: the mandatory child safety training for Working with
--     Children Check holders, required since 19 October 2026 (added);
--   * every other state and territory: no matching training, so their
--     working with children check is the only screening item.
-- What a tutor needs for a student still follows the STUDENT's state, plus
-- the check for the state the tutor works from (unchanged).
--
-- Victoria's training is done when the check is applied for or renewed, so
-- the app treats it as lasting 5 years from the date done, the same as a
-- Victorian card. All of CLG's students are in South Australia today, so no
-- tutor loses access to a student because of this change.
--
-- Needs 20261227100100 (which adds the new kind). Safe to run more than once.

-- RRHAN-EC is needed only for South Australian students.
delete from public.check_requirements -- removes the requirement rows
where kind in ('rrhan_ec_fundamentals', 'rrhan_ec_masterclass') -- for the two RRHAN-EC courses
  and basis = 'student_state' -- that follow the student's state
  and state <> 'SA'; -- in any state other than South Australia

-- Victoria's mandatory child safety training is needed for Victorian students.
insert into public.check_requirements (state, kind, basis) -- adds a requirement row:
values ('VIC', 'vic_wwc_training', 'student_state') -- Victorian students need it
on conflict do nothing; -- (skipped if it is already there)

-- How long a check lasts from the date done, where it has a set life. Same
-- as before, with Victoria's training added (5 years, like the card).
create or replace function private.check_life(p_kind public.tutor_check_kind) -- takes the kind of check
returns interval -- gives back how long it lasts
language sql immutable -- always the same answer for the same kind
set search_path = '' -- only fully named things, for safety
as $$ -- the rule
  select case p_kind::text -- depends on the kind:
    when 'police_check' then interval '5 years' -- a police check: 5 years from issue
    when 'rrhan_ec_fundamentals' then interval '3 years' -- RRHAN-EC Fundamentals: 3 years
    when 'rrhan_ec_masterclass' then interval '3 years' -- RRHAN-EC Masterclass: 3 years
    when 'first_aid' then interval '3 years' -- first aid: 3 years
    when 'vic_wwc_training' then interval '5 years' -- Victoria's child safety training: 5 years (until the card is renewed)
  end -- anything else has no set life (its expiry date must be entered)
$$; -- end of the function
