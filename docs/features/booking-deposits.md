# Booking deposits

Asked for by Carla on 3 Dec 2026 (her app change notes and pricing document,
section 5; plan "App changes from Carla's notes", approved the same day).
Built in migration `20261204100100_booking_deposits.sql`.

**Switched off** until Carla sets **Booking deposits from** in Billing,
Prices and settings. It stays off until the family terms include the
deposit and the lawyer has checked that wording.

## 1. What it is for

CLG's evening spots are limited. Without a deposit, a family can hold a spot
and then drift away, which leaves a tutor with an empty slot that another
student on the waiting list could have had. Carla's rules:

- Families on weekly, monthly or per term plans pay a booking deposit when a
  new student's first booking is confirmed.
- It equals **2 weeks of that student's sessions**, so it grows with session
  length (the number of weeks is a setting, 1 to 4).
- CLG **holds it as credit and uses it for the last 2 weeks** of sessions,
  so it is not an extra cost for families who stay.
- CLG **keeps it if the family stops with less than 2 weeks' notice**.
- **Yearly packages** (Student Success Program) keep their own $500 deposit,
  so program students never pay this one.

## 2. What the evidence says

- **Regular, sustained sessions matter.** The EEF Teaching and Learning
  Toolkit rates one to one tuition as high impact, with the best results
  from regular sessions over a sustained period
  ([EEF: one to one tuition](https://educationendowmentfoundation.org.uk/education-evidence/teaching-learning-toolkit/one-to-one-tuition);
  [E4L: one to one tutoring](https://evidenceforlearning.org.au/education-evidence/teaching-learning-toolkit/one-to-one-tutoring)).
  A small commitment at the start encourages families to keep a steady
  routine, and the notice period lets the tutor end well (a planned last
  session, a summary of progress and next steps) instead of stopping
  suddenly.

## 3. How it works

1. **Taken.** The daily billing run looks for students whose first booking
   was confirmed on or after the start date. It makes one invoice (kind
   "deposit", GST-free, like the curriculum tutoring it pays for) for 2
   weeks of that student's booked sessions at the family's own rates. It is
   due within 3 days, or the day before the first session if that is
   sooner. The person who pays gets an app notice explaining how it works.
   Students already with CLG before the start date never pay it.
2. **Paid and held.** It is charged like any invoice. An overdue deposit
   puts the family on hold in the same way as an overdue session invoice
   (with the usual 48-hour warning before any session is cancelled). Once
   paid, CLG holds it.
3. **Used.** When 2 weeks or less of the student's booked sessions are left
   (and no new booking is waiting for an answer), it becomes credit. The
   daily run does this before invoices are built, so the credit comes off
   the invoice for those last sessions.
4. **Kept.** If the family stops a booking early (Stop booking) and the
   first session they gave up was less than 2 weeks away, CLG keeps the
   deposit. The person who pays is told why, and the owner and Finance
   admins get a notice.
5. **Returned.** If CLG or the tutor ends the sessions, it all comes back as
   credit.
6. **Cancelled.** If the sessions stop before the deposit is paid, the
   deposit and its invoice are cancelled, so the family is never charged.

If a deposit becomes credit but the student's remaining sessions are
already invoiced (for example a per term family whose last term is already
paid), the owner and Finance admins are asked to refund it or keep it for
the family's next invoice.

In Xero the deposit invoice goes in already approved (like Student Success
Program invoices). When it becomes credit, a credit note is made and applied
to the next invoice, as with other credits.

## 4. Legal notes

- **Australian Consumer Law: unfair contract terms.** Since 9 November 2023
  unfair terms in standard form consumer contracts are illegal and can
  attract penalties. A deposit is generally acceptable when it is a
  reasonable amount for securing the service. Keeping it should match a
  real loss to CLG (the tutor's held spot for the notice period). Two weeks
  of sessions, kept only when less than 2 weeks' notice is given, is
  designed to be proportionate. **The family terms wording needs lawyer
  review before the deposit is switched on.**
- **Consumer guarantees.** If CLG cannot provide the sessions, the family
  gets the deposit back (as credit, or as a refund where the law requires),
  which the "returned" step and the refund notice to Finance cover.
- **Transparency.** The family terms must explain the deposit, how it is
  used and when it is kept before any family is charged. The app tells the
  person who pays at each step.
- **Privacy.** Only the person who pays and CLG's owner, operations and
  Finance admins can see deposits (database access rule). Tutors never see
  them.
- **UK and EU (later).** The UK Consumer Rights Act 2015 and the EU Unfair
  Contract Terms Directive treat deposits in a similar way: they must be
  fair and clearly explained, and a deposit kept must not be a penalty.

## 5. Not included (yet)

- A second subject added while a deposit is held does not raise the
  deposit. It still equals 2 weeks of the sessions booked when it was taken.
- If a family answers "book again" after the deposit has already become
  credit for their last sessions, a new deposit is taken for the new
  booking.
