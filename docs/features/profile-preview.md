# Owner preview of the Family and Student dashboards

Asked for by Carla, 27 Dec 2026: "I don't have any children and I am not
classed as a family, so remove those, BUT I still want visibility of these
types of profiles even though I don't have them. Can this be done easily?"

## 1. What it is for

Carla's own account is losing its Family and Student profiles. As owner she
still needs to see what families and students see, so she can explain the
app to them, answer help chats, check wording, and plan new features.

The owner side menu now has **Profile previews** (`/preview`). It shows the
Family dashboard or the Student dashboard Overview, plus what is in that
dashboard's side menu, filled with made-up example information. It is view
only: nothing can be tapped, ticked or changed. A link opens that
dashboard's App guide for every step.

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
  (`src/lib/profile-preview.ts`) and is never written to the database, so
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
- `src/app/preview/page.tsx`: owner only (`requireAdminLevel(["owner"])`,
  with two-step sign-in). The Overview sits inside an `inert` block, so no
  link, button or tick box in it works.
- No database change, no migration, no new package. The page reads nothing
  from the database beyond the admin frame every admin page already reads.
- The side menu wording in `PREVIEW_MENUS` follows
  `src/lib/dashboard-menu.ts`; update both together.

## 5. Legal rules it touches

- Privacy Act 1988 (APP 6 use and disclosure, APP 11 security): no real
  personal information is used.
- SA child safety rules: no child's details are shown to anyone new.
- UK GDPR / EU GDPR (data minimisation, Article 5(1)(c)): the same design
  meets these when CLG goes international.
