# Casual 2-hour daily minimum: tutors record the work, the app warns

Requested by Carla, 29 Dec 2026, in the thread "Correct the award pay rates":

> "the tutor is required by contract to log their hours and do at least 2
> hours of work every day they are engaged with work. So the app only intakes
> the hours the tutor logs, but just gives them and me a warning when they
> have not reached their 2 hour min? It would be great to put that
> responsibility on to them"

Carla then chose "Warn tutor, then top up", kept the minimum **per day** (not
per session), and asked for the contract to say "minimum of 2 hours per day
of work". She also kept the Teacher and Tutor/Instructor classification for
tertiary tutoring (not the academic "repeat tutorial" rate).

## 1. What it is for

- A casual tutor who teaches a single 1-hour lesson on a day must still be
  paid at least 2 hours under the awards. Rather than CLG paying for time
  with no work in it, the tutor is expected to fill the rest of the 2 hours
  with real work CLG has set (training, preparation, materials, admin) and
  record it.
- The app tells the tutor (and the owner and Finance admins) the morning
  after any working day that has less than 2 hours recorded, so the tutor
  can log the work they did while they still remember it.
- The pay top-up stays, because the award requires it. It now counts every
  kind of paid work (it used to count only lessons and admin, so it could
  top up a day that summary time or training had already filled).

## 2. What the evidence says

- **Preparation time matters for tutoring quality.** The Education Endowment
  Foundation's guidance on one-to-one and small group tuition stresses that
  sessions work best when they are planned, linked to classroom learning and
  informed by assessment of the learner's needs. Paid time for planning,
  materials and training supports that, rather than the time going unused.
- **Tutor development.** AERO and Evidence for Learning both stress that
  teaching quality improves through ongoing, focused professional learning.
  Using short days for CLG's training modules turns the minimum into useful
  development time.
- **Accurate records.** Clear records of what was done in paid time let CLG
  check the work, which matches the contract's existing rule (clause 2.6)
  that all paid time outside lessons is recorded with what was achieved.

## 3. How it works

1. **Working day.** A casual's working day is any day (Adelaide) with a paid
   lesson or admin work. Logged preparation or training on its own does not
   start a 2-hour day.
2. **What counts.** Lessons, admin, logged tutor work, session summary time,
   first-session preparation, training and term reviews. For the warning,
   work logged but not yet approved also counts. Work logged during a
   no-show does not count again (that time is already paid as the session).
3. **Warning.** The morning billing job (about 7am Adelaide) checks the last
   7 days. For each working day under 2 hours not warned about before, the
   tutor gets a notice and the owner and every Finance admin get a staff
   alert. Each day is warned about once (table
   `billing_short_day_warnings`).
4. **Top-up.** When the owner has ticked the casual minimum switch, **Work out
   pay** adds a top-up line for whatever is still missing. The morning job
   now adds summary, first-session preparation, training and term review
   time **before** session pay, so the top-up sees them on the first run.
5. **Contract.** The casual contract draft (clauses 2.3, 2.4, 2.11 and 3.1)
   says 2 hours each day worked, that the tutor must do and record the work,
   and that CLG always pays at least what the awards require. A published
   contract gets a new draft for the owner to check and publish; contracts
   already sent or signed keep their wording.

## 4. Legal notes

- **Fair Work Act 2009 (Cth) s 45** makes it a contravention to breach a
  modern award term, and a contract cannot pay less than the award. So the
  contract can make the tutor responsible for doing and recording the work,
  but not for CLG's duty to pay the minimum. This is why the top-up stays.
- **Minimum payment clauses.** The Miscellaneous Award and the
  Post-Secondary Education Award set a minimum payment of 2 hours for each
  engagement of a casual. Whether two separate visits on one day (with an
  unpaid gap) are one engagement or two is a question for CLG's employment
  lawyer. Carla chose per day; the contract says CLG always pays at least
  what the awards require, so an award that requires more still wins. This
  question is on the lawyer list.
- **Children's data.** Not touched. The warning shows only the tutor's own
  hours; the admin alert shows the tutor's name and minutes.
- **Access.** The warnings table has row level security on with no rules,
  so nobody signed in reads it directly. Only the morning job, the owner or
  a Finance admin can run the check.

## 5. Not covered

- Part-time and full-time staff (they have agreed weekly hours instead).
- Admin-only casual staff on the Clerks Award are treated the same way, as
  their admin hours make a working day.
