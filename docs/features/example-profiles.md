# Example Family, Student and Tutor profiles

Asked for by Carla, 27 Dec 2026: "I don't have any children and I am not
classed as a family, so remove those, BUT I still want visibility of these
types of profiles even though I don't have them. Can this be done easily?"

Then on 30 Dec 2026: "Please make a mock family and student profile on my
account. And please do the same for Emma's (also include a mock tutor
account on Emma's as well)." This replaced the view-only Profile previews
page (27 Dec) with example profiles that can be clicked through.

## 1. What it is for

Carla's own account is losing its Family and Student profiles. As owner she
still needs to see what families and students see, so she can explain the
app to them, answer help chats, check wording, and plan new features.

The owner gets **Family (example)** and **Student (example)** tabs at the top,
after their own tabs. The Deputy Child Safety Officer (Emma Niven-Aitken,
once Carla chooses her under Child safety, "Who receives concerns") gets
those two and **Tutor (example)**. Each example has the dashboard's side
menu and pages (Overview, children, learning, sessions, calendar, billing,
what you teach, checks, hours, pay, App guide), filled with a made-up
family. Links inside go to the matching example page. Buttons say
"Example only: nothing was saved". Testing anything that saves still uses a
test profile.

Access follows the job, not a person: if the deputy changes, the Tutor
example moves to the new deputy. No email address is stored anywhere, and
holding an example gives no real role (Emma is not a tutor, and gets no
owner access).

## 2. Why example information, not a real family

- **Privacy (Privacy Act 1988, APP 6 and APP 11; Children's Online Privacy
  Code once registered):** personal information, especially children's, is
  used only for the purpose it was collected for, and access is kept to
  people who need it. Opening a real family's account "to have a look" is
  not that purpose. Example information involves no one's personal
  information.
- **The live app is about to have no families.** A preview built on real
  records would show nothing.
- **Example records in the database would leak into real work.** Lists,
  billing runs, matching, reports, announcements and emails would each need
  a rule to skip them, and one missed rule would invoice, email or match a
  person who does not exist. The example information lives only in code
  (`src/lib/example-profiles.ts`) and is never written to the database, so
  it cannot count as a real person anywhere.

## 3. What the evidence says

- **Seeing the learner's view helps staff support families.** AERO's
  guidance on engaging families (AERO, *Engaging parents and carers in
  their children's learning*, 2023) and the EEF's *Working with Parents to
  Support Children's Learning* (2021) both stress clear, specific, easy to
  act on communication with families. The person who writes the app's
  wording and answers families' questions needs to see the screens
  families see.
- **Worked examples make a screen easier to understand than empty
  states** (Sweller's worked-example effect, summarised in the EEF's
  *Cognitive Science Approaches in the Classroom*, 2021). An empty Family
  dashboard shows only "No children added yet", so the preview fills every
  card with a believable example.

## 4. How it is built

- `src/app/home/family-overview.tsx` is split into a part that reads the
  person's own information and a part that shows it
  (`ParentOverviewView`, `StudentOverviewView`, `BillingSummary`). The
  real Overview and the preview use the same showing part, so the preview
  always matches what families and students see.
- `src/app/example/[role]/[[...page]]/page.tsx` and `example-pages.tsx`:
  the example pages. They contain no real save buttons or forms.
  `example-catcher.tsx` turns taps on real links into example pages
  (`src/lib/example-links.ts`) and says nothing was saved for buttons.
- `src/lib/example-access.ts`: who sees which example. It reads the
  existing `child_safety_contacts_list()` (any signed-in person may read
  it), and only for staff, so family and student pages do no extra read.
- The Tutor Overview (`src/app/home/tutor-overview.tsx`) is split the same
  way as the family Overviews, so the example matches the real page.
- No database change, no migration, no new package. The page reads nothing
  from the database beyond the admin frame every admin page already reads.
- The example side menus (`exampleMenu`) follow `src/lib/dashboard-menu.ts`;
  update both together.

## 5. Legal rules it touches

- Privacy Act 1988 (APP 6 use and disclosure, APP 11 security): no real
  personal information is used.
- SA child safety rules: no child's details are shown to anyone new.
- UK GDPR / EU GDPR (data minimisation, Article 5(1)(c)): the same design
  meets these when CLG goes international.

## 6. Operations admins (1 Jan 2027)

Carla: "anyone who is classified as admin operations for day to day need to
have the ability to see all four different profile types so when needed can
talk someone through how to do certain things in their profile." Operations
admins now get the Family, Student and Tutor example tabs, alongside their
own Admin tab. The level is read once per page (already read for the menu),
and no extra database read is made for them.
