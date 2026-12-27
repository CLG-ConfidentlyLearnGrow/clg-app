# Each login reaches only its own information

Carla, 27 Dec 2026: "I just need to make sure that clients and students only have access to their own information, so if someone was to hack through their account (with no secondary authentication) they only gain access to information of the people who caused the leak? Or is that a back door to all other client information?"

## The answer from the check

A family or student login is not a back door to other clients. The check (27 Dec 2026, code at PR #249) loaded every database change and the tests into a test database, then:

- confirmed every one of the 211 tables has access rules turned on, and every view runs with the reader's own access rules;
- signed in as each of the 20 test family and student accounts and searched every table and view for rows about another family's children, family or people;
- ran the output of every function that takes no input, looking for another family's children by id or name;
- called all 386 database functions that run with raised permissions, using other families' children, families, sessions, bookings and parents, with every change undone afterwards;
- read the stored file rules (all seven file stores are private, and each file opens only for someone who may see that student) and the server code (the full-access key is used only after the person has been checked, and the timed jobs need a secret).

Nothing about another family showed. Tutors and admins see more than one family, so their access already needs two-step login in the database itself: a tutor without it sees almost nothing, and with it sees only the students they are matched with now, while their checks are in date. Every admin level needs it.

## Why it matters for learning

- **Trust is part of the support.** Families share learning needs, wellbeing and school details so tutoring can be tailored to the learner (AERO, "Tailoring teaching to students' needs"; EEF, "Individualised instruction"). They share that only when they trust it stays with the people helping their child.
- **Feedback and progress are personal.** Progress notes and reviews work when they are about the learner's own next steps, not open to comparison (EEF Teaching and Learning Toolkit, "Feedback"; Evidence for Learning's Australian Toolkit).
- **Learner agency for older students.** Students 16 and over manage their own login and plans (EEF, "Metacognition and self-regulated learning"). Giving them, and their parents, a stronger sign-in option protects that independence.

## The rules that apply

- **Privacy Act 1988 (Cth), APP 11:** take reasonable steps to protect personal information from misuse, interference, loss and unauthorised access. The OAIC's Guide to securing personal information lists multi-factor authentication and limiting access to need-to-know as reasonable steps.
- **Notifiable Data Breaches scheme (Part IIIC):** a hacked account that exposed other families would be an eligible data breach. Keeping each login to its own information limits any breach to that family.
- **Children's Online Privacy Code (OAIC, in development):** privacy by default and strong protection for children's information.
- **National Principles for Child Safe Organisations, Principle 8** (SA child safe environments): online environments minimise the risk of harm, including who can see a child's information.
- **Australian Signals Directorate Essential Eight:** multi-factor authentication is one of the eight mitigation strategies.
- **UK GDPR / EU GDPR Article 32 and the ICO Age Appropriate Design Code**, for when CLG goes international: security suited to the risk, high privacy by default for children.

## The three small gaps, and the fixes

None of these let anyone reach another family's information.

1. **Pay notice.** A family could read the "No school pay rate entered yet" list for their own child's sessions, which named the tutor. The list (`billing_pay_problems`) now shows rows only to Owner, Operations and Finance admins and the server's own jobs.
2. **Optional two-step login for families and students.** Families and students can turn on two-step login from **Your privacy** (recommended, never forced). Once it is on:
   - the database answers nothing until the code is entered: a check (`public.check_two_step`) runs before every request through the app's database connection, and a matching "must also be true" rule covers stored files. A stolen password alone gets nothing, even by calling the database directly;
   - the app sends the person to the code page until they enter it;
   - they can turn it off again from **Your privacy** (after entering their code). CLG staff cannot turn it off.
   - If a family loses their phone, the owner checks it is them and removes the authenticator in Supabase (see the admin App guide).
   Families who do not turn it on carry on exactly as before. The check costs nothing for anyone who has entered a code, and one quick indexed look-up otherwise.
3. **After a new password.** A new password now cancels the person's private calendar links (family and tutor), and signs the account out on every other phone and computer, so someone who copied a link or kept a session is shut out.

Database change: `supabase/migrations/20261227600100_account_isolation_fixes.sql`. App changes: `src/lib/auth.ts` (sends someone waiting for their code to the code page), `src/app/my-privacy/page.tsx` (the **Two-step login** card), `src/app/actions/mfa.ts` (turn off), `src/app/actions/auth.ts` (sign out elsewhere after a new password).

## Tests

`supabase/tests/two_step_and_account_isolation.test.sql`: a family no longer sees the pay list while the owner still does; with two-step login on, a password-only sign-in is refused by the check (with the hint the app reads) and sees no files, while a half-finished set-up, a finished code, people with it off and people not signed in are never stopped; a new password removes the family and tutor calendar links, and other account changes do not.

## Screens

**Your privacy** has a new **Two-step login** card. The parent and student App guides explain how to turn it on and off and what a new password does; the admin App guide explains what to do when a family loses their authenticator app.
