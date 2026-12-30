# Cancellation, make-up and no-show rules (27 Dec 2026)

> **Update 29 Dec 2026.** Notice now counts from the real time a cancellation is saved, even late at night (no more counting from 5am). See `quiet-hours-personal.md`.

Asked for by Carla on 27 Dec 2026, while settling tutor no-show pay for the
casual tutor contract (v1.5, clause 2.4). Migration
`supabase/migrations/20261227300100_cancel_move_no_show_rules.sql`; tests in
`supabase/tests/scheduling_no_show_cancel_rules.test.sql` (and updated
make-up and move tests).

## 1. What it is for

Before this change, a late cancel could cost CLG twice: the tutor was paid
50% for a cancel with under 2 hours' notice, and again in full for the
make-up. A no-show paid the tutor only 50% unless they had signed on, which
could leave a casual under the award's 2-hour minimum. Families could also
"move" a session and keep their booked time if no new time suited.

Carla's rules ("moved or missed, you are paid once"):

| Notice the family (or CLG) gives | Family | Tutor |
|---|---|---|
| More than 24 hours | Full credit | Not paid |
| 24 to 2 hours, moved (tutor accepts a time by 2 hours before) | Pays only for the new session | Paid for the new session only |
| 24 to 2 hours, not moved by then | 50% credit | 50% of the session, up to 1 hour |
| Under 2 hours, or a no-show | Pays in full, cannot move it | Full session pay; set work until the booked finish |

- Asking for another time gives up the booked time, and a new time is not
  guaranteed. Families therefore cancel and pick new times; only tutors use
  **Move**.
- The family picks up to 3 of the tutor's free times within 7 days after
  the cancelled session. If there are none, the tutor is asked whether they
  can offer extra times (not required).
- A session can be moved only once: a make-up cannot be made up or moved
  again by the family.
- A move asked for more than 24 hours before counts as more than 24 hours'
  notice; a move not accepted by 2 hours before counts as a 24 to 2 hour
  cancel (Carla, 27 Dec 2026).

## 2. What the evidence says

- **Regular, sustained sessions matter most.** The EEF Teaching and Learning
  Toolkit rates one to one tuition as high impact when sessions are regular
  and sustained
  ([EEF: one to one tuition](https://educationendowmentfoundation.org.uk/education-evidence/teaching-learning-toolkit/one-to-one-tuition);
  [E4L: one to one tutoring](https://evidenceforlearning.org.au/education-evidence/teaching-learning-toolkit/one-to-one-tutoring)).
  A make-up within 7 days keeps the weekly rhythm, so the window is short.
- **A few concrete choices get quick answers.** Up to three of the tutor's
  actual free times means the tutor can usually say yes straight away,
  instead of a back and forth.
- **Consistent tutors and dosage** (high-impact tutoring research, for
  example the National Student Support Accelerator) depend on students
  actually getting their planned sessions. Clear, simple rules that families
  can predict reduce last-minute cancels.

## 3. How the design follows Carla's rules

- `cancel_session_with_times` takes 1 to 3 times (the third parameter is
  added at the end so older callers still work). Family and CLG times must
  sit inside the tutor's availability for the same kind of place, and the
  tutor answers by 2 hours before the original start (`answer_deadline`).
- Under 2 hours' notice (quiet hours count from 5am), or a session already
  moved once, the family or CLG cancel saves no offer, and the tutor's
  "Session cancelled" notice says they are paid in full for set work.
- `makeup_free_times` lists the tutor's free quarter-hour starts for the
  family's form. It checks that the person asking is the family or CLG.
- `offer_makeup_times_instead` lets the tutor offer extra times when the
  family found none. Their offer is their agreement, so the family's pick
  books it.
- When the deadline passes, the offer runs out and everyone is told it is a
  late cancellation.
- Billing (only reading scheduling): no-shows and person-made cancels under
  2 hours become full **session** pay lines (they count towards the 2-hour
  casual minimum). The 50% late-cancel line waits until nobody can move the
  session any more, and is never added when it was moved. System cancels
  for overdue payments keep the old rule (50% only under 2 hours). The
  family's credit also waits while the tutor may still offer extra times.

## 4. How we will know it works

- Late-cancel and make-up counts per term (from `session_makeup_offers` and
  `sessions`), and how many 24 to 2 hour cancels end up moved.
- No pay run with both a late-cancel line and a make-up for the same
  cancelled session.
- Fewer "CLG please arrange a make-up" notices.

## 5. Privacy, child safety and the law

- **Fair Work.** The Miscellaneous Award 2020 (clause 11.2) and the
  Educational Services (Post-Secondary Education) Award 2020 (clause 11.4)
  set a 2-hour minimum payment for each casual attendance. A no-show or a
  cancel under 2 hours, where the tutor is already working, is paid as
  session time, so the minimum applies. Whether an online no-show is an
  attendance, and whether 50% for a cancel before the tutor starts is
  enough, are on CLG's list for its lawyer or Fair Work.
- **Pay for time worked.** The tutor is asked to keep working on set work
  until the booked finish, and that time is paid in full.
- **Australian Consumer Law.** Cancellation charges to families must be
  clear and reasonable. The rules are shown in the cancel form before a
  family cancels, and CLG's family terms should say the same.
- **Privacy (APP 3).** The free-times list shows only start times, never the
  tutor's other students or where they are. Tutor availability stays hidden
  from families otherwise.
- **Child safety.** New times are agreed in the app, never by private
  messages between tutor and family, and CLG is told at each step.
