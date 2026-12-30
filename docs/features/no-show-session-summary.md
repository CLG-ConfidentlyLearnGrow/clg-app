# A no-show is the session summary (30 Dec 2026)

## What Carla asked for

Carla, 30 Dec 2026: "When there is a no show, they do not get paid for the
15 minutes to write the summary and prep for the next session because they
already have the prep from the previous week. The no show is recorded in the
app and that is what comes up as the session summary for that session."

## What the app does

- **Pay.** The 15 minutes of summary and planning time is paid only for
  sessions marked **Done** (`billing_build_summary_pay` already checked this).
  A no-show earns the booked session time for set work (27 Dec 2026 rules),
  but no summary time. A new test keeps it that way.
- **Summary.** When a tutor (or admin) records a no-show, the app writes that
  session's summary itself: **No-show**, with no words to fill in. Families
  and students see it under **Recent sessions**. Absent summaries never send
  the family a notice, so this one does not either.
- **Plan.** The plan written after the last session moves on to the
  student's next booked session with that tutor, so the tutor's Overview
  shows it against the right session. No new plan can be written on a
  no-show summary.
- **Corrections.** If an admin corrects a no-show to **Done**, the no-show
  summary is removed and the tutor is asked for a real summary (and is then
  paid the 15 minutes). A no-show summary cannot be edited to say the
  student came. Deleting the session removes its no-show summary.
- **Measures.** Progress measures and term review offers ignore no-show
  summaries, because the tutor did not write them and the student was not
  taught.
- **Wording.** App guides (tutor, admin, family, student), the
  "Session summary" training lesson and its quiz (also given the current due
  time, draft modules only) and the
  draft tutor contracts (casual 2.5, part-time and full-time 2.6) say that
  the 15 minutes are not paid for a no-show.

## Research

- Session summaries exist so the family and the next session build on what
  was learnt (feedback that moves learning forward: EEF Teaching and Learning
  Toolkit, Feedback; AERO, "Formative assessment"). A no-show has no learning
  to report, so a plain record that the student did not come is the honest
  summary, and the plan already written still fits the next session.
- Tracking attendance openly helps families see patterns early (AERO,
  "Attendance matters" practice guide).

## Legal notes

- **Fair Work Act and awards (Misc Award MA000104, Post-Secondary Award
  MA000075).** Employees are paid for time worked. At a no-show the tutor is
  paid the full booked time for set work, so no award minimum is lost. The
  15 minutes pays for writing a summary and a plan, which is not done for a
  no-show. The draft contracts now say this plainly; the lawyer review list
  should include it with the other contract changes.
- **Privacy Act (APP 10, quality of personal information).** The record is
  accurate: it says only that the student did not come, from the tutor's
  recorded outcome. Who can see it follows the existing summary access rules
  (the student, their family, their current tutors and admins).

## Files

- `supabase/migrations/20261230800100_no_show_session_summary.sql`
- `supabase/tests/progress_no_show_summary.test.sql`
