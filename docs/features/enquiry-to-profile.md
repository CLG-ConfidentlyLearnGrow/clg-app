# Enquiries follow families into the app, new profiles are followed up, and learner notes

Requested by Carla, 30 Dec 2026: "Can the status be auto set? If they are
contacted it can be recorded here, but once they make a profile and go
through those motions, then it should go to waitlist or matched or
whatever... Then the notes added to this are connected to their actual
profile (with the notes still only being able to be seen by admin, with an
ability to have everyone seen, tutor and seen and admin only seen notes...)
maybe good to have a space where tutor and admin seen notes can go so goals
and what not can be put in there rather than double handling."

Also on 30 Dec 2026: a family that creates a profile without sending the
interest form "should still have some outreach from the CLG team", and
every new family gets a welcome email from CLG, sent 5 minutes after they
confirm their email address.

Migration: `supabase/migrations/20261230970100_enquiries_follow_profiles_and_learner_notes.sql`
(run after `20261212400100` and `20261230400100`). Tests:
`supabase/tests/tutoring_enquiry_profiles.test.sql` and
`supabase/tests/tutoring_enquiries.test.sql`.

## What it does

1. **Automatic status.** "Contacted" and "Closed" are still chosen by hand.
   When a person confirms the email of a new family or learner profile, any
   open enquiry sent from the same email connects to that profile and its
   status becomes **Has a profile**. From then on the list shows where each
   learner is up to in Matching (needs a tutor, waitlist, offer waiting,
   matched with no time yet, matched with sessions running), worked out from
   the same stages as the Matching page, so it is never out of date.
2. **Each learner connects to their child.** When the family adds a child
   whose first name matches a learner on the enquiry, they connect. Admins
   can choose the child by hand, connect a profile by email (for a family
   that used another email or already had a profile), or disconnect a wrong
   connection (the app then stops connecting it by itself).
3. **Learner notes.** The enquiry's single "Private notes" box is replaced
   by notes about each learner, marked **Admins only** or **Tutors and
   admins**. Notes written on an enquiry move onto the child's record when
   the learner connects, and show on the child's progress page, so goals and
   details are written once. The learner's current tutors see the "Tutors
   and admins" notes and can add their own (for example goals they agree).
   Families do not see these notes in the app. Notes already saved in the
   old box moved across as admin-only notes about the first learner. "Notes
   everyone can see" already exist on the progress page (goals, roadmap,
   session summaries), so none were added here.
4. **New profiles with no enquiry.** A family or learner who creates a
   profile without the interest form appears in the same Tutoring enquiries
   list ("Profile, no form"), counted in the menu number until someone marks
   them Contacted or Closed. The owner and Operations admins get a "New
   family profile" notice with no names in it.
5. **Welcome email.** Each new family or learner gets "Welcome to CLG
   Tutoring" 5 minutes after confirming their email (the app's email sender
   checks every 5 minutes, so it arrives 5 to 10 minutes after). The line
   promising contact within two business days is left out when CLG already
   contacted them through their enquiry. Wording approved by Carla on 30
   Dec 2026 (migration `20261230995100_welcome_email_wording.sql`): it opens
   "Hello [first name],", and the days and times point says the family is
   not guaranteed those days and times.

Before this change nobody at CLG was told when a profile was made: there was
no notice, email or menu number until a child with a subject appeared under
Matching, Needs a tutor.

## Why (research)

- **Know the learner before the first session.** The EEF's guidance on
  tutoring (*Making a difference with effective tutoring*, 2021,
  https://educationendowmentfoundation.org.uk/education-evidence/guidance-reports/tutoring)
  finds tutoring works best when the tutor understands the learner's needs
  and goals and links sessions to them. Carrying what the family said at the
  first call (goals, what works) straight to the tutor avoids asking again
  and lets the first session start from the learner's goals.
- **Shared, specific goals.** Evidence for Learning's Toolkit entries on
  feedback and on metacognition
  (https://evidenceforlearning.org.au/education-evidence/teaching-learning-toolkit)
  show the strongest gains when learning goals are clear and shared between
  the adults supporting the learner. One place for tutor and admin notes
  keeps those goals consistent.
- **Prompt, personal contact with families.** The EEF's *Working with
  Parents to Support Children's Learning* (2021,
  https://educationendowmentfoundation.org.uk/education-evidence/guidance-reports/supporting-parents)
  recommends tailored, personal communication over generic messages. Every
  new profile now reaches a person at CLG, and the welcome email says what
  happens next and what the family can do meanwhile.

## Legal rules this touches

- **Privacy Act 1988 (Cth), APP 3 and APP 5:** enquiry details and notes are
  used only to arrange tutoring, which the collection notice already states.
  The privacy policy now says enquiries connect to a later profile with the
  same email and that learner notes move onto the learner's record.
- **APP 6 (use) and need-to-know:** tutors see only "Tutors and admins"
  notes, only for learners they are currently matched with, with current
  child safety checks and two-step login (`private.is_tutor_of`). Finance
  admins and families see none. Enquiries stay front-desk only.
- **APP 11 (security):** only a confirmed email connects automatically, so
  the person must control the inbox that sent the enquiry. Connecting gives
  the family no access to anything. Every change is in the activity log,
  and learner notes are checked for concerning words like other notes.
- **APP 11.2 (keep only as long as needed):** enquiries are still deleted 12
  months after their last change; notes that moved onto a learner follow the
  learner record's keeping period. Followed-up profiles leave the list 12
  months after their last change, and welcome email records after 30 days.
- **APP 12 (access):** families can ask to see learner notes through Your
  privacy; staff should write notes knowing they may be shown to the family.
  They are not in the self-service download, matching session staff notes.
- **Children's Online Privacy Code (registered 10 Dec 2026, starts 10 Dec
  2027):** notes about children are kept to what helps their learning, with
  the narrowest audience by default (Admins only).
- **Spam Act 2003 (Cth):** the welcome email is a service message about the
  profile the person just made, not marketing. It names CLG Tutoring and its
  ABN. News and offers still go only to people who opted in.
- **UK and EU:** the same design fits UK GDPR and the EU GDPR (purpose
  limitation, data minimisation, access rights).

## Modules

- `learner_notes` owns `public.learner_notes` and the note functions,
  including `private.learner_notes_follow_link`, which the enquiries module
  calls to move notes.
- `tutoring_enquiries` owns the enquiry columns, `tutoring_enquiry_learners`,
  `profile_follow_ups` and `welcome_emails`. It reads, but never writes,
  students, parent links and accounts.
