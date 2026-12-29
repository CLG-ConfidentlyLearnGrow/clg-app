# Announcements to all families, and the family contact list

> **Update 29 Dec 2026.** Announcement emails wait only for people who have turned on quiet hours, checked when sending. See `quiet-hours-personal.md`.

Asked for by Carla, 30 Nov 2026: "I want to set up the excel list of names
and emails. Which would be something that can be extracted from the app, or
better yet do these emails from the app (and maybe also have an app
notification too)". First use: the 2027 cancellation policy notice, to go to
every family before the end of Term 4.

## 1. What it is for

CLG sometimes needs to tell every family the same thing: a policy change,
term dates, a closure, a price change. Until now that meant copying emails
out of the app into Outlook one by one. Full admins (owner and operations)
can now:

- write one announcement and send it to every family contact, each email
  starting "Hi" and the person's own first name ("Hi Courtney,");
- show the same announcement as a notice on each person's **Overview**, with
  a pop-up on their phone or computer if they turned pop-ups on;
- download the family contact list (family, first name, full name, email,
  contact type, number of learners) as a spreadsheet that opens in Excel.

## 2. What the evidence says

- **Clear, personal, low-effort messages to parents work best.** The EEF's
  guidance report
  [*Working with Parents to Support Children's Learning*](https://educationendowmentfoundation.org.uk/education-evidence/guidance-reports/supporting-parents)
  recommends tailoring communication to parents and using simple channels
  that fit their lives. Greeting each person by name and putting the same
  words in their inbox and in the app does both.
- **Short, specific messages are read and acted on.** The EEF's
  [*Texting Parents*](https://educationendowmentfoundation.org.uk/projects-and-evaluation/projects/texting-parents)
  trial found brief, specific messages improved attainment and attendance at
  very low cost. Announcements are short service notices with one button.
- **Families who understand the rules stay engaged.** Evidence for
  Learning's
  [Teaching and Learning Toolkit](https://evidenceforlearning.org.au/education-evidence/teaching-learning-toolkit/parental-engagement)
  rates parental engagement at about +4 months when it is easy for families
  to stay involved. Telling every family about a policy change well before it
  starts (rather than when a session is cancelled) avoids disputes that can
  end a tutoring relationship.
- **Do not train people to ignore CLG emails.** Since 2 Nov 2026 day-to-day
  notices are app only (see [sending-emails.md](sending-emails.md)). Keeping
  announcements for real service news, with a reminder on the page that they
  are not for advertising, keeps CLG's emails worth opening (AERO's
  [practice guides](https://edresearch.edu.au/resource-collections/teaching-how-students-learn-practice-guides)
  on cutting what is not needed apply to messages to families too).

## 3. What was built

- **Admin > Announcements** (owner and operations, with two-step sign-in):
  write a draft (heading, which is also the email subject, and message);
  choose **All family contacts** or **Bill payers only**; tick **Email**,
  **App notice**, or both; **Save draft and preview**.
- The preview shows how many people and families it goes to, the email
  exactly as the first person will see it, and the full list of people.
  **Email a test to me** sends one copy to the admin straight away.
- **Send to (number) people** needs a tick ("I have checked the preview...").
  The number from the preview is sent too; if a family joined or left since,
  the database stops and asks the admin to check again. Sending cannot be
  undone. Sent announcements are kept (drafts can be deleted).
- **Sent** shows how many emails have gone and how many people have marked
  it as read.
- Families see an **Announcement from CLG** box at the top of their
  **Overview** until they choose **Mark as read**.
- **Family contact list** downloads a CSV file for Excel.

## 4. Who receives it, and the rules it follows

- **All family contacts**: every parent linked to a learner, plus each
  family's bill payer and extra payers (this includes adult learners who pay
  for themselves). **Bill payers only**: the bill payer and extra payers.
- A student's own login never receives an announcement unless that student
  pays for themselves. Billing and policy news goes to the adults, in line
  with CLG's billing visibility rule (only payers see billing) and the
  Children's Online Privacy Code (no unnecessary messages to children).
- **Spam Act 2003 (Cth).** An announcement is a service message about the
  family's existing CLG sessions, not a commercial message, so it does not
  need an unsubscribe link. Every email still names CLG Tutoring, its ABN
  and how to contact CLG (the help chat), as the Act expects of every
  message. The page tells admins not to use announcements for advertising;
  marketing would need consent and an unsubscribe link.
- **Privacy Act 1988, APPs 6 and 11.** Family emails are only used for the
  purpose they were collected for (running the family's sessions). The
  contact list can only be read by full admins, through a database function
  that checks the admin level and two-step sign-in. Each download is
  recorded in the audit log (`export_family_contacts`), and the page asks
  the admin to keep the file private and delete it after use. Pop-ups carry
  no details, only "open the app".
- **Quiet hours.** Emails wait until 5am if they would arrive between 9pm and
  5am in the person's own time zone; pop-ups follow the same rule.
- **UK and EU later.** The same service message approach fits PECR and the
  GDPR (legitimate interest for service notices about an existing contract).

## 5. How it works

- Migration `20261127100100_family_announcements.sql`: tables
  `announcements` and `announcement_recipients`, access rules using
  `(select auth.uid())` and `(select private.is_admin())`, functions
  `announcement_audience`, `announcement_save`, `announcement_delete`,
  `announcement_send`, `announcement_mark_read`, and the email sender pair
  `announcement_emails_claim` / `_release` (added to the 5-minute email
  job in `src/app/api/email/cron`). Pop-ups are a new source in
  `private.push_due`. Emails more than 7 days late are not sent (the app
  notice still shows).
- The module reads the family and billing tables but never writes them.
- Tests: `supabase/tests/family_announcements.test.sql`.

## 6. How we will know it works

- Under **Sent**: emails sent and "marked as read" counts close to the
  number of people within a week.
- Resend's dashboard: delivered and bounced counts for the announcement.
- Fewer "I did not know about the cancellation policy" disputes in 2027.
