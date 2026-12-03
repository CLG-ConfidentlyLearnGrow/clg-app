# Move this session, payment timing and first-session preparation

Asked for by Carla on 3 Dec 2026 (her app change notes, plan "App changes
from Carla's notes", all recommendations approved the same day). Built in
migration `20261203500100_move_sessions_payment_timing.sql`.

## 1. What it is for

- **Moving a session without CLG.** Most students need to reschedule at
  least twice a term (Carla's pricing notes). Each one took 15 to 30 minutes
  of admin time. Now the tutor or the family offers new times and the other
  side picks one, with no admin step.
- **Unpaid sessions cancelled earlier.** Cancelling 2 hours before left the
  tutor with almost no notice. Cancelling 24 hours before lets the tutor plan
  their day.
- **Per term invoices due the Wednesday before term**, with Monday,
  Wednesday and Friday follow-ups, so payment is sorted before term starts
  and families are not put on hold before sessions begin.
- **30 minutes paid preparation** before a tutor's first session with a
  student (and their first together each year), so a new match starts well.
- **A prompt when each session ends** to write the summary and plan while it
  is fresh.

## 2. What the evidence says

- **Regular, consistent sessions matter.** The EEF Teaching and Learning
  Toolkit rates one to one tuition as high impact, with the best results
  from regular sessions sustained over time
  ([EEF: one to one tuition](https://educationendowmentfoundation.org.uk/education-evidence/teaching-learning-toolkit/one-to-one-tuition);
  [E4L: one to one tutoring](https://evidenceforlearning.org.au/education-evidence/teaching-learning-toolkit/one-to-one-tutoring)).
  Moving a session within the week keeps the session instead of losing it,
  so the move window is 7 days either side and needs 24 hours' notice.
- **Tutors need time to plan, and quick feedback works best.** The EEF's
  guidance on feedback says it should be timely and specific
  ([EEF: feedback](https://educationendowmentfoundation.org.uk/education-evidence/teaching-learning-toolkit/feedback)).
  The end-of-session prompt asks for the summary while the session is
  fresh. AERO's work on explicit teaching stresses planning lessons around
  what students already know
  ([AERO: explicit instruction](https://www.edresearch.edu.au/research/practice-guides/explicit-instruction-practice-guide)),
  which is what the paid first-session preparation is for.
- **Attendance drives impact.** Evaluations of high-impact tutoring (for
  example the EEF's National Tutoring Programme reports) found benefits
  depend on students actually receiving their planned sessions. Clear
  payment dates before term avoid sessions being put on hold in week 1.

## 3. How the design follows the evidence and Carla's decisions

- A session can be moved once, only with more than 24 hours' notice. Under
  24 hours it is a normal cancel with the usual credit rules.
- An offer stays open 48 hours, but closes 24 hours before the session (and
  2 hours before the earliest new time) if that is sooner. This never
  clashes with the live 24-hour rule for waiting tutor changes.
- Reminders every 6 hours to the side that answers, a final reminder in the
  last hour, then the offer closes and both sides are told. The session
  stays where it is.
- The same session is moved (same length, place, booking, invoice line and
  Teams link), as the "change tutor" step already does. Reminders queued for
  the old time are taken back and requeued for the new time.
- CLG staff do not move sessions for anyone (Carla: "No admin needed"). They
  can see every move under **Session moves**.
- Tutor late-cancel and no-show pay is unchanged: 50% (up to 1 hr) only
  under 2 hours' notice (tutor contract clause 2.3).
- First-session preparation starts 1 January 2027 by default, so it pays
  from the first sessions in the app. The owner can change the date or the
  minutes in **Billing**, **Prices and settings**, **Settings**.

## 4. How we will know it works

- Moves per student, per tutor, per term and in total, and who asked, are
  stored in `session_move_offers` for the January dashboard.
- Admin time spent on rescheduling should fall towards zero.
- Per term invoices paid by the Friday before term, and fewer families on
  hold in week 1.
- Summaries written on time (the existing 6 and 12 hour checks).

## 5. Privacy, child safety and law

- Move offers hold only the session, times, an optional short note and who
  answered. The access rule lets only CLG's front desk, the tutor (while
  their checks for this student are in date), the student's parents and the
  student read them. The note asks people not to include health details
  (Privacy Act, APP 3 and APP 11: collect only what is needed, keep it safe).
- Tutors still see only the student's first name in the list.
- Payment follow-ups go only to the people who pay (billing visibility
  rule). The tutor is told an unpaid session is cancelled, never why.
- Family terms: the move rules, the 24-hour unpaid cancel and the per term
  due date should be added to the family terms for the lawyer's review
  (Australian Consumer Law: terms must be clear and fair).
- Tutor pay for preparation follows the Miscellaneous Award (MA000104) and
  Post-Secondary Award (MA000075): paid at the tutor's rate for the session
  level.
