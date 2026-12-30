# Time off with online tutoring

Asked for by Carla, 30 Dec 2026: "When tutors take time off, they need to
tick if it is complete all time off, or if they are still available to do
online tutoring during that time - can either be with the same availability
or different availability to their usual."

Part of the scheduling module (it owns `away_dates`, sessions and the session
checks). Migration
`supabase/migrations/20261230600100_away_online_tutoring.sql`; tests in
`supabase/tests/scheduling_away_online.test.sql`.

## What it is for

Before this change, any tutor away date was treated as "no sessions at all
that day". A tutor on a holiday interstate, or home but unable to travel,
who could still tutor online had no way to say so. Every session on those
days went to CLG's admins to rebook or cancel, so students lost sessions
they did not need to lose, and admins did work they did not need to do.

## What the evidence says

- **One to one tuition** (EEF Teaching and Learning Toolkit, about +5
  months): impact is highest when sessions are regular and sustained, with a
  consistent tutor. Keeping a student's sessions going with the same tutor
  through the tutor's time off keeps the weekly rhythm and the planned
  sequence of learning.
- **Online tuition works** (EEF evaluation of the National Online Tutoring
  Pilot, 2021, and the earlier EEF online tuition pilot): pupils, teachers
  and tutors reported online tutoring as a workable way to deliver tuition,
  and the evaluation found it could be delivered at scale with good
  engagement. The evidence is weaker than for in-person tutoring, so this
  feature keeps a session online only when it was already online, or when
  the family agrees to switch. See
  [EEF online tuition pilot](https://educationendowmentfoundation.org.uk/projects-and-evaluation/projects/online-tuition-pilot)
  and [National Online Tutoring Pilot findings](https://educationendowmentfoundation.org.uk/news/eef-publishes-findings-from-independent-evaluation-of-national-online-tutoring-pilot).
- **Dosage** (Stanford National Student Support Accelerator, high-impact
  tutoring): benefits depend on students actually receiving the planned
  number of sessions. Fewer cancelled sessions means more of the planned
  dose.

## How the design follows the evidence

- When a tutor adds their own away dates, they must answer **Is this full
  time off?**: **Yes, full time off: no tutoring at all**, or **No, I am
  still available for online tutoring**.
- If still online, they choose **In my usual online times (from Hours and
  availability)**, or **In different times** and enter a day, a start and
  an end for each weekly time (up to 21), on the quarter hour.
- Online sessions that fit those times stay booked as normal. Nothing about
  them reaches the family, so their week is undisturbed.
- Sessions in person, or online sessions outside those times, go to the
  admin list as before. The admin notice and list show the tutor's online
  times, so CLG can offer the family an online session with the same tutor
  first, before another time or another tutor.
- New weekly bookings, one-off sessions, make-up times and moved sessions
  all use the same rule: an online session inside the tutor's online times
  is allowed during their time off; anything else is not. A family's make-up
  free times include the tutor's different online times.
- A family's or student's own away dates are unchanged: they still cancel
  sessions straight away.

## How we will know it works

- The number of sessions listed under **Sessions during tutor away dates**
  per tutor time off entry (it should fall when tutors tick online).
- Sessions kept during tutor time off, compared with sessions cancelled for
  tutor time off (from `cancel_reason_kind = 'away'`).

## Privacy, child safety and legal rules

- **Data held**: whether the tutor is still tutoring online, and the weekly
  times. Only the tutor and CLG's admins can see them (row level security on
  `away_online_times` follows `away_dates`). Families never see a tutor's
  time off or reason, only the outcome for their own sessions. No new
  personal information about children is stored. (Privacy Act, APP 3 data
  minimisation, and the Children's Online Privacy Code when it starts.)
- **Child safety**: online sessions during time off are ordinary online
  sessions. They use the CLG app's Teams session links, and the tutor's
  checks (WWCC and RRHAN-EC for the learner's state) still apply. A tutor
  whose checks lapse still has their sessions hidden, as before.
- **Employment (Fair Work Act 2009)**: working during time off must be the
  tutor's free choice, so the app never assumes it: full time off is a
  real choice and nothing is ticked for them. For part-time and full-time
  tutors on paid annual leave, hours they choose to work are paid as work,
  not as leave, and should not be taken from their leave balance. Fair Work
  says an employee should not be required to work or be on call while on
  annual leave. Casual tutors have no paid leave, so this is simply their
  availability. CLG should confirm with its lawyer how worked hours during
  approved annual leave are recorded in Xero.
  See [Fair Work: on call during annual leave](https://www.fairwork.gov.au/tools-and-resources/library/K600127_Can-an-employee-be-on-call-during-annual-leave-)
  and [Fair Work: taking annual leave](https://www.fairwork.gov.au/leave/annual-leave/taking-annual-leave).
- **Tutoring from another place**: a tutor working online while travelling
  overseas raises tax, work rights and privacy (APP 8) questions. Not
  handled by the app; CLG should ask tutors to tell CLG first if they plan
  to tutor from outside Australia.
- **Time zones**: online times are Adelaide time, like the rest of
  **Sessions**, and are compared with the session on the student's clock,
  in the same way as usual availability.

## Asking in-person families to go online (added 30 Dec 2026)

Carla, 30 Dec 2026: "If tutors say away but still available online, a
request gets sent to their current in-person students to agree to online
sessions or agree to the cancellation and give them a space to ask for a
different time (only after they say no to the online tutoring with the same
tutor)." Migration
`supabase/migrations/20261230900100_away_online_ask_families.sql`; tests in
`supabase/tests/scheduling_away_online_ask.test.sql`.

- **Evidence**: the same tutor at the same time keeps the routine and the
  tutoring relationship, which the EEF and the National Student Support
  Accelerator both link to impact (see above). Asking first, rather than
  switching a child online without a yes, respects that online is not the
  right fit for every learner, and keeps the family in the decision
  (EEF parental engagement guidance: specific, easy-to-act-on asks).
- **Who is asked**: each in-person session (library, home or school) on the
  tutor's time off whose same day and time fits the tutor's online times,
  when it is far enough away to answer (24 hr answer-by time plus at least
  12 hr to answer). Other sessions go to CLG's list as before.
- **The two steps**: "Yes, online with the same tutor" turns it into an
  online session at the same time (the Teams job adds the link). "No, not
  online" opens the second step: cancel with no charge, with an optional box
  to ask for a different time, which goes to CLG's Requests list.
- **No answer** (Carla chose 30 Dec 2026): 24 hr before the session it is
  cancelled with full credit, the family is told and can ask for another
  time, and CLG is told. This matches the existing rule that a change still
  waiting 24 hr before a session cancels it with full credit. The 24 hr
  uses the same "change waiting" setting.
- **Credit and pay**: cancellations here count as cancels for the tutor's
  time off from when the time off was entered, so the family always gets
  full credit and the tutor is not paid for the session.
- **Privacy and child safety**: the family is told only that the tutor is
  away, never the tutor's reason. The question and answer are seen only by
  the family, the tutor and CLG's admins. A session is never moved online
  without a yes from the family (a parent, or the student with their own
  login), so a parent can still say no for a child who should not be online.
