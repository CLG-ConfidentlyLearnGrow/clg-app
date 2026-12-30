# Take a break, deletion requests, and warnings before automatic deletion

Requested by Carla, 30 Dec 2026: "Can someone delete their profile? Maybe
they have an option to archive their profile? ... Or is it their profile is
deleted after a certain time of no activity?"

## What the app did before

- Nobody could delete or pause their own profile. **Your privacy** had a
  general "Delete information" request that the owner handled by hand with
  **Delete a student on request** or **Remove a role or delete an account**.
- The nightly clean-up (`private.run_retention`) deleted learner records 2
  years after the last session, match or enrolment, logins with no children
  or staff role after 12 months unused, and former tutors after 7 years.
  **Nobody was warned first.**

## Carla's decisions (30 Dec 2026)

1. Any parent or carer linked to the family, or an adult learner, can take
   a break themselves. Deleting is always a request that comes to the owner.
2. Deleting one parent's login keeps the family and the children. The other
   parent must agree (by accepting the family terms in Billing) before they
   become the bill payer. A request to delete a child's information needs one
   parent; any other parent is told and can object, and then the owner decides.
3. A child of any age can ask (the owner handles it personally, in the
   child's best interests). A student aged 15 or over can ask for their own
   information to be deleted.
4. 14 days to change your mind after the owner approves, with **Delete now**
   so the owner can finish within the legal time limit.
5. Sessions paid for in advance and not yet held are refunded. Credits are
   not refunded.
6. Warning emails 30 days and 7 days before an automatic deletion, with a
   **Keep my account** button.
7. No limit on how long a break lasts. The 2-year rule still counts from the
   last session.
8. Child safety records are kept (never deleted by any of this), and the
   privacy policy says so.

Carla also confirmed the app keeps following the stricter privacy rules even
if CLG falls under the Privacy Act's small business exemption.

## What it does now

### Take a break (module: account_closure)

On **Your privacy**, each parent (and adult learner) sees **Take a break**
for their family. It is refused while sessions or a regular booking are
still coming up (cancel them first under the usual rules), or while a
learner has a Student Success Program place (that program has its own
rules). Starting a break:

- ends the family's tutor matches today and closes waiting list places;
- stops new bookings, waiting list places and matches until **Come back**
  (a database trigger refuses them);
- tells the owner and Operations admins (no names in the notice).

Nothing is deleted and nothing is charged. **Come back** ends the break and
tells admins, so they can help the family find a tutor again.

### Deletion requests (module: account_closure)

On **Your privacy**, **Delete your information**:

1. Step 1 points to the download, so people keep a copy first.
2. Step 2: tick **My login and my own details** and/or each learner's
   records. A sole parent deleting their login must tick their children who
   have no login of their own. Staff cannot use this for their own login
   (employment records are kept by law); they use the general request.
3. Sending makes a privacy request (so the 28-day reply clock and admin list
   still work) and a deletion request. Other parents of the learners get an
   app notice and can press **I do not agree**.

The owner decides under **Admin > Privacy requests > Deletion requests**:
**Approve** (starts 14 days, and works out prepaid sessions to refund, held
booking deposits and unpaid invoices), **Refuse** with a reason the person
sees, **Delete now**, and **Refund done**. The person can **Cancel this
request** until it is carried out. The nightly job
(`private.run_deletion_requests`, 17:05 UTC) carries out approved requests
whose 14 days are over; a hold stops it and admins are told.

Carrying out a request: tutors get a "Session cancelled" notice for each
session that will no longer happen (no names); other parents get "Your
family needs a bill payer" when the bill payer's login goes; the learners'
records and the login are deleted; the privacy request is closed as done.
Names are cleared from the request once it is done (kept only until any
refund is marked done). If the asker's login was deleted, one "Your
information has been deleted" email goes to them, and the address is
deleted as soon as it is handed to the email sender.

Never deleted: invoices, payments, contracts, pay records and child safety
records (their link to the person is cleared instead).

### Warnings before automatic deletion (shared core: retention)

- `private.queue_retention_warnings` (16:45 UTC nightly) emails a learner's
  own login and every linked parent, or an unused login's owner, 30 days and
  7 days before deletion. The email button opens **Your privacy** with the
  **Keep my account** card.
- **Keep my account** (`public.retention_keep_mine`) records a keep for the
  login and every learner the person looks after, which counts as activity,
  so the keeping period starts again.
- `private.run_retention` now deletes learners and unused logins only once a
  warning went out at least 6 days earlier, or nobody can be warned, or the
  record is over 60 days past its date (so a broken email service cannot
  keep records for ever). Former tutors are unchanged (no warning: those
  records are kept for 7 years by law and then deleted).

## Why (education evidence)

- AERO's work on attendance and engagement, and Evidence for Learning's
  toolkit, both point to continuity of support as part of what makes
  tutoring work: a learner who returns to known goals and records loses less
  time than one who starts again. A break that keeps records (rather than
  deleting a profile to stop billing) lets a family come back to the same
  plan, summaries and progress.
- The EEF guidance report *Working with Parents to Support Children's
  Learning* (2021) recommends clear, two-way communication with families.
  Warning emails before deletion, and telling every parent about a deletion
  request, keep families informed rather than surprised.

## Legal notes

- **Privacy Act 1988 (Cth), APP 11.2**: personal information CLG no longer
  needs must be destroyed or de-identified. The nightly clean-up does this;
  warnings and **Keep my account** let people choose to keep it.
- **APP 12 and 13**: access and correction; replies within 28 days (stricter
  than the 30 days below and the EU and UK one month).
- **Children's Online Privacy Code** (registered 10 Dec 2026, starts 10 Dec
  2027): a child may ask for their personal information to be destroyed; it
  must be destroyed within 30 days unless an exception applies (destruction
  would be unlawful, a serious threat to life, health or safety, or legal
  proceedings). The final Code does not give parents of under-15s that
  right; the APPs still let a parent ask on a child's behalf. The owner
  handles every child's request personally, in the child's best interests.
  Holds and refusals with reasons cover the exceptions.
- **Tax law (ATO)**: invoices and payment records are kept (CLG keeps 7
  years).
- **Fair Work Act 2009**: employee records are kept 7 years, so staff cannot
  delete their own login here.
- **Child safety records**: the Royal Commission into Institutional
  Responses to Child Sexual Abuse recommended keeping records relevant to
  child sexual abuse for at least 45 years. They are never deleted here.
- **Australian Consumer Law**: payment for services not provided is
  refunded, so prepaid sessions not yet held are refunded on deletion.
  Credits (given instead of a refund for cancellations) are not refunded, as
  the family terms say. Lawyer to confirm the wording.
- **UK and EU GDPR (later)**: right to erasure within one month; the 14-day
  wait fits inside it, and **Delete now** covers shorter limits.

## Tests

`supabase/tests/take_a_break_and_delete_requests.test.sql` covers who may
take a break, what a break blocks, every step of a deletion request
(objection, owner only, 14 days, hold, delete now, refunds, cancel, refuse,
sole-parent rule, staff refused, the "it is done" email), warnings, **Keep my
account**, and deletion waiting for the warning. `retention.test.sql` now
marks warnings as sent before its nightly run.
