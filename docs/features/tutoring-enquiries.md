# Three public entry links, and tutoring enquiries in the app

Requested by Carla, 12 Dec 2026: "Build three separate entry links into
the app, replacing Typeform: register tutoring interest (short form, no
account), apply for a job, and create a profile." (Agreed in the shared
facts page, "Applications", 12 Dec 2026: owned by the CLG App project.)

## The three links

| Link | What it opens | Account needed? |
| --- | --- | --- |
| **app.clgtutoring.com/interest** | The new short **Register tutoring interest** form | No |
| **app.clgtutoring.com/signup** | **Create a profile** (families, and learners aged 16 or over) | Creates one |
| **app.clgtutoring.com/jobs** | **Apply for a job**: opens the Apply to work with CLG page (`/apply`), for tutoring, admin, or both | No |

- The CLG home page (app.clgtutoring.com) shows the three as buttons, with
  **Sign in** under them for people who already have a profile.
- `/jobs` is a short link that only forwards to `/apply`. Adverts can use it
  now, and it will not need to change when admin job applications are added
  (thread "Add employee applications for admin and tutoring"): `/jobs` can
  then let people choose the kind of job.
- Adverts can tag the interest link, for example
  `app.clgtutoring.com/interest?from=facebook`. The tag (letters, numbers,
  dashes, up to 40 characters) is saved with the enquiry so CLG can see
  which posts bring enquiries, with no tracking tool or cookie.
- "Create an account" is now worded **Create a profile** on the home,
  sign-in and sign-up pages, and in the parent and student App guides.

## What the interest form asks

1. Who is filling it in: a parent or carer, or the learner aged 16 or over
   (under-16s are asked to get a parent or carer to fill it in).
2. Contact details: first and last name, email, phone, state, suburb.
3. For each learner (1 to 4; extra learners can be removed, but never the
   first): first name, year level, subjects (Mathematics, English, Physics,
   Engineering, or something else, which must then be typed in), and a
   required educational goal (for example, more confidence in maths, or
   lifting a grade from a D to an A).
4. When to start (as soon as possible, from the start of next term, later,
   or not sure) and what they are interested in (Student Success Program,
   Home Education Program, Tutoring; no payment method at the interest
   stage, Carla 30 Dec 2026).
   Optional: days and times (marked "not guaranteed"), anything else, and
   how they heard about CLG from a list. Choosing **Referral** asks for the
   name of the person who referred them.
5. A declaration, and a separate, unticked opt-in for news and offers.

Front-desk admins (owner, Operations, Support) see enquiries under
**Admin, Tutoring enquiries**, with new ones counted in the menu. The owner
and Operations admins also get a **New tutoring enquiry** app notice (no
names or details in it). Each enquiry moves from New to Contacted or
Closed, and to Has a profile by itself when the family creates a profile with
the same email (30 Dec 2026, see enquiry-to-profile.md, which also covers
learner notes, new profiles made without an enquiry and the welcome email).
The person who asked gets a short "we have received it" email.

Changes after Carla tested the form (30 Dec 2026, migration
`20261230400100_interest_form_changes.sql`): Physics is for school
students too, so neither Physics nor Engineering says "(university or
TAFE)"; the "where would you like sessions" question is gone; "Term 1"
became "next term" so it never goes out of date; the goal is required;
"how did you hear" is a list; the news opt-in reads "Email me CLG news
and offers".

## Why (research)

- **The first conversation sets up the match.** The EEF's guidance on
  tutoring (*Making a difference with effective tutoring*, 2021,
  https://educationendowmentfoundation.org.uk/education-evidence/guidance-reports/tutoring)
  finds tutoring works best when it is matched to the learner's needs and
  linked to what they are learning in class. The form asks only for what
  shapes that first conversation: year level, subjects and what would help
  most. Detailed needs, school and goals are gathered later in the profile,
  where they are better protected.
- **Regular, well-timed sessions.** Evidence for Learning's Toolkit rates
  one-to-one tuition at about +5 months of progress
  (https://evidenceforlearning.org.au/education-evidence/teaching-learning-toolkit/one-to-one-tuition),
  with the strongest effects from regular sessions over a sustained
  period. Asking when they want to start, where, and what times suit lets
  CLG plan tutor hours ahead of Term 1.
- **Make it easy for busy families.** The EEF's guidance on working with
  parents (*Working with Parents to Support Children's Learning*, 2021,
  https://educationendowmentfoundation.org.uk/education-evidence/guidance-reports/supporting-parents)
  says communication with families should be simple, specific and low
  effort, and that schools should avoid adding barriers. So the form takes
  about 3 minutes, needs no account or password, and works on a phone.
- **Clear next steps.** AERO's family engagement resources
  (https://www.edresearch.edu.au) stress clear, two-way communication. The
  form, the thank-you note and the email all say what happens next and
  when (contact within about two business days).

## How we will know it works

- **Enquiries per week, by link tag**: which adverts and posts bring
  families (the `source` tag).
- **Time to first contact**: from sent to `contacted_at`. Aim: within two
  business days, as the form promises.
- **Share that join**: enquiries marked Joined out of all closed or joined.
- **Spam**: how many are refused by the limits (server log) and how many
  junk enquiries reach admins. If junk gets through, tighten the limits
  before adding any outside tool.

## Legal notes

- **Collect only what is needed (APP 3).** Only the learner's first name,
  year level, subjects and educational goal are asked. No date of birth, school, address,
  health or learning needs. The form asks people not to include health or
  other sensitive details, which are only collected later, with consent,
  in the profile.
- **Collection notice (APP 5).** The page says who collects it, why, what,
  who sees it, where it is stored (Sydney), that it is not sold or shared
  outside CLG except the services that run the app and send its email, how
  long it is kept, how to access or correct it, and links the privacy
  policy (including complaints). The notice version is saved with each
  enquiry (`ENQUIRY_NOTICE_VERSION`). The privacy policy page now lists
  enquiries and their keeping period.
- **Children's information (Children's Online Privacy Code, draft; UK and
  EU rules).** Children under 16 are not asked to give their own details:
  a parent or carer fills it in. Learners aged 16 or over may fill it in
  for themselves only, matching the app's existing age rule for own
  logins. CLG never contacts a child directly from an enquiry.
- **Direct marketing (APP 7, Spam Act 2003, UK and EU rules).** Replying
  to the enquiry is the purpose people asked for. News and offers are
  sent only if they tick a separate, unticked box, which is saved with the
  enquiry and shown to admins.
- **Security and keeping records small (APP 11).** Only front-desk admins
  with two-step login can read enquiries (row level security). The public
  key cannot read or write the table; only the app's server can save an
  enquiry, after its spam checks. Every change is in the activity log.
  Enquiries are deleted 12 months after they were last updated, and the
  scrambled internet address used for the spam limit is cleared after
  30 days, by a nightly database job.
- **Spam protection without a new tool.** The same checks as the Apply to
  tutor form: a hidden box that only bots fill in, a signed "form opened
  at" stamp (too fast or too old is refused), and limits of 3 enquiries a
  day per connection (using a scrambled copy of the address, never the
  address itself) and 200 a day in total. No third-party CAPTCHA, so no
  extra data goes to another company.
- **Referrer's name.** The name of the person who referred them is a third
  party's personal information. It is optional (only shown when Referral
  is chosen), kept to 100 characters, used only to thank that person, and
  deleted with the enquiry.
- **No decision by computer program.** Nothing about the person is decided
  automatically, so the privacy policy's automated decisions section does
  not change.

## Database

Migration `supabase/migrations/20261212400100_tutoring_enquiries.sql`:

- Table `tutoring_enquiries` (this module's own table), read rule for
  front-desk admins using `(select private.is_front_desk())`.
- `tutoring_enquiry_submit(p, p_ip_hash)`: server only (service role).
  Checks each learner, the spam limits, saves, and calls the shared
  `private.notify_admins` for the notice.
- `tutoring_enquiry_save(p_id, p_status, p_notes)`: front-desk admins.
- `private.tutoring_enquiries_tidy()`: nightly pg_cron job
  `clg-tutoring-enquiries-tidy`.

Tests: `supabase/tests/tutoring_enquiries.test.sql`.

## Not built yet

- Admin job applications (waiting on Carla's approval of the question list).
- Turning an enquiry into a family profile with one button (admins can use
  **Families, Set up a family** during the call, or the family signs up
  themselves and the enquiry is marked Joined).
