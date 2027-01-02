# Tutor training, handbook and CLG certification

Requested by Carla, 12 Nov 2026. Decisions from Carla's answers on 16 Nov 2026.

## 1. What it's for

Tutors (and CLG admin staff) need to learn how CLG works before they tutor, and keep learning after that. Carla wants:

- a **starting course** every new tutor finishes: child safety and reporting, the code of conduct, privacy and student information, how the CLG app works and where to go, running a session and writing the summary, and effective tutoring practice;
- **short ongoing modules** after that, and **short refreshers** rather than repeating the whole course;
- an easy, go-to **tutor handbook** for when something happens, and proof that tutors know where it is and how to use it;
- training done in **paid time**, mainly in part-time staff's guaranteed-hours top-up time;
- **certificates**, and later a paid **"CLG certified"** service that outside, independent tutors can join. Certification is kept current by completing **3 hours of training every 3 months** (the safety modules don't count towards the 3 hours).

## 2. What the evidence says

- **Training and ongoing support make tutoring work.** The EEF's guidance report *Making a Difference with Effective Tutoring* (2021) and its Teaching and Learning Toolkit entries on one-to-one and small group tuition find that tutoring gets the strongest results when tutors are trained and supported, and when sessions link to what the student is learning. The NTP evaluations found that the tutor's training and quality affected results more than the programme brand.
- **Trained tutors do better than untrained ones.** Nickow, Oreopoulos and Quan's meta-analysis (2020, 96 randomised trials) found effects were biggest for teacher and paraprofessional tutors with structured training, and smaller for untrained volunteers and parents.
- **One-off training fades. Short, spaced, practical modules last.** The EEF's *Effective Professional Development* guidance report (2021) lists the mechanisms that change practice: building knowledge, motivating staff, developing techniques (modelling and practice) and embedding practice (prompts, reminders, revisiting). One-off events without follow-up have little effect. AERO's work on effective teaching practices (explicit instruction, checking for understanding, spaced retrieval) points the same way, and the same practices apply to adult learners.
- **Retrieval practice.** Short quizzes help people remember (the EEF Toolkit and *Cognitive Science Approaches in the Classroom* review, 2021). Requiring 100% with unlimited retries turns the quiz into practice, not a gate.
- **Child safety training must keep going.** The National Principles for Child Safe Organisations, **Principle 7**: "staff and volunteers are equipped with the knowledge, skills and awareness to keep children and young people safe through ongoing education and training". The Royal Commission (2017) recommended regular training on recognising and reporting abuse.
- **Refresh by finding it, not repeating it.** People rarely remember procedures they seldom use, so the safe pattern is a known, quick place to look it up (a handbook) plus practice finding it. That is the refresher Carla chose: a short module and a "find it in the handbook" quiz.

## 3. How the design follows the evidence

- **Modules** are made of short lessons (text, video, PDF, links) and a short quiz. Admins (owner and operations) write them. Each module says who it's for (tutors, admins or everyone), how long it takes (a set time, which is what's paid), whether it's **compulsory**, whether it **holds new matches** until it's done (the safety modules), whether it counts towards the **3 hours a quarter**, and whether it needs **redoing** every so many months (yearly for child safety and privacy).
- **Quizzes** need 100%. People can retry as often as they like. After each try the app says which questions to look at again, without giving the answers away. The answers are hidden from tutors in the database.
- **Big changes.** When an admin makes a big change to a module, they choose "Ask everyone to redo this". Everyone gets the usual time to finish it again.
- **Matching hold.** Tutors get **4 weeks** (an admin setting) to finish the compulsory safety modules, counted from when they joined or when the module was added. After that, the database refuses a **new** match. Students they already tutor stay with them. The Matching page shows the reason.
- **Pay.** Each completed compulsory module adds a "Training" hours entry for the module's set time, which waits for approval like other logged hours. It counts towards agreed weekly hours, so in a short week it fills the guaranteed-hours top-up first. It's paid at the rate of the job the training is for: tutor training at the tutor rate, admin training at the admin rate, and training for everyone at the tutor rate for someone who tutors. Optional modules aren't paid automatically. Tutors can log that time themselves if CLG agreed to it.
- **Handbook.** The handbook is searchable pages, with "Something's happened, what do I do?" pinned at the top. It's linked from every training page and the tutor menu.
- **Certificates.** Each module gives a downloadable certificate with a certificate number. A "CLG certified" certificate is available while the person is certified.
- **CLG certified.** A person is certified once all their compulsory modules are done. To stay certified, they finish 3 hours of training that counts in each calendar quarter after that. If a full quarter ends short, their status shows "lapsed" until they catch up. CLG can put sessions on hold if needed. The app never does this by itself.
- **Reminders.** Reminders go out 6 weeks and 2 weeks before a module needs redoing, 1 week before a safety module's 4 weeks run out, and 2 weeks before a quarter ends if they're short of 3 hours. Admins hear about holds and expiries. The usual quiet hours apply.
- **Built for outside tutors later.** Training is its own module, with its own tables. Certification rules don't depend on sessions or pay. That way, outside tutors can be added later as a new kind of learner without a rebuild.

## 4. How we'll know it works

- Each tutor's completion and when it was done (the admin progress table).
- Whether quiz retries per question go down as modules are improved. Questions many people get wrong point to a lesson to rewrite.
- No new tutor matched before finishing the safety modules.
- In the pilot test guide, tutors can find the "Something's happened" page in under a minute.
- Later, whether tutors who finish more training have better session summaries and family feedback.

## 5. Privacy, child safety and legal notes

- **Data held:** what each staff member completed, quiz scores and attempts, and certificate numbers. This is employment information. Under the Privacy Act's employee records exemption, CLG's handling of current and former employees' records is mostly outside the APPs, but CLG treats it with the same care. Only the person and full admins can see it, and that rule is in the database (row level security). Tests are in `supabase/tests/training.test.sql`.
- **Pay (Fair Work Act 2009 and the awards).** Training CLG requires is work time and must be paid at the right rate: the Miscellaneous Award (MA000104) for school tutoring, the Educational Services (Post-Secondary Education) Award (MA000075) for tertiary, and the Clerks award for admin. Payslips must show hours and rates (Fair Work Regulations 2009, reg 3.46). Training lines are labelled "Training" in the app. Showing a separate "Training" label on Xero payslips needs its own earnings rate in Xero (a follow-up). Carla should confirm the rate rule with her pay adviser.
- **Child safety (SA).** Children and Young People (Safety) Act 2017, mandated notifier duty (ss 30–31), and the National Principles (Principles 5 and 7). The safety modules teach CLG's reporting steps (000, CARL 13 14 78, then tell CLG) and point to the Child safety page. RRHAN-EC is still a separate, required external check. CLG training doesn't replace it.
- **Copyright.** Content written by employees as part of their job belongs to CLG (Copyright Act 1968 s 35(6)). Modules written by contractors need an IP clause in their contract. Videos must use content CLG has rights to.
- **Certification as a paid service later.** Selling certification to outside tutors brings in the Australian Consumer Law (clear claims about what "CLG certified" means), privacy for non-employees (the full APPs apply, because the employee exemption won't cover them) and, if it's ever offered as accredited training, ASQA rules. Get the lawyer's advice before launch. A public "check a certificate" page waits until then, because it shows a person's name.
- **UK / EU later.** UK: Keeping Children Safe in Education expects regular safeguarding training with annual updates. EU: GDPR applies to training records (legitimate interest or employment contract). The design fits both.

## 6. Storage

Videos and PDFs are kept in a private "training" file store. Admins upload them straight from the browser. Staff can only open files that belong to a published module made for them, through links that stop working after an hour. On Supabase Pro, check that the project's global upload limit (Storage settings) is at least the "largest video" setting.

## 7. Carla's review of the drafts, 16 Nov 2026

Carla answered the 8 review questions on the starter drafts. Two migrations load the result. Everything is still a **draft**: nothing reaches tutors until an admin publishes it in Training setup.

- `20261118200100_training_review_edits.sql` updates the seven draft modules and the draft handbook pages:
  - **All contact with families goes through the app**: session summaries, comments, replies to feedback notes and offering another session time. Never phone, text, personal email or social media. Teams is only for session links. (Module 2, handbook "Who to contact".)
  - **Reaching a parent urgently**: the tutor phones CLG, who calls the parent. 000 first in an emergency. (Handbook "Something's happened".)
  - **No-show**: wait 15 minutes, online or at the library. (Handbook, module 5.)
  - **Under 12s** are dropped off and collected by a parent. A tutor never leaves the library with a student. (Handbook "In-person sessions".)
  - **Lauren is tutors' first point of contact.** Carla can see those contacts and helps when time permits, and Lauren can see Carla's contacts with tutors. (Handbook "Who to contact", module 4.) The app has no tutor-to-staff messaging yet, so this is a working rule; admin notices already go to both.
  - **Honest work**: tutors never write any of the student's work, "not a sentence, a paragraph or a conclusion". New module 2 lesson and quiz question.
  - The review's other additions: tell CLG even when unsure (module 1), what to write down (module 1 quiz), no private tutoring and Block a student (module 2), no private copies and medical details in notes (module 3), Requests and Blocks (module 4), summaries within 6 hours, honest end times (only a finish more than 15 minutes early is recorded) and the first three sessions (module 5), building confidence and independence (module 6).
  - Only draft modules and pages are changed, and only exact pieces of text are swapped, so edits Carla made elsewhere are kept. A published module is left alone.
- `20261118200200_training_new_modules.sql` (merged first) added the four review modules as drafts. `20261118200600_training_wording_6_hours.sql` then updates the draft summary and early-finish wording to Carla's later rules.
- `20261118200700_training_15_minute_modules.sql` splits all the training into **25 modules of 15 minutes** (Carla, 16 Nov 2026: "numerous short modules which should only take 15 minutes"). Each has one or two lessons and a 2 or 3 question quiz.
  - **1 to 8, safety** (everyone, compulsory, hold new matches, due before any sit-in): spotting harm; the three steps; your duty and if a child tells you; professional and honest; boundaries with students and families; safe online sessions; keeping student information safe; when something goes wrong.
  - **9 to 16, the rest of the starting course** (tutors, compulsory): setting up in the app; where to go when; before and during a session; the session summary; your first three sessions; explain, show, practise; feedback and remembering; building confidence and independence.
  - **17, yearly refresher** (everyone, holds new matches, redo every 12 months).
  - **18 to 25, ongoing** (tutors, count towards the 3 hours a quarter): two on assessment drafting, two on families and communication, two on learning support, two on term reviews. They're set as compulsory, so once published each is due within the usual 4 weeks. Untick "compulsory" before publishing if that's not wanted. The app can't yet hold a tutor back from a first drafting job or term review, so Lauren checks 18 and 19 (drafting) and 24 and 25 (term reviews) are done before assigning one.
  - The starter lessons and questions are **moved** into the new modules, not rewritten, so edits made in Training setup are kept. It only runs while all eleven earlier modules are drafts.
  - Fewer sit-ins: modules 11 to 13 cover how a CLG session runs, so the sit-ins can be shorter (Carla wants as few as possible, to keep disruption to current clients low).
- Evidence for the new modules: EEF *Feedback* and *Metacognition and self-regulation* (Teaching and Learning Toolkit) for drafting comments and building independence; EEF *Special Educational Needs in Mainstream Schools* (2020) for learning support; EEF *Parental engagement* for communicating with families. Legal notes are unchanged from section 5. The integrity rule protects students under school and SACE rules on acceptable help with assessed work.
- Tests: `supabase/tests/training_review_content.test.sql`.

## 8. Admins who don't tutor, 16 Nov 2026

Carla: "Admins who are not tutors do not need to do the tutoring modules." Modules for tutors already only go to people with the tutor role. `20261118300100_training_tutoring_modules_for_tutors.sql` moves modules 4 (professional and honest), 5 (boundaries) and 6 (online sessions) from everyone to tutors only. An admin who doesn't tutor now does modules 1 to 3 (child safety), 7 and 8 (privacy) and the yearly refresher (17), which every staff member who can see children's information needs (National Principles, Principle 7; Privacy Act). An admin who also tutors does everything. Only draft modules change.

## 9. Saving part way, and paid time, 18 Nov 2026

Carla: tutors should be able to save a module part way through and come back to it, for example when a module takes 30 minutes but they have 15 minutes set aside. Tutors are paid only for the training time they are given, and may do modules in their own time if they wish.

- **Saving.** Each lesson has a **Done, save my place** button, and the quiz has **Save my answers and finish later** (answers are kept but not marked). Next time the module shows how many lessons are done and a **Carry on from lesson N** link. Saved answers are cleared once the quiz is passed. Stored in `training_progress` (one row per person per module), written only by `training_save_progress`, which checks the module is published and for that person. The person and full admins can read it. Migration: `20261120700100_training_save_progress.sql`. Tests: `supabase/tests/training_save_progress.test.sql`.
- **Evidence.** Spacing learning over shorter sessions helps people remember more than one long sitting (EEF Teaching and Learning Toolkit and AERO's guidance on spaced practice), so stopping and coming back is good for learning, not just convenient.
- **Pay.** Unchanged in the app: a compulsory module pays its set time once, when it is finished, however long it takes. The handbook's pay page, the tutor and admin guides and each compulsory module now say so, and that modules can be done in the person's own time but only the set time is paid.
- **Legal note.** Under the Fair Work Act 2009 and the awards, training CLG requires is work time. Paying only the set time is fair while the set time is a realistic estimate of how long the module takes. If a compulsory module usually takes longer, raise its set time rather than leave the extra unpaid. Carla should confirm this with her pay adviser. Optional modules done in a person's own time are their choice and are not paid unless CLG agreed first.

## 10. Goals, plans, the session routine and term reviews, 18 Nov 2026

Carla asked for a module on setting up weekly, termly and yearly student plans (done before a tutor needs to make one), measurable goals, a clear note that the session routine stays the same each week while the content and how it is presented change, a 1-hour term review that goes through every goal, and a priority list. `20261121300100_training_plans_routine.sql` adds:

- **Modules 26 to 28** (drafts, compulsory, tutors, starting course): measurable goals, the yearly and term plan, the weekly plan. They sit after module 13 in the list, so they are done before the first student.
- **Module 11** gets a first lesson, "The CLG session routine" (check in, warm-up recall, review, new learning, practice, reflect and next step), plus a quiz question. Module 23's routine bullet points to it.
- **Modules 24 and 25**: allow about 1 hour; go through each goal (reached, in progress, changed or dropped, with why); the work and the direction; what helped most, including what the family reports from home; then next term's focus and the recommendation. A new quiz question on the time.
- **Priority order** in the list: 1 to 8 (safety), 9 to 13 and 26 to 28, 14 to 16, 18 and 19 (drafting), 24 and 25 (term reviews), 20 to 23, and 17 (refresher) last. Only modules still in their first place are moved.
- **Evidence.** Measurable goals and planning backwards from them: AERO's guidance on formative assessment and EEF *Feedback*. A consistent routine with explicit instruction and guided practice: AERO's *Explicit instruction* and EEF *Special Educational Needs in Mainstream Schools* (predictable structure helps anxious students and those with learning needs). Retrieval at the start of each session: EEF *Cognitive science approaches in the classroom* (2021).
- **Legal note.** No new personal information. Term reviews keep health and diagnosis details out, as before (Privacy Act 1988, APP 3 and 6).
- Tests: `supabase/tests/training_plans_routine.test.sql`.

## 11. Assigning modules, order, and readiness for jobs, 18 Nov 2026

Carla: admins can assign modules with due dates; assigned modules are paid for their set time, and doing training outside designated training time is paid only with pre-approval. The safety modules are done in order. The app should flag when a tutor is booked for drafting or a term review without the modules. `20261121300200_training_assign_order_jobs.sql` adds:

- **Assignments** (`training_assignments`, one per person per module, with due date and reason). Only full admins assign or remove them (`training_assign`, `training_unassign`), only for published modules made for that person. The person and full admins can read them. An assigned module shows as To do (overdue after the date) until it is finished after being assigned, and its completion is paid even if the module is optional. Other training is unpaid unless approved first and logged under My pay.
- **Done in order** (`in_order`, ticked for 1 to 8). `training_finish` refuses an in-order module until every earlier in-order module (published, made for them) is done; the module page says which one to do first.
- **Needed before a job** (`needed_for`: drafting for 18 and 19, term_review for 24 and 25). When a term review is made for a tutor who has not done those modules, a trigger assigns them (due the day before the review is due) and tells the tutor and full admins. `training_job_readiness` gives admins a **Ready for** column on Training progress. The app does not book drafting jobs yet, so Lauren checks that column before giving one; when drafting bookings exist, they can call the same check.
- **Evidence.** Sequencing foundational safety content before practice, and short required learning tied to the task it prepares for, follows AITSL's guidance on induction and the EEF's *Effective Professional Development* guidance (2021): build knowledge, then rehearse it close to when it is used.
- **Legal note.** Required training is work time under the Fair Work Act 2009 and the awards, so compulsory and assigned modules are paid automatically; optional training a person chooses is unpaid unless CLG approves it first. The handbook pay page says so. Assignments hold no personal information beyond who and when (Privacy Act 1988, APP 11).
- Tests: `supabase/tests/training_assign_order_jobs.test.sql`.

## 12. Screenshot questions and practice tasks, 18 Nov 2026

Carla: for modules about the app, questions should show screenshots and ask what to press or write; tutors should also write things like mock session summaries that a CLG admin checks and approves before they pass. `20261121300300_training_screenshots_tasks.sql` adds:

- **Screenshot questions.** `training_questions.image_path` and `image_alt` (a description for screen readers). Pictures (PNG, JPEG, WebP) go in the private training store; staff can open one only while they can see its module. Admins upload them on each question in Training setup. The screenshots themselves are taken from the running app with test data (the list of questions per module is in the new-modules doc), so Carla or Lauren adds them once the app is set up with a practice student.
- **Practice tasks.** `training_modules.practice_task` holds the instructions. People write their answer on the module page (`training_submit_task`); full admins approve it or send it back with what to change (`training_review_task`, never their own) under Training setup, Practice tasks. Admins are told when one arrives; the person is told the outcome. `training_finish` waits for an approved task for the current version, and approving after the quiz is passed finishes the module (paid when compulsory or assigned, through the shared `private.training_record_completion`). Submissions (`training_task_submissions`) can be read by the person and full admins only.
- **Tasks loaded** (made-up students only): module 12 (a session summary for Mia), 19 (comments on a sample history paragraph against a rubric), 25 (a term review for Sam), 27 (a year goal, term goal and assessment targets for Lily).
- **Evidence.** Rehearsing the real task with feedback before doing it with students: EEF *Effective Professional Development* (2021) names modelling, rehearsal and feedback among the mechanisms that work. Checking against clear criteria: EEF *Feedback* (2021).
- **Legal note.** Tasks use made-up students, and the page and task wording say never to write about a real student (Privacy Act 1988, APP 6 and 11; the Children's Online Privacy Code). Submissions are training records, kept with completions.
- Tests: `supabase/tests/training_screenshots_tasks.test.sql`.

## 13. Goals for every student, and study plans as a paid add-on, 20 Nov 2026

Carla: "The Yearly plan is just the goals ... The term and weekly plans are extra add-ons to the Tutoring that customers can pay for." A "Goals" view on the student page, and linking plans to a student calendar, are ideas for later and are not built.

- **Module 27** becomes "Setting a student's goals" (part of all tutoring): agree two or three measurable goals in the first three sessions and update them each term. Practice task: write two measurable goals for a made-up student (Lily).
- **Module 28** becomes "Each week's next step" (part of all tutoring).
- **Module 29** "Term and weekly study plans" (new draft, optional, needed before study plan work): what families get, and setting up and keeping the term plan. Practice task: a term plan for Lily. It sits after the term review modules in the list.
- Modules 27 and 28 are only rewritten while they are still drafts with their 18 Nov titles, so anything Carla has published or renamed is kept.
- **Assigning module 29.** When a tutor teaches a student with the paid study plan add-on (the add-on is given, a tutor is assigned, or study plans become paid), any study plan modules the tutor still needs are assigned, due the day before their next booked session with that student (or in a week), and the tutor and full admins are told. While study plans are free for everyone, nothing is assigned. The "Ready for" column shows study plans too.
- **Evidence.** Clear, specific goals with feedback against them are among the strongest levers in tutoring (EEF Teaching and Learning Toolkit: feedback, metacognition and self-regulation; AERO formative assessment guidance). Spaced, planned study between sessions supports retention (AERO, spacing and retrieval practice). Training a tutor just before they need it keeps the starting course short.
- **Legal note.** No new personal information. Practice tasks use a made-up student. Assigned modules are work time and paid for their set time (Fair Work Act 2009 and the awards). Training only reads add-ons, tutor assignments and sessions; it writes only its own assignments.
- Tests: `supabase/tests/training_goals_study_plans.test.sql` (and the older training tests now clear module 29's job while they re-run the 18 Nov file).

## 14. Realistic set times for each module, 3 Dec 2026

Carla asked for the time on each module to be readjusted. Every module had been given 15 minutes when the course was split into short modules, but most lessons take far less to read, and the five modules with a practice task take more.

**Evidence.** Adults read everyday non-fiction silently at about 238 words a minute (Brysbaert, 2019, a review of 190 studies). Reading to learn and remember is much slower: Carver (1992) found about 200 words a minute when learning and about 138 when memorising. The app uses 140 words a minute, which also allows for staff who speak English as an additional language. Short quizzes that make people bring learning back from memory help it stick (EEF, *Metacognition and self-regulated learning*; AERO, *Retrieval practice*), so the quiz keeps its own time.

**The rule** (public.training_suggested_minutes, used for every module): reading at 140 words a minute, plus 1 minute for each quiz question, plus 15 minutes and the reading time for a practice task, plus 5 minutes for each video, PDF or link (a starting guess; set the real length by hand), plus 2 minutes to move around the module, rounded up to the next 5 minutes, and at least 5. Training setup shows the worked-out time under **Set time**, so it can be kept right as lessons grow.

**Result** (on the drafts as written): safety modules 5 to 10 minutes each; most other modules 5 to 10 minutes; modules with a practice task (12, 19, 25, 27, 29) 25 minutes. A new tutor's starting course is 3 hr 15 min (it was 4 hr 45 min). An admin who does not tutor does 45 minutes. The compulsory ongoing modules are 1 hr 40 min.

**Legal notes.** (Replaced by section 15 on 29 Dec 2026: pay now follows the time really spent.) The set time was what CLG paid for a compulsory or assigned module, however long someone took. Required training is work and must be paid (Fair Work Act 2009; Miscellaneous Award 2020 and Educational Services (Post-Secondary Education) Award 2020), so times are rounded up, never down, and a time an admin set by hand is not changed. Completions already recorded keep the time recorded when they were finished.

## 15. Paying the time really spent, 29 Dec 2026

Carla: "the app just records how much time was spent doing each module, because people who are paid at higher rates will be getting through them quicker." This replaces section 14's pay rule. The set time becomes a **guide time** ("About 10 min"). The worked-out guide times from section 14 are unchanged, because every module still matches them.

**How it works.**
- While a paid module (compulsory, or assigned to the person) is open and the person is active, the page adds one minute a minute (`training_tick`). It pauses when the page is hidden or nothing happens for 5 minutes (a playing lesson video counts as active), and adds up over several visits. The database never adds more time than has really passed.
- On finishing, the completion keeps the recorded minutes (rounded up), and the running total is deleted.
- The person sees **Check your time** and can change the minutes once, with a reason, until the end of the day they finish, Adelaide time (Carla, 30 Dec 2026; Training setup can allow up to 7 extra days). Pay waits for this or the day to end.
- Pay uses the changed time, else the recorded time, else the guide time when nothing was recorded. Entries still wait for approval; the note says where the time came from, and starts "Please check:" when the time was changed or is more than twice the guide time (and at least 15 minutes over).
- Unchanged: the no-show and late-cancel deduction (27 Dec 2026) now uses the time paid; training counts towards agreed weekly hours and the guaranteed-hours top-up; training entries can be under 15 minutes; going back over a finished module is not recorded or paid; repeated quiz attempts are part of the module's time.
- **Certification** (3 hours each quarter) counts guide times, so it is the same for everyone however fast they read (recommended to Carla, 29 Dec 2026).

**Evidence.** Reading speed varies widely between adults (Brysbaert, 2019), so a single set time underpays slow readers and overpays fast ones. Recording real time pays each person for their own work, and the guide time still helps people plan.

**Legal notes.** Required training is work time and must be paid in full (Fair Work Act 2009; Miscellaneous Award 2020; Educational Services (Post-Secondary Education) Award 2020). Recording can miss time (offline reading, faults), so the person can correct it, and nothing recorded falls back to the guide time. Only the minutes on each module are recorded, nothing about clicks or typing, and only on CLG's training pages. South Australia has no workplace surveillance act (the Surveillance Devices Act 2016 (SA) covers listening, optical and tracking devices, not this), and private employee records are exempt from the Privacy Act (section 7B(3)), but staff are still told plainly: on each module page, the Training page, the handbook, the guides and the privacy policy. The contracts already ask staff to record how long work outside lessons takes (casual 2.6, part-time and full-time 2.7), so they need no change. Open: whether a short training module done on a day with no other work is an "engagement" under the 2-hour casual minimum (being looked at in the award pay rates work).

## 16. Training only on work days, 30 Dec 2026

Carla: "they can't do the training unless they are already booked in for work that day (because can't have staff do 15 minutes of training then being legally required to top up their pay for the day to 2 hours)."

- Casual staff (and staff with no pay details yet) can only record time on, do the quiz of, finish, or send the practice task of a module on an Adelaide day when they have a lesson booked (scheduled, done, a no-show, or cancelled late and still paid) or other work logged (any work except training itself, from 2 Jan 2027). On other days the module page shows a note instead of its lessons and quiz.
- Part-time and full-time staff can train any day (agreed weekly hours). The owner is never stopped.
- This matches the working day used for the casual 2-hour minimum (`20261229800100_casual_daily_minimum_warnings.sql`): a day with a paid lesson or other logged work. Training then counts towards that day's 2 hours.
- **Legal note.** Under the Miscellaneous Award 2020 and the Educational Services (Post-Secondary Education) Award 2020, a casual is paid at least 2 hours each time they are engaged. Training is work, so a short module on an otherwise free day would need 2 hours' pay.
- New tutors with no lessons yet: see section 17.
- The time check now closes at the end of the day the module is finished (Carla, 30 Dec 2026), replacing 3 days.

## 17. Training block before a new tutor's first student, 30 Dec 2026

Carla: "They are not required to do the training until they are booked in with their first student. So the 2 hour block is booked into their availability automatically once they have a first confirmed student. So the casual staff doesn't do it whenever, but are rostered for it." Before starting, they are shown that they must be available for 2 hours, which includes the 30 minutes of preparation before their first student.

- A new casual tutor is a tutor (not admin staff), casual or with no pay details yet, who has not had a session yet (none done, missed, or already started).
- **Where the block goes** (chosen 30 Dec 2026; Carla can change this): 2 hours inside the tutor's available times on the day of the first session, ending by the time it starts, as late as possible (so straight before it whenever their times allow). It stays on the session's day, so the training is on a working day and counts towards that day's 2-hour casual minimum. If 2 hours do not fit their available times that day, the block is the 2 hours straight before the session, and the tutor and admins are told.
- The block moves when the session moves, moves to the next session or is removed if the session is cancelled or deleted, and is never booked for part-time or full-time staff. A session given to another tutor moves both tutors' blocks. A block that has started is not moved.
- **Busy time**: free times for booking, moving and make-ups (`tutor_free_times`, `find_session_times`, `move_time_problem`, `makeup_time_problem`) leave the block out, and a rule on sessions refuses any session booked, moved or given to the tutor inside it.
- **Do the modules fit?** The 2 hours hold the 30-minute first-session preparation (already paid by billing) and 1.5 hours for training. The 8 safety modules that hold matching have a guide time of about 70 minutes, so they fit. The rest of the starting course (about 2 hours more, with practice tasks checked by CLG) is due 4 weeks after the block, on later working days.
- **Due dates**: compulsory modules have no due date before a student is confirmed, so new tutors are not held from matching. Safety modules are due in the block and become overdue when it ends, which holds new matches until they are done.
- **Not finished in time**: 30 minutes before the first session (when the preparation time begins), the app checks once. If any safety module is not finished, admins are told straight away so CLG can decide whether the session goes ahead, and the tutor is reminded. The app does not cancel the session (Carla's 16 Nov 2026 rule: CLG may hold sessions by hand).
- They can train only from the start of the block on its day, or on a day with other work logged (any work logged under Log hours, except training itself, from 2 Jan 2027). The Training page and each module show the block and the "keep the whole 2 hours free" note.
- **Evidence.** Spaced, scheduled practice close to when skills are used helps them stick (Dunlosky et al., 2013; EEF Effective Professional Development guidance, 2021: build knowledge, then put it into practice).
- **Legal notes.** CLG's compulsory safety modules hold matching until done, so finishing them before the first session keeps the rule that a tutor is trained before working with a child (Child Safe Policy; SA Child Safe Environments guidance). The block is rostered, paid work on a day the tutor already works, so it counts towards the casual 2-hour minimum (Miscellaneous Award 2020; Post-Secondary Award 2020).

## 18. First session leeway and tutors of adults, 1 Jan 2027

Carla: "The session can not go ahead until the safety modules are done - or is this going to cause issues? Maybe have the ability to have leeway for the first session to go ahead (because they must have their checks by then anyway) - and if the student is an adult, the tutors no longer need to do all of these?" She then chose "Leeway for the first session".

- **Leeway.** The first session goes ahead even if the safety modules are not finished (30 minutes before it, admins and the tutor are told). The modules must be done at least 24 hours before the next session. From 24 hours before each later session, the app cancels it as a CLG cancellation (full credit, nothing for the family to pay, no pay for the tutor) until they are done. 24 hours gives the family notice. The tutor can finish them straight after the first session, as that day is a working day.
- **Tutors of adults.** Modules ticked "Only for tutors of children" (child safety 1 to 3) are optional for a tutor, not admin staff, whose current and booked students are all 18 or over (by date of birth, or listed as an adult learner with no date of birth). Conduct, boundaries, online sessions and privacy still apply to adults. Before such a tutor is matched with a student under 18, they must finish the child modules. If a student's details change so that one is under 18, the modules are needed again.
- **Pay.** Training is paid at the school rate for any tutor who has one; only a tutor who teaches tertiary students alone has training paid at the tertiary rate.
- **Legal notes.** SA law requires the checks (WWCC, RRHAN-EC for education) before working with children; CLG's training is its own safety step (National Principles 7: staff are trained in child safety), so a short, time-limited leeway for one session, with checks already cleared, keeps the law. Skipping child modules for adult-only tutors is safe because no child is involved, and the hold before a first child match keeps National Principle 7.
- **Evidence.** EEF guidance on professional development: training is most useful close to when it is applied; adult-only tutors do not apply child safety steps.

## 19. Lauren's name removed, 2 Jan 2027

The whole-app test found Lauren still named in the Practice task card, the tutor App guide, four training lessons, three quiz answers and three handbook pages. Lauren no longer works at CLG, and CLG's documents name people by role, not by name (Carla's notes of 21 and 27 Dec 2026). Her old jobs in that wording (first contact for sessions, bookings and families; checking term reviews; checking practice tasks) now say "CLG's admin team" or "CLG". Carla can change the words in Training setup and Handbooks. Migration `20270102800100_training_handbook_remove_lauren.sql` replaces only the exact old sentences, so any other edits stay.
