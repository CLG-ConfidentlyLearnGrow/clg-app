# Clear every profile except the owner's before launch

Carla's notes of 21 December 2026 say "Delete all profiles". On 24 December
2026 Carla chose "Everyone except me": only the owner's profile stays, and all
staff are invited and set up again. Families have not joined the app yet, so
every family and student profile in the live app is test data.

## Why

A clean start before families join at the end of December means no test
family, test child (for example "John Smith") or half-finished staff set-up
is left behind. Research on safe school systems (AERO, Evidence for Learning)
puts accurate, current records about learners first: a tutor, family or
report should never be matched with or shown a test record by mistake. This
is an administration step, so no teaching approach changes.

## What it does

1. A read-only list (shared with Carla as a project file) shows every profile
   and record that would go, and what CLG must keep. Nothing runs until
   Carla says yes to that list.
2. Migration `20261224100100_reset_profiles_except_owner.sql` adds
   `private.reset_profiles_except_owner(full name)`. Carla runs it herself in
   the Supabase SQL editor; the app cannot run it. It stops, changing
   nothing, if the name does not match the one owner or if anyone has a
   records hold.
3. Carla's own profile keeps all four profiles (admin, tutor, family and
   student). Her student profile is her own learner profile (an adult
   learner in her own family), so no pretend child is needed. If she has no
   learner profile yet, she adds one with "Become a learner too".

## Legal rules it touches

| Rule | What it needs | How it is met |
| --- | --- | --- |
| Fair Work Act 2009 and Fair Work Regulations 2009 (employee records) | Keep employment basis, start date, pay rates, hours, leave and termination records for 7 years | Pay settings, hours logs, probation and leaving records are copied into `kept_staff_records` for 7 years. Payroll itself (pay slips, super, leave) stays in Xero. Signed contracts and pay lines are never deleted (only the link to the login is cleared; the name stays on them). |
| SA Child Safety (Prohibited Persons) Act 2016 | Keep a record of when each worker's WWCC was verified | Every tutor check row (WWCC, RRHAN-EC, first aid, who verified it and when) is copied into `kept_staff_records`. |
| Child safety record keeping (Royal Commission recommendation 8.4) | Keep child safety records | Child safety concerns are never deleted; the names of the people involved stay on them, and the ids are also copied. |
| Privacy Act 1988, APP 11.2 | Destroy personal information no longer needed | Test family and student profiles are deleted with nothing kept. Kept staff copies are removed automatically once their 7 years are up. |
| Notifiable Data Breaches scheme | Keep the breach register | Breach records stay. A small fix lets a deleted login's link come off a breach record (before, no one who had recorded a breach could ever be deleted). |
| Taxation (5 years) | Keep invoices and payments | Invoices and payments stay; they only lose the link to the deleted family. |

UK and EU note: the same split (delete what is not needed, keep employment
records for the time the law sets) matches UK GDPR and EU GDPR storage
limitation.

Sources: [Fair Work record-keeping](https://www.fairwork.gov.au/pay-and-wages/paying-wages/record-keeping),
[SA WWCC obligations for organisations](https://www.sa.gov.au/topics/rights-and-law/rights-and-responsibilities/screening-checks/screening-wwcc/for-organisations/your-obligations-and-responsibilities).

## Who can see the kept records

Only the owner, signed in with two-step sign-in. Nobody in the app can add,
change or remove them.
