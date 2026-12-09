# Billing: invoices, payments, credits and pauses

Requested by Carla, 2026-10-26 and 2026-10-27. Full research brief (Xero, Stripe, awards, legal): [Billing and Xero: research brief](https://claude.ai/artifact/LfkL2QsPEmcUT56gm1XJCN). This file is the short version kept with the code.

## What it's for

CLG bills families in advance for tutoring. Today that is done by hand in Xero, with payments split across Stripe, GoCardless and direct deposit. The billing module builds each family's invoice from the sessions the scheduling module books. It charges the family's saved card or bank debit on the due date. It pauses and restarts support on its own when an invoice is overdue. Xero stays the official accounts system.

## What it does

- **Prices.** A price list where each price has its own GST setting. School tutoring is $95/hr and tertiary is $115/hr, both GST-free (Carla's position: curriculum tutoring). Non-curriculum support carries GST and stays off until a price is set. Existing families keep their old rate ($80, $85 or $95) as a "kept rate" on their family.
- **Plans.** Weekly (card only), monthly, per term (with separate holiday invoices) or upfront. Automatic payment is required for weekly and monthly.
- **Invoices.** One invoice per family per period, one line per session. Each line shows the day, date, time, the student's first name and the subject; the tutor's name is off by default. Sessions are charged in half-hour steps with a 1 hr minimum. A session is never on two live invoices.
- **When.** Weekly and monthly invoices are due 4 days before the first session and go out 1 week before that. Per term and upfront invoices are due 1 week before and go out 2 weeks before that. A bank debit is taken on the due date or 4 business days before the first session, whichever is earlier, so it clears in time.
- **Pilot approval.** Invoices go to Xero as "Awaiting approval" until Carla approves them. A setting switches this to sending automatically after the pilot.
- **Bank-debit discount.** Families paying by bank debit get half of what CLG saves in fees, worked out on each invoice from fee settings.
- **Credits, not refunds.** Cancelling more than 24 hr ahead gives full credit, 24 hr to 2 hr gives 50%, and under 2 hr or a no-show gives none. When CLG or the tutor cancels, the family always gets full credit. Credit comes off the next invoice automatically, whatever the service.
- **Pauses.** A family is paused when an invoice sent to them is past its due date and unpaid, or a payment fails. A bank debit still processing doesn't count. A pause covers every child in the family. Tutors are told when sessions go on hold and when they're back on, with no money details. Paying lifts the pause straight away. Scheduling stops new bookings while a family is paused (`private.billing_family_paused`).
- **Override.** Only the owner can lift a pause without payment (a setting can extend this to admins later, for example Lauren). An override needs a reason and a date: the new due date, or the next payment of an agreed plan. If that date passes unpaid, the pause comes back.
- **Built for later.** Prices can be marked for self-signup and carry a trial (days, sessions, trial price), and can be tied to a program. Those are switched off until pricing is decided.

- **Credits in Xero.** Each credit (cancellation, tutor's day off, goodwill) becomes a credit note on the family's Xero contact. When an invoice uses credit, the app applies those credit notes to it in Xero once it is approved, so the invoice shows the full sessions and the credit sits beside it for the accountant.

## Tutor and staff pay (added 2026-10-28)

- **Paid through Xero Payroll only.** Tutors and staff are never paid through Stripe (Carla, 2026-10-29). Stripe is only for family payments. The app sends pay to Xero Payroll as draft timesheets, and Carla pays wages from a Xero pay run.

- **Rates.** Admins enter up to three hourly rates per person (school tutoring, tertiary and other tutoring, admin) and their employment type (casual, part-time, full-time).
- **Pay lines.** Pay comes from the confirmed worked time on each session (scheduling's sign on and sign off). A tutor who starts late is paid the time worked; a student who is late doesn't change the tutor's pay.
- **Late cancels and no-shows.** Before the tutor has signed on: 50% of the session or 1 hr, whichever is less (CLG's own rule). After the tutor has signed on: the time they had to be there. A tutor's own cancellation is unpaid.
- **Casual minimum (switched off for now).** Carla asked on 2026-10-28 to turn this off for now and back on next year; it is a setting (Pay period and casual minimum, owner only), and the pay screen warns while it is off. When on: casual staff get at least 2 hr pay for each day they attend work, online included (Miscellaneous Award MA000104 cl 11.2; Post-Secondary Award MA000075 cl 11.4). The app adds a top-up line for a short day. Admin hours count towards the 2 hr. Late-cancel pay alone isn't a day at work.
- **Staff log their own admin hours (added 2026-10-29).** Anyone with an admin pay rate logs the day, hours and what they were for on their My pay page (two-step login, up to 60 days back). An admin approves or declines each entry on the Tutor pay screen; nobody but the owner approves their own hours, and a decline needs a reason the staff member can see. Approved hours become admin pay lines, so tutoring and admin pay go to Xero Payroll together on one draft timesheet per person and are paid in one Xero pay run. This keeps a time record made close to the work, which supports the Fair Work Act record-keeping rules (s 535, Fair Work Regulations 3.33: hours worked by casual and part-time staff). Tested in `supabase/tests/billing_staff_hours.test.sql`.
- **Award check.** Award minimum rates (from 1 July 2026) are settings, updated each 1 July. Any line paying under the minimum for that person's employment type is flagged in red. The seeded levels (Miscellaneous L1, MA000075 tutor/instructor, Clerks L1 Y1) need an employment adviser's confirmation.
- **Xero Payroll.** Each pay period (weekly by default; must match Xero's pay calendar), admins send each person's lines to Xero Payroll as a draft timesheet, one earnings rate per kind of work. Carla checks and approves in Xero, which handles super (Payday Super from 1 July 2026) and Single Touch Payroll. Part-time staff paid a fixed weekly pattern still need their pattern hours entered in Xero.
- **Privacy.** Staff see only their own rates and pay (with two-step login); only admins see everyone's. Families never see pay.

Pay rates per role (2026-11-03): on Admin > Billing > Staff pay, each person shows only the rates for roles they hold. Tutors get a school and a tertiary rate, and admins get an admin rate. Each rate has its own Xero earnings rate. A rate for a role someone no longer holds is kept, not wiped. Pay for a role is only worked out once its rate is entered.

Tutoring work and guaranteed hours (2026-11-05, Carla): work tied to tutoring that isn't a session (lesson prep, materials, marking, tutoring admin) belongs to the tutor role under the tutoring award, so it's paid at the tutor rate. General office work is the admin role (Clerks award).
- When logging hours on My pay, staff choose "Tutoring work (not sessions)" or "Office admin". Only people with the admin role can log office admin, and every entry needs a short description.
- Tutoring work is paid at the school rate, or at the tertiary rate for tertiary-only tutors.
- Part-time and full-time staff can have agreed hours per week. Once a pay period ends, if sessions plus logged hours fall short, the app adds a "guaranteed hours" top-up for the owner or Finance to approve. Staff can't remove a top-up.
- One employment type per person (Carla chose this 2026-11-05).
- Migration: `20261105230100_billing_tutoring_hours.sql`. The award reading needs the adviser to confirm.

Session summary pay (2026-11-12, Carla): tutors are paid for time after each completed session to write the session summary (15 min now, maybe 5 later). The app adds a "Session summary" pay line at the tutor's rate for that session's level. The minutes come from the scheduling setting `summary_minutes`, which billing only reads; until that setting exists, it uses 15. Cancelled sessions and no-shows don't get summary time. Migration: `20261112230100_billing_summary_pay.sql`.

Award rates each year (2026-11-12, Carla):
- On Admin > Billing > Staff pay > Award rates, the owner or Finance uploads the new award minimums (a CSV file, or pasted lines) along with their start date, usually 1 July. Earlier years are kept.
- On the start date, the daily run raises any staff rate that is below the new minimum for that person's employment type, and logs the change.
- Work done before the start date is still paid at the old rate. Rates already above the minimum are left alone.
- Migration: `20261113230100_billing_award_rates.sql`.
- Legal: Fair Work Act and modern awards. Minimum rates change on 1 July after the Annual Wage Review. Check each year's figures on the Fair Work pay guides.

Summary and planning time (2026-11-12): the 15 min after each session is 5 min session summary plus 10 min planning the next session. The pay line now says "session summary and next session planning".

Invoice reminders (2026-11-12, Carla): when the app starts sending its own invoice reminder emails, Xero's invoice reminders must be turned off for those invoices, so families don't get both. Xero's reminders are switched on and off for the whole organisation (Xero > Invoice settings > Invoice reminders), so turn them off there when the app's reminders go live.

## Split payments between payers (added 2026-10-28)

- **What.** An admin can split a family's invoices between the bill payer and another parent or adult learner in the family, as whole percentages (for example 50/50 or 60/40). The bill payer pays what is left. Each invoice keeps the split it was made with, so changing the split only affects new invoices.
- **Paying.** Each payer saves their own card or bank debit in the app and is charged only their share on the charge date. A payer who hasn't set up automatic payment pays their share by link. If any payer uses bank debit, the charge date allows for it to clear in time. The bank-debit discount still depends on the bill payer's saved method, as before, and is shared in the same proportion.
- **One invoice.** The invoice stays one invoice, with one set of session lines and one Xero invoice addressed to the bill payer. Each payer's payment is recorded against it in Xero. The invoice is paid when the shares add up to the total.
- **Pauses (updated 2026-11-02).** If part of an overdue invoice has been paid (for example one payer's share), sessions that payment covers go ahead, counting payments, credit and discount against the sessions in date order. The whole family goes on hold from the first session that isn't paid for. With nothing paid, the whole family goes on hold as before, unless an admin override is in force. This applies to any partly paid invoice, not only split ones.

### Why (research and practice)

- Regular sessions are what make tuition work (EEF Toolkit: one-to-one tuition, small group tuition; Evidence for Learning). A family where one parent pays for everything and the other is meant to pay them back is a common cause of late payment and gaps. Letting each payer pay their own share directly keeps sessions regular.
- Parental engagement works best when it is easy and specific for each parent (EEF guidance report, *Working with Parents to Support Children's Learning*). Each payer sees their own share and their own action, and nothing more.

### Privacy and legal notes

- **Separated parents.** Each payer sees only their own share, their own saved method and their own payments. They never see the other payer's card or bank details, contact details or payment history (Privacy Act APP 6 and APP 11). This matters where there are family violence concerns or parenting orders. The bill payer sees the split percentages; the second payer sees only that "another payer" pays the rest. Admins see both.
- **Who may share.** Only a parent linked to a child in the family, or an adult (18+) learner who is the family's only learner, can be added (an adult with brothers or sisters in the family can be named the main bill payer instead; see `sibling-privacy.md`). The database checks this (`billing_set_split`), and writes to the split tables are admin or server only. Tested in `supabase/tests/billing_split.test.sql`.
- **Tax invoice.** The Xero tax invoice is addressed to the bill payer. A second payer who needs a tax invoice in their own name (for example for a claim) needs a separate invoice, done by hand for now.
- **Terms.** The family terms are accepted once per family. A second payer should also read them; the terms should say that each payer is responsible for their own share and that an overdue share pauses the family's sessions. The lawyer review should cover this.

Not built yet (next steps): email and text messages (tutor notices and reminders are queued in the app, ready for when email sending is set up), NDIS and school funding.

## Families choose how often they pay (added 2026-11-02)

Carla found during testing that nothing asked a family how often they pay; only an admin could set it, and new families defaulted to weekly.

- The family's Billing page now asks "How often would you like to pay?" (weekly, monthly, per term, all upfront), with a plain note on each.
- A parent or adult learner can change it until CLG sends the first invoice; after that they contact CLG. Admins can still set it on Admin > Billing, which shows "Plan not chosen yet" for families who haven't picked.
- Weekly needs a card, so a family on bank debit can't switch to weekly.
- Families already invoiced keep their current plan. Migration: `20261103230100_billing_choose_plan.sql`.
- Invoices are still built for a family who hasn't chosen (using weekly). In the pilot they wait for approval in Xero, so an admin will spot it.
- Legal: choosing a plan before agreeing to terms supports informed consent under the Australian Consumer Law (clear payment terms before the contract).

## Why (education research)

- **Regular sessions matter.** One-to-one tuition adds about +5 months' progress on average. It works best as short, regular sessions over a set period, up to about ten weeks (EEF Teaching and Learning Toolkit; Evidence for Learning's Australian edition). A payment gap that stops sessions breaks that regularity. So the design favours automatic payment, invoices well ahead of time, and pauses that lift within minutes of payment.
- **Per term fits the evidence.** Paying per term matches the "set period" idea and has the lowest fees, so it can be offered first.
- **Parent effort stays light.** Families set up payment once and are charged automatically. That follows Carla's rule that parent support adds no work for busy parents, and the EEF's finding that parental engagement works when it is easy and specific.

## How we'll know it works

From the pilot, the app can report: sessions lost to payment pauses (aim close to none), how long pauses last (aim under 1 day), the share of families on automatic payment (aim most), invoices cancelled after sending (aim close to none), and admin time on billing each week (aim down from today).

## Privacy, security and legal notes

- **No card or bank numbers in CLG's systems.** Families enter them on Stripe's own pages and the app keeps only Stripe's reference (PCI DSS SAQ A). BECS direct debit agreements are hosted and emailed by Stripe.
- **Least child data.** Invoices show the student's first name and subject only. Xero and Stripe get the bill payer's name and email, never a child's school, needs or progress (Privacy Act APP 3 and 11; Children's Online Privacy Code, due by 10 December 2026). Stripe and Xero may hold data overseas: named in the privacy policy (APP 8).
- **Access rules in the database.** Parents (and an adult learner who is the family's only learner, or the named bill payer) see their own family's sent invoices, payments and credits. Students under 18 see only "on hold". Tutors see only on hold and back on notices for their own students. Only admins see billing across families. Payments, payment references and pauses are written only by the server. Tested in `supabase/tests/billing.test.sql`.
- **Signed messages only.** Stripe and Xero messages are checked against their signatures before the app acts, and each message is handled once. Each invoice has a one-off key so a retry can't charge twice.
- **Keys.** Stripe and Xero keys live in Vercel's secret settings. The app refuses a live Stripe key unless live payments are switched on, so testing can't charge real cards. The Xero sign-in is stored encrypted.
- **Tax invoices.** GST shown per line where it applies; invoices go through Xero, which adds CLG's ABN and "Tax invoice". Records kept at least 5 years (ATO); invoices stay when a family's learning records are deleted (the family name and line details are copied onto the invoice).
- **Consumer law.** No card surcharges (banned from 1 October 2026; discounts for bank debit are allowed). Families accept the terms in the app with the version and date recorded. Credits-not-refunds sits alongside the consumer guarantees: a refund is still owed where the law requires one. The family terms need a lawyer's check.
- **UK and EU later.** VAT, UK GDPR and strong customer authentication for cards (Stripe handles SCA).

## Changes, 2 Nov 2026

See [app-changes-2-nov-2026.md](app-changes-2-nov-2026.md) for the full brief.

- Drafting prices: $90 per hour (school) and $110 per hour (tertiary),
  GST-free, invoiced separately. Session prices stay $95 and $115.
- Admin hours are due by the day after the pay week ends. Late hours can
  still be logged and are flagged for the approving admin.
- Payment plans (per year, term, month or week) are for ongoing tutoring
  only.

## Changes, 12 Nov 2026: term review price item

A "Term review" price item (charged once) is added, off at $0 until the
owner sets it. When a family says yes to a paid term review, billing makes
an invoice with that one line, at the price the family was shown, using
credit first and the bank-debit discount as usual. An unpaid review
invoice counts like any other unpaid invoice. See
[term-reviews.md](term-reviews.md).

## Keeping Xero's employee records in step (Carla, 16 Nov 2026)

Xero Payroll holds each employee's record (employment type, ordinary hours, pay rates, start and end dates, tax and super). The app holds the same pay details so it can work out pay. To stop the two drifting apart as staff numbers grow:

- **Xero to-do list** (Admin > Billing > Staff pay). A line is added whenever someone's employment type, agreed hours or an hourly rate changes, including when the app raises a rate to a new award minimum, and whenever someone is removed from the team. The owner or Finance ticks each line off once Xero matches.
- **End employment in Xero too.** "Remove from the team" now has a tick box (on by default) that sets the person's last day and the Single Touch Payroll reason in Xero. Final pay and leave owed are still paid in a Xero pay run. If Xero isn't connected, the person isn't linked, or Xero refuses, the to-do stays open.
- **Link staff to Xero by email.** One button links everyone not yet linked to the Xero employee with the same email. Links already chosen are never replaced.
- New employees are still added in Xero (Xero's employee invite collects their tax file number declaration, super fund and bank details, which the app should not hold). Then link them by email.
- Ending employment needs the Xero permission `payroll.employees` (was `payroll.employees.read`), so Xero must be connected again once after this change.

Legal notes: Fair Work requires employee records, including the date and reason employment ended, to be kept for 7 years. Single Touch Payroll Phase 2 needs a cessation reason when employment ends (V, I, D, R, F, C or T); Xero sends it to the ATO.

## Fortnightly pay

The pay period is a setting (Admin > Billing > Staff pay > Pay period). Choose Fortnightly and set "A day a pay period starts" to the first day of a pay period in Xero's fortnightly pay calendar, so the app's timesheets line up with Xero's. Agreed weekly hours are doubled for a fortnight when checking guaranteed-hours top-ups.

## Cancels with a make-up, and tutor late-cancel pay (16 Nov 2026, Carla)

When a family cancels and a make-up session is booked, the cancelled session
gets full credit with 2 hr or more notice, or 50% credit under 2 hr. With no
make-up the rules above apply. Credit waits while make-up times are still
waiting for an answer. Tutor late-cancel pay (50%, up to 1 hr) now applies
only when the cancel came with less than 2 hr notice (was 24 hr or less).
Notice counts from when the cancel was saved. See
[cancel-reasons-makeup-times.md](cancel-reasons-makeup-times.md). Migration:
`20261118100300_makeup_cancel_pay_rules.sql`.

## Plan required before booking, and families can change it (20 Nov 2026)

Carla, from Emma's admin role review: choosing a payment plan is compulsory,
and families need a way to change plan type, carrying on from the next
session not already paid for.

- A family must choose a plan before they ask for a booking or approve a time
  CLG offers (`request_booking`, `approve_booking`). CLG admins can still make
  offers and can set the plan for a family on Admin > Billing.
- The person who pays can change the plan at any time on their Billing page.
  The invoice builder only ever bills sessions that are not already on a live
  invoice, so the new plan carries on from the next session not already
  invoiced. Invoices already sent (paid or not) stay as they are. Draft
  invoices waiting for approval also stay; Carla can cancel one if it should
  be rebuilt on the new plan.
- Admins (owner and Operations) get a notice when a family changes plan after
  being invoiced. Weekly still needs a card.
- Migration `20261123400500_payment_plan_required.sql`. Tests:
  `supabase/tests/billing_choose_plan_change.test.sql`, and
  `scheduling.test.sql` checks a booking is refused without a plan.
- Evidence: regular, uninterrupted sessions matter most for one to one
  tuition (EEF Toolkit); agreeing payment up front avoids pauses that break
  that regularity. Letting families switch plans keeps payment manageable,
  which supports retention.
- Legal: Australian Consumer Law (clear payment terms before the service is
  agreed; no surprise charges, since the change only affects sessions not yet
  invoiced). Privacy unchanged.

## Plan changes start from the next invoice (20 Nov 2026)

Carla: families can change plan at any time, and the change only comes into
effect for the next invoice. Once a family has an invoice, a change is now
booked and made by the daily run when the current plan's next invoice is due,
so that invoice is on the new plan. The family sees the booked change and can
cancel it. See
[payment-plan-change-next-invoice.md](payment-plan-change-next-invoice.md).
Migration: `20261123500100_payment_plan_change_next_invoice.sql`.

## Plan fees, family hourly rate changes and payment reminders (22 Nov 2026, Carla)

Monthly invoices get a $10 plan fee and weekly invoices a $5 plan fee (prices the owner can change; none for per term or upfront). The owner or a Finance admin can change a family's hourly rate at any time: unpaid invoices are re-priced, an invoice already sent is amended and emailed again from Xero, and paid invoices never change (a lower rate gives credit). Everyone who pays is reminded 24 hours before each payment, and a saved card or bank account is only charged once that reminder is a day old. Full brief: [plan-fees-rate-changes-payment-reminders.md](plan-fees-rate-changes-payment-reminders.md).

## Booking deposits (3 Dec 2026, Carla)

New students on weekly, monthly or per term plans pay a booking deposit
equal to 2 weeks of their sessions. CLG holds it, uses it for their last 2
weeks, and keeps it if the family stops with less than 2 weeks' notice. It
is switched off until the family terms include it. See
[booking-deposits.md](booking-deposits.md).

## Add-ons shop (4 Dec 2026, Carla)

The people who pay for a family can buy add-ons in Billing, with or without
tutoring: one-off add-ons (invoiced straight away, then delivered by CLG)
and ongoing add-ons paid weekly, per term or yearly, separately from
tutoring (access while paid, renews until cancelled, ends after 14 days
unpaid). Add-on invoices (kind "add_on") never put tutoring on hold.
Switched off until **Add-ons shop from** is set. See
[add-ons-shop.md](add-ons-shop.md).

## Drafting hours (9 Dec 2026, Carla)

Each student has a yearly balance of drafting feedback time: Student
Success Program places give Year 12 20 hr, Year 11 15 hr, Year 10 10 hr
and Years 7 to 9 5 hr; drafting bought in the add-ons shop is added once
paid; the owner or Finance can add hours. Tutors record feedback on My pay,
which goes on their hours for approval. See
[drafting-hours.md](drafting-hours.md).
