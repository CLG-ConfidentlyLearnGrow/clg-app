# Dashboard measures (Reports: Sessions and Right now)

Asked for by Carla on 3 Dec 2026 (her app change notes, "Measuring
(dashboard)"). Plan approved by Carla on 4 Dec 2026. Built in migration
`20261204200100_report_sessions_right_now.sql`, on the Reports module
([reports.md](reports.md)).

## 1. What it is for

Carla wants to see, in one place, how sessions are going and whether CLG has
room to grow:

- **Sessions part of every report** (any dates): sessions moved with Move
  this session, per student and per tutor, and who asked; no-shows and late
  cancels (under 2 hours) per student; summaries written within 24 hours and
  next-session plans saved with them, per tutor.
- **Right now card**: students with sessions in the next 4 weeks, Student
  Success Program places left (10 to start), each tutor's booked hours a week
  against their most hours, and overdue payments (owner only).

Drafting hours against caps, package hours used and left, and add-on sales
are added later, with the add-ons shop and drafting caps that hold them.

## 2. What the evidence says

- **Regular sessions matter.** The EEF Teaching and Learning Toolkit rates
  one to one tuition as high impact, with the best results from regular,
  sustained sessions
  ([EEF: one to one tuition](https://educationendowmentfoundation.org.uk/education-evidence/teaching-learning-toolkit/one-to-one-tuition);
  [E4L: one to one tutoring](https://evidenceforlearning.org.au/education-evidence/teaching-learning-toolkit/one-to-one-tutoring)).
  Counting moves, no-shows and late cancels per student shows early which
  students are losing regular sessions, so CLG can talk with the family.
- **Timely feedback works best.** The EEF's guidance on feedback says it
  should be timely and specific
  ([EEF: feedback](https://educationendowmentfoundation.org.uk/education-evidence/teaching-learning-toolkit/feedback)).
  Summaries within 24 hours (with a plan for next time) is the measure of
  that, per tutor.

## 3. Definitions

- **Moved**: a Move this session offer that was agreed in the period
  (counted on the day it was agreed). Who asked is the side that offered.
- **No-show**: a session in the period marked as a no-show.
- **Late cancel**: a session in the period cancelled under 2 hours before it
  started, by the family (tutor late cancels are counted separately).
- **Summary on time**: a summary saved within 24 hours of the session
  ending. Sessions whose 24 hours are not up yet are not counted.
- **Plan on time**: a next-session plan saved with that summary within 24
  hours.
- **Tutor hours booked**: confirmed bookings running now or starting within
  4 weeks, against the tutor's most hours a week (or their available hours
  if no most is set).
- **Overdue payments**: unpaid invoices past their due date, what is still
  owed on them, and families on hold. Owner (and Finance) only.

Reports made before 4 Dec 2026 do not have the Sessions part. Making a new
report for the same dates shows it.

## 4. Legal notes

- **Privacy (APPs 6 and 11).** The figures are for running CLG's service.
  Reports are seen only by the owner and Operations admins (database rule),
  and money only by the owner. Per student names appear only in reports,
  which follow the existing retention rules for reports.
- **Children's Online Privacy Code.** No new data is collected; the figures
  are worked out from records CLG already holds for delivering sessions.
- **Tutors.** Per tutor summary counts are for supporting tutors (the
  summary is paid work time), not for discipline without a conversation.
