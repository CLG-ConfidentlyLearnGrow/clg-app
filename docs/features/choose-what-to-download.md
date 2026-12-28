# Choose what to download (tick-box "Download your information")

Requested by Carla, 28 Dec 2026: "do families and students have the ability
to export all their held information? ... With the ability to tick which
parts they want to export - e.g., summaries, self loaded documents, tutor
loaded documents, self given feedback, study plan etc."

## What it does

On **Your privacy**, the **Download your information** card now has two
lists of tick boxes, all ticked to start with:

- **What to include**: Profile and account details; Sessions and bookings;
  Session summaries and term reviews; Work and reports you uploaded;
  Documents tutors uploaded; Feedback you gave; Study plan and goals;
  Messages with CLG; Bills and payments; Everything else.
- **Who it is about**: Me (my own account), and each child the person looks
  after.

**Download (.zip file)** gives one file holding:

- `your-information.html`: an easy-to-read page, by part, with names
  instead of internal ids and Adelaide dates. It opens in any web browser
  and can be printed or saved as a PDF.
- `your-information.json`: the same information as data, for moving to
  another service.
- `files/`: the actual documents (school reports, marked work, session
  files), in folders by part and learner.

Before this, the download was one JSON file with everything, no choice, no
documents, and hard for a person to read.

## Why (education evidence)

- The EEF guidance report *Working with Parents to Support Children's
  Learning* (2021) recommends sharing clear, specific information about a
  child's learning with families, so they can support it at home. A family
  that can keep a readable copy of summaries, plans and work over time (for
  example to share with a new school or tutor) is better placed to do that.
- AERO and Evidence for Learning both stress continuity: knowing what a
  learner has covered and what comes next. Exporting the study plan,
  summaries and term reviews lets that history travel with the learner if
  they move on from CLG.
- Choosing parts keeps the download small and relevant (a parent who only
  wants the school reports does not wade through billing records).

## How we will know it works

- Downloads are logged, so CLG can see how often families use it.
- Fewer "access" privacy requests that need staff time, because families
  can help themselves.
- Test thread: tick one part and one child, open the .zip, and check only
  that part and child are there, with the documents in `files/`.

## Legal rules it touches

**Not legal advice.** Carla is CLG's interim legal adviser; this goes on the
lawyer review list with the other privacy items.

- **Privacy Act 1988, APP 12 (access)**: give access in the manner asked
  for where reasonable, within a reasonable time (CLG uses 28 days for
  requests; the download is instant). The readable page meets "in a manner
  the person can understand"; the data file keeps the full record.
- **Children's Online Privacy Code** (registered by the OAIC on 10 December
  2026, takes effect 10 December 2027): access requests by children must be
  answered in an age-appropriate format, within 30 days. The plain-words
  page is the age-appropriate format; a student 16+ with their own login can
  download their own information themselves.
- **UK GDPR / EU GDPR Articles 15 and 20** (access and data portability):
  a copy in a structured, commonly used, machine-readable format. The JSON
  file meets this; the .zip carries the documents the person provided.
- **Access rules stay in the database.** The new function
  `my_chosen_data_export` runs with the person's own rights, so every table's
  row level security still applies:
  - a student's own login never gets a sibling's information, even if they
    name the sibling (tested);
  - only bill payers get billing records;
  - feedback forms come through `my_feedback()`, so staff notes stay hidden;
  - staff notes, child safety records and CLG's own audit records are
    never included (people can ask for them through a privacy request);
  - documents are read from storage with the person's own sign-in, so the
    file store checks each one.
- **Logging**: each download is logged (who and when, not what), as before.

## How it is built

- Database: `supabase/migrations/20261228300100_choose_what_to_export.sql`
  adds `private.export_part_rules()` (which table goes to which part, and
  how split tables divide: family uploads and tutor uploads, feedback you
  wrote and feedback others wrote) and `public.my_chosen_data_export(parts,
  people)`. Any table not on the list goes to "Everything else", so new
  modules are never left out of a full download. Rows about the whole family
  (no learner) are included only when they are not about one learner, so
  leaving a child unticked leaves out everything about that child.
- The older `my_data_export()` is kept unchanged because older update files
  and tests use it.
- App: `src/app/my-privacy/page.tsx` (tick boxes),
  `src/app/my-privacy/download/route.ts` (makes the .zip),
  `src/lib/data-export.ts` (part names and the readable page),
  `src/lib/zip-stream.ts` (streams the .zip piece by piece with Node's own
  tools, so no new package and no 4.5 MB response limit on Vercel).
- Tests: `supabase/tests/privacy_chosen_export.test.sql`, plus two checks in
  `sibling_privacy.test.sql`.
- App guides: parent and student "Your privacy" sections.

## Sources

- EEF, Working with Parents to Support Children's Learning:
  https://educationendowmentfoundation.org.uk/education-evidence/guidance-reports/supporting-parents
- OAIC, Children's Online Privacy Code:
  https://www.oaic.gov.au/privacy/privacy-registers/privacy-codes/childrens-online-privacy-code
- Allens, The Children's Online Privacy Code is here (Dec 2026):
  https://www.allens.com.au/insights-news/insights/2026/12/the-childrens-online-privacy-code-is-here-what-it-means-for-online-services/
- Vercel, response size limit and streaming:
  https://vercel.com/docs/errors/FUNCTION_RESPONSE_PAYLOAD_TOO_LARGE
