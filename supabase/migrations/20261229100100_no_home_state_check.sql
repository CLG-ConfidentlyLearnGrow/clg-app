-- Summary: stop asking tutors for the check of the state or territory they
-- live in or work from (Carla, 29 Dec 2026). A tutor now needs only the child
-- safety checks and training required by the state or territory where each
-- of their students lives, as the Child Safe Policy (section 6) says. The
-- tutor's work state is still kept, because it sets their time zone, quiet
-- hours, public holidays and penalty rates.
-- Run after 20261228730100_child_safe_wording_28_dec.sql. Safe to run twice.

-- Removes every "the state the tutor works from needs this check" rule.
delete from public.check_requirements -- Deletes requirement rows
where basis = 'tutor_state'; -- that came from the tutor's own state, not a student's.

-- A tutor is cleared for a state or territory when they are active and hold
-- a confirmed, in-date record of every check and training it requires. A
-- state or territory with no requirements listed clears nobody, so a missing
-- rule fails safe. The tutor's own work state no longer adds anything.
create or replace function private.tutor_cleared_for_state(p_tutor uuid, p_state public.au_state) -- Same name and inputs, so every caller keeps working.
returns boolean language sql stable security definer -- Returns yes or no, reads only, runs with owner rights so access rules cannot hide the rows it needs.
set search_path = '' -- Uses only fully named tables, so nobody can swap in a look-alike table.
as $$
  select exists ( -- The tutor must be
      select 1 from public.tutor_profiles where account_id = p_tutor and active -- an active tutor,
    )
    and exists ( -- the state or territory must
      select 1 from public.check_requirements -- have at least one rule listed
      where state = p_state and basis = 'student_state' -- for its students,
    )
    and not exists ( -- and no rule for that state or territory may be unmet:
      select 1 -- a rule counts as unmet
      from public.check_requirements r -- (each requirement row)
      where r.basis = 'student_state' and r.state = p_state -- for students in this state or territory
        and not exists ( -- when the tutor has no record
          select 1 from public.tutor_checks c -- among their checks
          where c.tutor_id = p_tutor -- that is theirs,
            and c.kind = r.kind -- is the right kind,
            and c.verified_at is not null -- has been confirmed by an admin,
            and c.expires_on >= current_date -- and has not expired.
        )
    )
$$;

-- The states and territories whose checks a tutor is asked for: where each
-- of their current students lives. A tutor with no current students yet is
-- asked for South Australia's checks, because CLG is based there and that is
-- where new students come from first. This only decides what the tutor's
-- check list shows as missing; who a tutor may teach is decided above.
create or replace function private.tutor_needed_states(p_tutor uuid) -- Takes the tutor's account id.
returns public.au_state[] language sql stable security definer -- Returns a list of states, reads only, runs with owner rights so it still sees students whose details are hidden from a tutor with a lapsed check.
set search_path = '' -- Uses only fully named tables, so nobody can swap in a look-alike table.
as $$
  select coalesce( -- Uses the first of these that is not empty:
    (select array_agg(distinct s.state) -- the different states of
     from public.tutor_assignments a -- the tutor's matches
     join public.students s on s.id = a.student_id -- (each with its student)
     where a.tutor_id = p_tutor -- for this tutor
       and (a.ends_on is null or a.ends_on >= current_date)), -- that have not ended,
    array['SA']::public.au_state[] -- otherwise South Australia only.
  )
$$;
revoke all on function private.tutor_needed_states(uuid) from public, anon; -- Signed-out visitors cannot call it.
grant execute on function private.tutor_needed_states(uuid) to authenticated; -- Signed-in people can, through the check list below.

-- Each tutor's latest confirmed record of each check they hold, with its
-- status, plus a "missing" line for any check or training their students'
-- states and territories need that they do not hold. It no longer adds the
-- check of the tutor's own state. Respects the access rules (admins see all,
-- tutors see their own). Same columns as before, so the app needs no change.
create or replace view public.tutor_check_status -- Replaces the view in place.
with (security_invoker = true) as -- Runs as the person reading it, so their access rules apply.
with needed as ( -- The checks to show for each tutor:
  select c.tutor_id, c.kind -- each kind of check
  from public.tutor_checks c -- in the tutor's records
  where c.verified_at is not null -- that an admin has confirmed,
  union -- together with (each tutor and kind listed once)
  select w.tutor_id, r.kind -- each kind of check or training
  from public.tutor_work_settings w -- for each tutor (the same rows as before, so the same people can see them),
  join public.check_requirements r on r.basis = 'student_state' -- that the rules require for students
    and r.state = any (private.tutor_needed_states(w.tutor_id)) -- in the states and territories the tutor is asked for.
)
select
  n.tutor_id, -- Whose check it is.
  a.full_name, -- Their name.
  n.kind, -- Which check.
  c.reference, -- Its number.
  c.expires_on, -- When it expires.
  case -- Its status:
    when c.expires_on is null then 'missing' -- no date recorded,
    when c.expires_on < current_date then 'expired' -- past its expiry date,
    when c.expires_on < current_date + 60 then 'expiring_soon' -- expires within 60 days,
    else 'current' -- otherwise in date.
  end as status
from needed n -- For each needed check,
join public.accounts a on a.id = n.tutor_id -- with the tutor's name,
left join lateral ( -- and their latest confirmed record of it:
  select reference, expires_on from public.tutor_checks -- (number and expiry)
  where tutor_id = n.tutor_id and kind = n.kind and verified_at is not null -- (this tutor, this kind, confirmed)
  order by expires_on desc limit 1 -- (the one that expires last)
) c on true;

revoke all on public.tutor_check_status from anon; -- Signed-out visitors still cannot read it.
