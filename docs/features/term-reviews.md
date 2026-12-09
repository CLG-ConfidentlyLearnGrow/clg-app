# Term reviews and monthly summaries

Part 4 of progress tracking (phase 2 of the research brief: https://claude.ai/artifact/UvGuihmTC7xyH9XHrjLbLt).

## What it's for

The brief calls the term review "the moment parents decide to stay or leave". CLG already asks families about next term two weeks before it ends (four weeks for terms 1 and 3). The term review gives that question substance: what the student can do now that they couldn't at the start of term, and what comes next. The monthly summary keeps families in the picture between reviews, with no extra tutor time.

## What the evidence says

- **Feedback** (+6 months, EEF Toolkit): useful feedback says where the learner is going, how they are going and where to next (Hattie and Timperley, cited from memory). The review has exactly those parts: the goals with skills at the start of term and now, how the term went, and the focus for next term.
- **Parental engagement** (+4 months, EEF): personalised messages about progress and next steps work; generic reports don't. The review is written by the student's own tutor to the family, and includes one thing to practise over the holidays.
- **One to one tuition** (+5 months, EEF): works best when it is monitored and adjusted. The tutor's recommendation (continue, change focus, more or fewer sessions, a break) turns the review into a decision point.
- **Stanford NSSA high-impact tutoring**: oversight of tutor quality. Every review is checked by CLG before the family sees it.
- **Tutor workload** (EEF warns feedback's cost is staff time): the app fills in each goal's skills at the start of term and now, so the tutor writes only three short parts. The monthly summary is written by the app.

## How the design follows the evidence

- **When**: three weeks before a term ends, a draft review is made for each student with a current tutor who had a session note that term. The tutor is told and asked to send it two weeks before the term ends.
- **Written by the tutor**: how the term went, the focus for next term, a recommendation and why.
- **Checked by CLG**: an admin approves it or sends it back with what to change.
- **Read by the family**: on the progress page, with the goals table. They can reply and tick "I'd like a call"; the reply goes to CLG's admins and the tutor together (no private tutor and family chats).
- **Monthly summary**: on the 1st, families get last month's sessions, skills moved up, goals reached, roadmap steps done, and what the student is working on now. Nothing is sent for a month with no sessions.

## How we'll know it works

- share of reviews sent by the tutor before the deadline, and sent back by CLG
- share of families who reply, and who ask for a call
- re-enrolment for next term (from scheduling's "same again" answers)

## Privacy and child safety

- `term_reviews` hangs off `students`, so the shared access rules and automatic deletion apply. Families see a review only once CLG has approved it. Tutors see their own reviews while they still teach the student; other tutors see none.
- All changes go through database functions; every change is in the audit log.
- No free-text fields invite health or diagnosis details; the form asks about learning only.
- The progress module reads scheduling's school terms and sessions but never writes them.
- Migration `20261029500200_progress_term_reviews.sql`; tests in `supabase/tests/progress_term_reviews.test.sql`.

## Changes, 2 Nov 2026

See [app-changes-2-nov-2026.md](app-changes-2-nov-2026.md) for the full brief.

- Term reviews are now an opt-in paid add-on (`term_reviews`), starting
  "off" until Carla sets a price. Only students with the add-on get a draft.
- Reviews follow each student's own study dates.
- The tutor writes the review. The form and the notice say not to put any
  student information into AI tools.
- Monthly summaries are removed (no new ones are made).

## Changes, 12 Nov 2026: paid reviews, offered to each family

Carla: no monthly summaries, and term reviews only when the family pays
for one. The offer comes towards the end of each term (end of semester for
tertiary students), or towards the end of the booked sessions when those
don't line up with term dates.

### How it works

- **Price**: a "Term review" item in Admin > Billing > Prices (charged once
  per review). It starts off at $0. Nothing is offered until the owner sets
  a price and ticks "in use". The old "Term reviews" add-on is removed
  (only if no student had been given it).
- **When**: the daily job offers a review 4 weeks before the end of the
  student's term, private school term or tertiary study period, if their
  bookings reach to at least 2 weeks before that end. If their last booked
  session isn't within 2 weeks of any term's end, the offer comes 4 weeks
  before that last session instead. Only students with a current tutor who
  has written a session note in the period are offered one, and not while
  the family is on hold for an unpaid invoice.
- **Who answers**: the parent who manages the student, or a student who
  manages their own account. They see the price (including GST if it
  applies) on the progress page and choose yes or no. No answer means no
  review and no charge. A "no" can change to "yes" until the end date.
- **CLG can answer for them** in Admin > Progress > Paid term review
  offers. Owner, operations and finance admins can give a review at no
  charge (for example on hardship).
- **On yes**: billing makes an invoice with one line ("Term review, Term 4
  2026, Cara") at the price the family saw, using any credit first. If the
  family has no billing account yet, admins are told to bill it by hand.
  The student's tutor gets a draft (the tutor with the most notes in the
  period, if there are several), due 2 weeks before the end, or 5 days
  after the yes if that's later. Checking and replying work as before.
- **Monthly summaries**: none are made, and old ones no longer show on the
  family dashboard.

### What the evidence says

- **Feedback** (EEF Teaching and Learning Toolkit, +6 months) and
  **parental engagement** (EEF, +4 months, strongest when personalised):
  the review keeps both, written by the student's own tutor. Asking first
  means reviews go to families who want them, which suits the EEF's
  caution that feedback costs staff time.
- **One to one tuition** (EEF, +5 months) works best when monitored and
  adjusted; timing the review to the student's real end (term or booking)
  keeps it a decision point at the moment the family decides what next.
- **Equity**: EEF guidance on the disadvantage gap warns that paid extras
  can widen gaps, so finance admins can give a review at no charge.
- Monthly summaries were app-written statistics, which the parental
  engagement evidence rates as less useful than personal messages; session
  updates after each note still go to families.

### Legal rules it touches

- **Australian Consumer Law**: the price shown is the total price
  including any GST (s 48), the family opts in themselves (nothing is
  pre-ticked, and silence is a "no"), and the invoice uses the price they
  were shown even if the price changes later. Add paid term reviews to the
  Client Terms before turning the price on.
- **Children's Online Privacy Code** (draft) and the APPs: offers and
  prices go only to the paying adult (a managing parent, or a student who
  manages their own account), never to a child who is managed by a parent,
  and never to tutors (Carla's 12 Nov rule that tutors see no financial
  information). No new personal information is collected.
- **Records**: offers are deleted with the student under the retention
  rules; the invoice stays for 7 years for tax, like session invoices.
  Every change is in the audit log.
- Keep in mind for later: UK and EU cooling-off rules for services bought
  online (14 days) before offering this outside Australia.

### Files

- Migration `supabase/migrations/20261113900100_paid_term_reviews.sql`.
- Tests `supabase/tests/progress_term_review_offers.test.sql` (and updates
  to the term review, study plan add-on and billing tests).

## Changes, 19 Nov 2026: tutors paid for term reviews, after training

Carla: term reviews are "paid at the tutor's rate (the tutor also needs to
have completed the corresponding modules)". A review takes about 1 hour.

### How it works

- When CLG approves a term review, the tutor gets a **Term review** pay
  line: 1 hour at their tutor rate (school or tertiary, matching their
  latest session with the student), dated the day it was approved. It is
  added when pay is worked out (the daily run or **Work out pay**), once
  per review. With no tutor rate entered, it is added once one is.
- A tutor cannot send a review to CLG until they have finished the
  published modules marked as needed before term reviews (modules 24 and
  25). They can save a draft at any time. Since 18 Nov those modules are
  assigned to the tutor automatically, due the day before the review.
- The time is fixed at 60 minutes in
  `private.billing_term_review_minutes()`.

### What the evidence says

- Written feedback to families works best when it is specific, tied to
  goals and gives a clear next step (EEF *Teacher Feedback to Improve Pupil
  Learning*; AERO formative assessment guidance). Requiring the term review
  modules before the first review, and paying the writing time, supports
  tutors to take the time to do that well.

### Legal rules it touches

- **Fair Work Act 2009 and the awards**: writing a term review is work CLG
  asks for, so it is paid at no less than the award rate (the pay line is
  flagged if a rate is under the award). Pay goes only through Xero
  Payroll. Carla's 12 Nov rule that tutors see no family financial
  information is unchanged: tutors see their own pay line, never the
  family's price.
- **Privacy (APPs)**: the pay line note holds only the student's first
  name and the term, which Finance admins already see on session lines.

### Files

- Migration `supabase/migrations/20261122300100_term_review_pay.sql`.
- Tests `supabase/tests/billing_term_review_pay.test.sql`.

## Changes, 9 Dec 2026: end-of-year reports and the Check queue

Asked for in Carla's notes of 3 Dec 2026 ("your check queue for term
reviews and end-of-year reports"; plan approved the same day). Migration
`20261209200100_check_queue_end_of_year.sql`.

- **End-of-year report.** A review whose term ends in November or December
  (Term 4 at school, the second semester at university or TAFE) is called
  an "End-of-year report" for the family, the tutor and CLG. It is still
  written, checked and paid in the same way. The tutor guide asks for a
  look back over the whole year as well as the term. Evidence: the EEF
  feedback guidance says feedback should show where the learner is going,
  how they are going and where to next; a yearly look back gives families
  that bigger picture before the next school year
  ([EEF: feedback](https://educationendowmentfoundation.org.uk/education-evidence/teaching-learning-toolkit/feedback)).
  This works for Australian school years. For the UK or EU (later), the
  last term would need to be set per country.
- **Check queue.** One page for the owner and operations admins lists every
  review waiting to be checked, oldest first, with how long it has waited,
  plus the reviews sent back and waiting for the tutor. The Check queue tab
  shows how many are waiting, and the Progress number no longer counts
  them (so they are not counted twice). Families still see a review only
  once CLG approves it (database access rule, unchanged).
- **Legal.** No change: the review is a written opinion about a child's
  learning, seen only by the family, the student, the tutor and CLG's
  admins (Privacy Act, APPs; Children's Online Privacy Code).

## Changes, 10 Dec 2026: the family chooses a Term 4 review or a yearly review

Carla, 10 Dec 2026: "The client chooses whether it is a term 4 report, or a
year report - these are different amounts of work, so are different costs."
Migration `20261210100100_yearly_review_choice.sql` (replaces the date rule
above).

- **The choice.** When the offer is for a term or study period ending in
  November or December, and the **Yearly review** price (Billing, Prices,
  $220 to start) is in use, the family chooses: a **Term 4 review** (term
  review price, $120 to start), a **yearly review**, or no thanks. Both prices
  are shown and kept on the offer, so the family pays what they saw. The
  offer notice says a yearly review is available.
- **End-of-year report.** Only a yearly review is called an "End-of-year
  report". It is invoiced at the yearly price, the tutor's notice says it
  covers the whole year, and it goes through the same Check queue.
- **Tutor pay.** 2 hours for an approved yearly review, 1 hour for a term
  review (`private.billing_year_review_minutes`), because a yearly review
  takes longer to write.
- **Evidence.** EEF feedback guidance: feedback should show where the
  learner is going, how they are going and where to next. A yearly look
  back gives families the bigger picture before the next school year; a
  term review gives a shorter, cheaper check. Giving the family the choice
  matches the review to what they need.
- **Legal.** Australian Consumer Law: the family sees both prices before
  choosing and is charged the price shown. The family terms need wording
  for the yearly review (with the other add-ons). Privacy is unchanged.
- **School learning plans.** Families (or a student who manages their own
  account) can upload a **School learning plan** under Work and reports,
  like school reports. Tutors cannot upload this kind.
