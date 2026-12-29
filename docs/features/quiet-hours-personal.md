# Quiet hours: each person's own choice, and requests arrive straight away

Carla, 29 Dec 2026: "even if in quiet hours, they still receive the requests (such as sessions), but the notification doesn't pop up until outside of quiet hours. So the 'timer' for any request still starts when it was received, not when they get the notification, because they can change when their quiet time is." Then: "For quiet time, maybe default it to not be on, but it is optional." On cancellations made late at night she chose "Use the real time".

This replaces the 12 Nov 2026 shared setting (9pm to 5am for everyone, notices held until 5am) and the 22 Nov 2026 rule that a cancellation saved in quiet hours counts from 5am (`docs/features/quiet-hours-count-from-5am.md`).

## What it is for

- People choose when their phone stays quiet. Some tutors work late or early; some families want nothing overnight.
- Requests and timers stay fair and simple. A request (a booking, a make-up time, a tutor change, a check-in) shows in the app the moment it is made, and any time to answer starts then. If timers started when a pop-up arrived, anyone could stretch a deadline by changing their quiet hours.
- Notice for a cancellation is the real notice, so credit and pay are easy to explain: a 6am session cancelled at 11pm is 7 hours' notice.

## What the evidence says

- **Staff wellbeing and workload** (EEF, AERO): protecting rest is part of good teaching conditions. Quiet hours let tutors silence pop-ups without missing anything, because everything waits in the app.
- **Regular sessions** (EEF one to one tuition): sessions work best when changes are answered quickly. Requests arriving straight away, with timers from the real time, keep make-up times and confirmations moving.
- **Too many messages get ignored** (EEF Parental engagement): pop-ups stay short and only go when someone chooses to have them; quiet hours give people control instead of CLG guessing.

## How the design follows it

- Quiet hours are off for everyone unless they turn them on (Sessions > Notices > Your quiet hours). 10pm to 5am is suggested; people choose their own times, on the hour or half hour, up to 12 hours long, in their own local time (a student's state, a parent's child's state, a tutor's work state, otherwise Adelaide).
- Saved on the person's own notification choices row (`notice_settings.quiet_on`, `quiet_starts`, `quiet_ends`). Empty means "follow CLG's default".
- CLG's default (`quiet_hours_settings.on_by_default`, `starts_at`, `ends_at`) is changed by owner and operations admins in Sessions > Notices > Default quiet hours. It is off now; switching it on later needs no new code.
- Notices are saved at their real time. Only pop-ups and the few emails CLG still sends (help chat, "ask the family", announcements) wait. The check is made at the moment of sending, with the person's current choice, so a change takes effect at once. Pop-ups look back 13 hours so ones held overnight still go.
- Check-ins open at their real time.
- `private.counts_from` now hands back the real time, so family credit, tutor late-cancel pay, the no-show hours rule and the training pay check all use real notice.
- A "1 hr before" reminder for a very early session moves to the evening before only for people whose quiet hours would hold it until the session starts.
- Never held: security alerts to the owner, "immediate danger" child safety alerts, and child safety emails.

## How we will know it works

- how many people turn quiet hours on, and which times they pick
- requests answered after their time runs out, before and after the change
- questions about late-cancel credit or pay

## Privacy, child safety and legal notes

- **Privacy Act and APPs**: three small settings on a row the person already controls; included in "Download your information". No new sharing.
- **Children's Online Privacy Code** (registered 10 Dec 2026, starts 10 Dec 2027): quiet hours collect nothing new and are an on/off choice the person controls, which fits the Code's "on/off toggle" approach. Pop-ups still carry no names or details.
- **Right to disconnect** (Fair Work Act, small businesses from 26 Aug 2025): tutors still do not have to read or answer outside working hours unless it is reasonable. Requests arriving overnight with timers from the real time means answer windows must stay long enough to answer in working hours. The contract drafts now say quiet hours do not change this right.
- **Australian Consumer Law**: family credit now uses the real notice; the Family Terms must say the same (notice counts from when the cancellation is saved, at any time).
- **Child safety**: urgent child safety alerts ignore quiet hours, as before.

## Technical

- Migration `20261229100100_quiet_hours_personal_real_time.sql` (safe to run more than once). It also updates the "Where to go when" training lesson and the two tutor contract templates while they are drafts; contracts already sent or signed are not changed.
- Tests: `supabase/tests/scheduling_quiet_hours.test.sql`, `quiet_hours_cancel_real_time.test.sql`, plus quiet hours checks in `push_notifications`, `help_chat`, `family_announcements`, `match_check_ins` and `scheduling_notices`.
