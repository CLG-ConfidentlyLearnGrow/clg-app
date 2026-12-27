# Casual 2-hour minimum for each attendance

Proposed 27 Dec 2026 for Carla to decide. Migration: `supabase/migrations/20261227300400_casual_minimum_per_attendance.sql`.

## Why

The awards CLG uses say a casual is paid at least 2 hours each time they are engaged or attend work (Miscellaneous Award cl 11.2, Post-Secondary Award cl 11.4). The app added up a whole day instead. A tutor with a 1-hour session at 9am and another at 6pm worked 2 hours that day, so got no top-up, although they attended twice.

## What changes

- Sessions on one day are one attendance while each gap is no longer than **Longest gap within one attendance** (an owner setting, 60 minutes to start with, matching the casual contract's longest break). A longer gap starts a new attendance.
- Each attendance under 2 hours gets its own top-up line, with the attendance's times in its note.
- Admin hours have no clock times, so they count towards the day's first attendance, or form one attendance on a day with no sessions.
- Unchanged: only when the owner has the casual minimum ticked; only session and admin lines count (late-cancel pay alone is not attending work); lines already sent to Xero are never changed.

## Research and legal notes

- Fair Work: minimum engagement periods apply to each engagement, not each day. Whether a short break ends an engagement is not set by the awards; CLG's contract sets 1 hour. This needs checking with CLG's lawyer or Fair Work before it is relied on.
- Home visits: travel between homes for back-to-back sessions is treated as part of the same attendance when the gap is within the setting. Not split further here.
- No new personal information is stored.

## Not done here

- Penalty rate and guaranteed-hours top-ups are unchanged.
