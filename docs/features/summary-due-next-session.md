# Session summaries due by the next session, with no booking gap

Carla, 27 Dec 2026. Migration: `supabase/migrations/20261227300200_summary_due_next_session.sql`.

## What Carla asked for

- Session summaries (and the plan for the next session, written in the same form) are due **before the next session with that student, or within 24 hours, whichever is first**.
- Summary and planning time must never block bookings. Tutor availability is only taken up by the tutoring itself. A tutor can be booked straight after a session and write the summary later.

## What changed

| Before | Now |
| --- | --- |
| Summary due 6 hr after the session | Due by the student's next session, or 24 hr after the session, whichever is first |
| Tutor reminded at 6 hr, admins told at 12 hr | Tutor reminded 2 hr before the due time (or 6 hr after the session, if sooner); admins told once it is overdue |
| Plan reminders at 6 hr and 12 hr | Same due time and reminders as the summary |
| "Noted within 6 hr" on Admin > Progress | "Noted on time" (by the due time) |
| New bookings left a 15-minute gap after each of the tutor's sessions | No gap. The 15 paid minutes are kept |

The tutor's **Session notes to write** list and Admin **Notes overdue** now show each note's due time, from the new `list_notes_due_at()` function (same access as `list_notes_due()`: the tutor sees their own, admins see all, families see none).

## Research

- Feedback works best when it is timely and specific to the next step (EEF Teaching and Learning Toolkit, "Feedback", +6 months). Tying the due time to the next session means the plan is always ready before it is needed, which is the point of planning.
- AERO's guidance on explicit teaching stresses planning each lesson from what the student showed last time. A summary written before the next session keeps that link.
- Families are still promised the summary within 48 hr, so the new rule is always inside that promise.

## Legal notes

- Pay: the 15 minutes after each session are still paid (casual contract v1.5, clause 2.2). Writing them later does not change the pay.
- Privacy (APP 11): no new data is collected. The due time is worked out from session times already held.
- Access stays in the database: `list_notes_due_at()` reuses `list_notes_due()`, which already limits rows by role.

## Not changed

- `to_do_counts` still counts a note as needing attention 12 hr after the session. Left as is so the to-do badge does not jump about; it can be moved to the due time later if wanted.
- The `summary_minutes` setting still sets the paid minutes.
