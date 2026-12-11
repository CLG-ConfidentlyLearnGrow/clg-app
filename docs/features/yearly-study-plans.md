# Yearly study plan (living plan)

Requested by Carla in her notes of 3 Dec 2026: "Store yearly and weekly study plans". On 11 Dec 2026 Carla chose a **living plan written in the app**, because the plan is adjusted throughout the year. School-made plans are uploaded by the family under Work and reports as a **School learning plan** (`term-reviews.md`, 10 Dec 2026).

Builds on progress tracking (`progress-tracking.md`), learning roadmaps (`learning-roadmaps.md`), the plan for the next session (`session-plans-and-files.md`) and the study plans add-on (`add-ons.md`).

## What it is for

Weekly planning is already in the app: with every session summary the tutor writes the plan for the next session. What was missing is the plan for the whole year: what each term will cover, and which goals and assessments sit in which term. Without it, a cover tutor, the family and CLG cannot see where the year is heading, and changes made during the year are lost.

## What the evidence says

- **Metacognition and self-regulation** (EEF Teaching and Learning Toolkit, about +7 months, strong evidence): learners do best when they plan, monitor and evaluate their own learning. A plan the student can read lets them check where they are against it.
- **Feedback** (EEF, about +6 months): feedback works when the learner knows the goal. The yearly plan states the year's goals; term reviews and session next steps report against them.
- **One to one tuition** (EEF, about +5 months) and the EEF tuition guidance: tuition works best when it is planned over time and linked to class learning. Linking school assessments from the roadmap to each term keeps tutoring in step with school.
- **Engaging families** (EEF, "Working with parents to support children's learning"; AERO): parents help most when they know what their child is working on and when. The family is told each time the plan changes, with the tutor's note on why.
- **Long-term planning and sequencing** (AERO, "Explicit instruction" practice guide): learning is sequenced across the year so each step builds on the last. The yearly plan is that sequence; the weekly plan picks the next step from it.
- **Plans change** (EEF, "Putting evidence to work"): good plans are reviewed and adjusted as evidence comes in. Every change is kept as a dated version, so CLG can see how the plan moved and why.

## How it works

- A **Yearly study plan** card on the student's progress page, with the plan for this year (and next year from October, or once one exists).
- The plan has an **overview of the year** and, for each of the four terms, a **focus** (topics and skills) and tick boxes for the **goals and assessments already on the roadmap**.
- The student's current tutor (once they have finished the study plan training) or an admin writes and changes it, while the student has the study plans add-on (free for everyone for now).
- Every save becomes a new **version** with its date and an optional "What changed and why" note. Earlier versions show under **Earlier versions**, as they were.
- The family (managing parents, or a student who manages their own account) gets a "Yearly plan ready" or "Yearly plan updated" notice, with the note.
- The student, their family, their current tutors and admins can read the plan and its versions. Other families and tutors cannot.
- The overview, each term's focus and the change note are read by the concerning-words check.

## Legal rules it touches

- **Privacy Act 1988 and the Australian Privacy Principles**: the plan is personal information about a child. APP 11 (security): the database decides who may read it (row level security), and it can only be written through one checked function. APP 6 (use): only people who already see the student can read it. APP 11.2: the plan goes with the student under automatic deletion.
- **Children's Online Privacy Code** (being written by the OAIC): only the people who need the plan can see it; nothing is shared outside CLG. Recheck once the code is registered.
- **Child safety (SA)**: plan text is checked for concerning words, like session summaries.
- **Australian Consumer Law**: the yearly plan is part of the study plans add-on. When that add-on becomes paid, the family terms must describe it (already on Carla's family terms list).
- **UK and EU (GDPR)**: the same access limits and deletion meet data minimisation and storage limitation if CLG works overseas later.

## What changed

- Migration `supabase/migrations/20261211100100_living_year_plans.sql`: tables `year_plans`, `year_plan_terms`, `year_plan_term_targets`, `year_plan_versions`; `public.save_year_plan`; notice kind `year_plan_changed`; access rules.
- Tests: `supabase/tests/progress_living_year_plans.test.sql`.
- App: `src/app/students/[id]/progress/year-plan.tsx`, `src/app/actions/year-plans.ts`; the family "New from your tutor" lists include plan changes.
- App guides: tutor, parent, student and admin.
