# Families pick a different time from the tutor's free times

Asked for by Carla, 30 Dec 2026: "Maybe when a family requests a different
time, they can choose from the tutors availability - if they are wanting to
reschedule in-person then the tutor availability will need to show if it is
online only or in-person availability."

Part of the scheduling module (it owns sessions, tutor availability, away
dates and session requests). Migration
`supabase/migrations/20261230960100_family_free_time_picker.sql`; tests in
`supabase/tests/scheduling_free_time_picker.test.sql`. Follows
[Time off with online tutoring](time-off-online-tutoring.md).

## What it is for

When a family asked for a different or extra time, they typed the days and
times that suited into a note. They could not see when their tutor was free,
so they often suggested times the tutor could not do, and CLG or the tutor
had to go back and forth before a session was offered. During a tutor's
online-only time off, a family wanting an in-person time could not tell which
times were online only.

## Where it shows

Everywhere a family asks for a different time:

1. **Sessions > Requests > Ask for a session** (extra sessions before a
   significant date, public holiday one-offs, cover while the tutor is away).
2. **Your tutor is away: online instead?** after the family says no to online
   and cancels (the same tutor's free times).
3. **Session cancelled: please choose what happens** > **Offer other times**
   (the new tutor's free times, when a change of tutor was waiting).

The family's own cancel form already picks make-up times from the tutor's
free times in the same place (built 27 Dec 2026), and families do not move
sessions themselves, so those forms are unchanged.

## What the evidence says

- **Regular, sustained one to one tuition** (EEF Teaching and Learning
  Toolkit, about +5 months) works best when sessions happen consistently with
  the same tutor. Getting a missed or extra session booked quickly, with the
  same tutor, protects that rhythm.
- **Making tuition happen** (EEF National Tutoring Programme evaluations,
  2021 to 2023): scheduling and timetabling were among the most reported
  barriers to tuition taking place. Removing back-and-forth over times is a
  direct fix for that barrier.
- **Family engagement** (Evidence for Learning, Working with Parents to
  Support Children's Learning, adapted from EEF): practical, specific and
  easy ways for families to take part work better than general invitations.
  A list of real times to pick from is more specific and easier than a blank
  box.
- **Choice of delivery** (AERO, online and blended learning research; EEF
  online tuition pilot): online tutoring is a workable choice for many
  students, but some learners do better in person. Showing clearly which
  times are online only lets the family make that choice themselves.

## How the design follows the evidence

- The family chooses **In person** or **Online** first. Every time is marked
  **online or in person**, **online only** or **in person only**. Times that
  do not fit the chosen place are shown but greyed out, so a family wanting
  in person can see that an online time exists.
- Only real free times show: the tutor's weekly hours (online and in person
  separately), and during time off only their online times (usual or
  different hours). Times are taken out for full time off, the student's away
  dates, public holidays in the student's state, clashes with booked sessions
  or booking requests, anything within 2 hr, and anything past the tutor's
  weekly maximum hours. Starts are on the quarter hour.
- Up to three picks, so the tutor or CLG has a choice. A box stays for
  writing other times that suit.
- Picking is a request, not a booking. The tutor or CLG still offers a time
  and the family approves it, as before. Each pick is checked again by the
  database when it is saved.

## How we will know it works

- Fewer requests closed as **Could not arrange it**.
- Shorter time from a request to an offered time.
- Most requests with picked times end with one of the picked times offered.

## Privacy, child safety and legal rules

- **Privacy Act 1988 (APP 3 and APP 6, collection and use)** and the
  **Children's Online Privacy Code** (registered 10 Dec 2026, starts 10 Dec
  2027): families see only start times and whether each is online or in
  person. They never see why a tutor is busy, other students' names,
  sessions, places or how many students the tutor has. Data minimisation is
  built into the database function, not the page.
- **Access rules in the database**: only the student's family (or someone who
  can book for the student), CLG's front desk and admins can ask, and only
  for a tutor linked to that student (current or future match, a waiting
  change of tutor, or a session in the last 60 days or still to come). Other
  families are refused with "Student not found". Picked times can only be
  added to the family's own open request, once.
- **Child safety (SA, WWCC and RRHAN-EC)**: no times show for a tutor whose
  checks have lapsed for the student's state, an inactive tutor, or a pair
  that is blocked.
- **Employment (tutor contracts and awards)**: times past the tutor's weekly
  maximum hours are not shown. Travel between home sessions is not checked,
  so the tutor or CLG checks it before offering an in-person time.
- **UK and EU later**: the same minimisation meets UK GDPR and the Age
  Appropriate Design Code's data minimisation standard.
