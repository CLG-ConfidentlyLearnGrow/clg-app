# "Help, I am worried" button and "Your rights at CLG"

Carla's notes, 21 Dec 2026. The Child Safe Policy (section 8) promises two
things the app did not have yet:

- a "Help, I am worried" button that students can see at all times, with
  simple words and pictures for younger children;
- a short, age-appropriate explanation of each student's rights, what a
  tutor should and should not do, and how to ask for help.

## What the app does

- **The button.** For a learner with their own login (16 and over) who does
  not work for CLG, the red button at the top of every page reads
  **Help, I am worried** instead of **Child safety**, and opens
  `/safety/worried`. Everyone else keeps **Child safety**. The page gives
  four ways to get help, most urgent first: call 000, Kids Helpline (call or
  chat online), tell a trusted adult, and tell CLG (the form on `/safety`).
  Each has a simple picture.
- **Your rights at CLG** (`/safety/your-rights`) has two versions
  (`src/lib/child-rights.ts`):
  1. **Under 16**, written to be read together with a parent or carer
     (children under 16 have no login of their own). Short sentences,
     everyday words, a picture beside each part.
  2. **16 and over**, the same ideas in fuller words, plus privacy and what
     happens after they speak up (CLG may have to tell the child protection
     service).
  Students see their own version first; parents see the under 16 version
  first. Linked from the worried page, the young person card on `/safety`,
  and the App guides and tour.

## Research behind it

- **National Principle 2** (children are informed about their rights,
  participate in decisions and are taken seriously) and **Principle 6**
  (complaint processes are child focused) ask organisations to explain
  rights in ways children understand and make it easy to raise a worry
  (Australian Human Rights Commission, National Principles for Child Safe
  Organisations, 2018).
- **UN Convention on the Rights of the Child**: articles 3 (best interests),
  12 and 13 (being heard), 16 (privacy), 19 and 34 (protection from harm and
  sexual abuse).
- Children are more likely to tell when they know what is not okay, know
  who to tell, and are told it is not their fault (Royal Commission into
  Institutional Responses to Child Sexual Abuse, Final Report, Volume 4,
  "Identifying and disclosing child sexual abuse", 2017). The wording says
  all three.
- Plain language and pictures help younger readers and readers with lower
  literacy; the under 16 version keeps to one idea per line (Australian
  Government Style Manual, "Literacy and access").

## Legal notes

- Nothing new is collected or stored, so no privacy change. The pages show
  no personal information.
- The 16 and over version says CLG may need to tell the child protection
  service, which matches mandatory reporting (SA: Children and Young People
  (Safety) Act 2017, sections 30 and 31) and avoids promising
  confidentiality CLG cannot keep.
- The wording must match the Child Safe Policy, section 8, and the Staff
  Code of Conduct. Carla approves the wording before families see it.
