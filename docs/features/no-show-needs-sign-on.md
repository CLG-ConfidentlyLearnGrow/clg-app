# No-shows need sign-on; late cancels: sign on and work, or 50%

Carla, 27 Dec 2026. Migration: `supabase/migrations/20261227300500_no_show_needs_sign_on.sql`.

## What Carla decided

- "Require sign-on before a no-show can be recorded." A no-show is paid in full and the tutor works on set work for that time.
- When a family (or CLG) cancels with under 2 hours' notice, the family still pays in full. The tutor can **sign on** at the session time and do set work for full pay (the 2-hour minimum applies), or not sign on and get 50% of the booked time, up to 1 hour.
- The 2-hour casual top-up stays once per day for now, until the Miscellaneous Award has been checked in full.

## What changes

- `record_session_outcome`: a tutor who has not signed on cannot record a no-show ("Please sign on first..."). Owner and Operations admins still can (for example when the tutor could not sign on).
- `sign_on`: also allowed for a session cancelled late by a person at the family or CLG, from 30 minutes before the start until the booked finish. `my_set_work_sign_ons()` lists these for the tutor's Overview.
- `billing_build_pay`: a late cancel is paid in full only when the tutor signed on (the existing "already at work" rule). Otherwise it is paid as a late cancel (50%, up to 1 hour). No-shows are still paid in full.
- `no_show_work_minutes(session)`: the minutes to work on set work: the booked time, or, when the casual minimum is on and the tutor is casual, enough to make 2 hours with their other sessions that day. The app shows this after a no-show or a set-work sign-on, with an "until about" time.
- Tutor App guide and tour updated.

## Research and legal notes

- Paying for time worked on directed tasks (training, preparation) keeps paid time purposeful (EEF guidance on effective professional development).
- Fair Work: a casual whose engagement is cancelled before they start has no award entitlement to the minimum engagement; 50% is CLG's own, more generous rule. A tutor who signs on to work has attended, so the 2-hour minimum applies (per day in the app for now).
- Contract v1.5 clause 2.4 needs to match: under 2 hours' notice is full pay only if the tutor signs on and works; otherwise 50% up to 1 hour.
