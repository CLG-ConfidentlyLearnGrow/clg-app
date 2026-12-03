# Add-ons shop

Asked for by Carla on 3 Dec 2026 (her app change notes: "Add-ons bought in
the app ... Paid add-ons added to the client profile automatically; removed
if payment stops"). Plan approved on 4 Dec 2026 with Carla's change: ongoing
add-ons are paid on their own (weekly, per term or yearly), separately from
tutoring, and a family with no tutoring can buy them too. Prices come from
section 11 of Carla's pricing document. Built in migration
`20261204300100_add_ons_shop.sql`.

**Switched off** until Carla sets **Add-ons shop from** in Billing, Prices
and settings, once the family terms include add-ons.

## 1. What it is for

Families often want more than the weekly session: feedback on a draft, a
practice exam, help choosing subjects, or something to work on at home. Today
these are arranged by email and invoiced by hand. The shop lets the person
who pays buy them in the app, pays for them the same way as everything else,
and gives access to ongoing add-ons automatically while they are paid.

| Add-on | Kind | Price to start |
|---|---|---|
| Drafting feedback, 1 hour | One-off | $95 |
| Drafting feedback, 5-hour block | One-off | $400 |
| Termly review | One-off | $120 |
| Yearly review | One-off | $220 |
| Subject selection support | One-off | $175 |
| Holiday pack (one / all four) | One-off | $35 / $120 |
| Practice exam with tutor comments (one / three) | One-off | $120 / $330 |
| Study plan | Ongoing | $25 a week, $230 a term, $850 a year |
| Materials access (per subject) | Ongoing | $20 a week, $180 a term, $640 a year |
| Weekly question sheets | Ongoing | $10 a week, $90 a term, $320 a year |
| Things to do at home | Ongoing | $10 a week, $90 a term, $320 a year |

Every price is a line in Billing, Prices, with its own GST setting (off to
start; curriculum support is GST-free, so Carla decides each one). Study
plans are free for everyone at the moment, so the shop does not sell them
until Carla changes the study plans add-on to paid.

## 2. What the evidence says

- **Feedback on drafts and practice under exam conditions.** The EEF
  Teaching and Learning Toolkit rates feedback as one of the highest impact
  approaches (around +6 months), especially specific feedback on the task
  and how to improve it
  ([EEF: feedback](https://educationendowmentfoundation.org.uk/education-evidence/teaching-learning-toolkit/feedback);
  [E4L: feedback](https://evidenceforlearning.org.au/education-evidence/teaching-learning-toolkit/feedback)).
  Drafting feedback and marked practice exams give exactly that.
- **Practice at home.** Homework has a moderate positive effect for
  secondary students when it is linked to class learning and the feedback
  is clear ([EEF: homework](https://educationendowmentfoundation.org.uk/education-evidence/teaching-learning-toolkit/homework)).
  AERO's guidance on spaced and retrieval practice supports short, regular
  practice over time ([AERO: spacing and retrieval practice](https://www.edresearch.edu.au/)).
  Weekly question sheets and things to do at home are designed this way.
- **Planning and self-regulation.** Metacognition and self-regulation
  (planning, monitoring and reviewing learning) rate highly in both toolkits
  ([E4L: metacognition and self-regulation](https://evidenceforlearning.org.au/education-evidence/teaching-learning-toolkit/metacognition-and-self-regulation)).
  Study plans and termly reviews support it.
- **Parental engagement.** Supporting parents to help with learning at home
  has a positive effect
  ([EEF: parental engagement](https://educationendowmentfoundation.org.uk/education-evidence/teaching-learning-toolkit/parental-engagement)).
  Holiday packs and things to do at home give families a clear way to help.

## 3. How it works

1. **Buying.** In Billing, the Add-ons card lets the person who pays (or an
   extra payer who shares the invoices) choose a student, an add-on and, for
   ongoing ones, how often to pay. Materials need a subject. A family needs
   billing set up (plan chosen and terms agreed) but no tutoring.
2. **One-off.** One invoice (kind "add_on") is made straight away, due and
   charged that day from the saved card or bank account. Once it is paid,
   the owner and operations admins get an "Add-on to deliver" notice. They
   arrange it and choose **Mark delivered** on the Add-on orders card
   (Billing, Invoices).
3. **Ongoing.** The first period is invoiced straight away:
   - **Weekly**: 7 days from the day it is bought.
   - **Per term**: to the day before the next term starts, so it covers the
     holidays after the term (from the student's state's school term dates).
     Bought part way through a term, it costs the weekly price for the weeks
     left, never more than the term price.
   - **Yearly**: 12 months.
   Once paid, the add-on is added to the student's profile (the shared
   add-ons list) up to the last paid day. It is added straight away when
   the payment comes in.
4. **Renewing.** The daily billing run makes the next period's invoice 7
   days before the paid period ends (2 days for weekly), due on the day the
   new period starts. The person who pays gets a notice saying when and how
   much.
5. **Payment stops.** Access ends on its own at the end of the last paid
   period. If an invoice is still unpaid 14 days after it was due, the
   add-on ends, the invoice is cancelled, and the person who pays is told.
   An add-on invoice never puts tutoring on hold.
6. **Cancelling.** The person who pays can cancel at any time. An ongoing
   add-on stops at the end of the period already paid for, and an unpaid
   invoice for a later period is cancelled. An order not yet paid is ended
   and its invoice cancelled.
7. **Already included.** A student who already has the add-on with no end
   date (for example from the Student Success Program, or given by an admin)
   cannot buy it again, and the shop never changes that access.

Invoices go to Xero already approved, with the reference "Add-on".

## 4. Legal notes

- **Australian Consumer Law: total price (s 48).** Each price shown is the
  full price for that period, including GST where it applies.
- **Subscriptions and unfair contract terms.** Since 9 November 2023 unfair
  terms in standard form consumer contracts are illegal. Ongoing add-ons
  renew automatically, so the shop: says so before buying, gives a notice
  before every renewal with the date and amount, lets families cancel in
  the app at any time without contacting CLG, and stops charging at the end
  of the period already paid for. The Treasury's 2024 to 2025 consultation
  on unfair trading practices (including subscription traps) points the
  same way. **The family terms need wording for add-ons (renewal, cancel at
  any time, no refund for part of a paid period except where the law
  requires, delivery of one-off add-ons) and lawyer review before the shop
  is switched on.**
- **Consumer guarantees.** If CLG cannot deliver a one-off add-on, the
  family is entitled to a remedy (credit or refund). Admins can cancel or
  credit invoices as usual.
- **Privacy (Privacy Act, APPs; Children's Online Privacy Code).** Orders
  show only the student's name and what was bought. The database lets only
  the person (or people) who pay and CLG's admins read them. Tutors never
  see them.
- **UK and EU (later).** The UK Digital Markets, Competition and Consumers
  Act 2024 brings in subscription rules (reminders before renewal, easy
  exit), and the EU Consumer Rights Directive gives a 14-day cooling-off
  period for distance contracts. Both would need checking before selling
  outside Australia.

## 5. Not included (yet)

- **Drafting hours balance.** Each drafting add-on records its hours
  (60 or 300 minutes) so the drafting caps for Student Success yearly
  packages (next in this list of changes) can add them to the student's
  drafting balance.
- **Materials per subject.** Materials access is added per student; the
  materials library does not yet limit what is shown by subject. That comes
  with the materials access feature.
- **Price changes for running add-ons.** A new price applies from the next
  renewal invoice. The family is told the amount in the renewal notice.
