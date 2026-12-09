-- Summary: puts three documents into the CLG App so Carla can check them
-- and make them final there (Carla, 9 Dec 2026: "Can you put the documents
-- into the app?"). Nothing here holds anyone's personal details: these are
-- a contract template and two policies.
--
-- 1. The Part-time and Full-time Tutor Employment Contract (version 1, 18
--    Nov 2026) goes in as a DRAFT of the "Tutor, part-time or full-time"
--    template. Nobody sees it until the owner presses Publish under
--    Contracts > Templates. If the draft is still the app's starter
--    wording, it is replaced. If there is no draft, one is added. If the
--    owner has already edited the draft, it is left as it is and a notice
--    says so.
-- 2. The Child Safe Policy (version 0.1) and the Staff Code of Conduct
--    (version 0.1) go into their policy pages, NOT approved, so staff see
--    them with the "Draft" label until the owner ticks Approved. Wording is
--    only added where the page is still empty, so the owner's own wording
--    is never overwritten.
-- 3. In the casual and part-time drafts (never a published contract), the
--    Privacy Policy link now opens the app's own /privacy page, and the
--    Data Breach Response Plan is named without a link, because the old
--    links were private Claude pages tutors cannot open.
--
-- Source: the Claude Docs (contract 7MseYeYMbHspsBwZifYE6A, policy
-- X9PAk2dXuhFKpcwsPn1cpC, code JFWkbD2CVWMp49UCg8s7Kz), turned into the
-- simple Markdown the app shows. Left out of the app copies: the draft
-- notes, the "open questions" and "still to decide" lists, the picture
-- placeholder and the paper signature lines (staff sign in the app).
-- Changed to match Carla's decisions: quiet hours are 9pm to 5am (not 8pm
-- to 8am), and a national police check is not required (it is optional).
--
-- The documents' lines below are wording, not code, so they carry no
-- comments.
--
-- Safe to run more than once. Run after 20261204400100_add_ons_shop.sql.

do $do$ -- a one-off block
declare -- working values
  v_contract text := $pt$
| **Version** | **Published** | **Team** | **Responsible for this version** |
|---|---|---|---|
| 1 | 18 November 2026 | The CLG Team | Carla Gore |

## Details for this contract

The CLG app fills in these details from your records. A CLG admin types in anything the app cannot fill before the contract is sent to you.
| Detail | Entry |
|---|---|
| Tutor name | **[Tutor name]** |
| Email you use for the CLG app | **[Tutor email]** |
| Start date | **[Start date]** |
| Employment type | **[Full-time or Part-time]** |
| Agreed hours each week | **[Total weekly hours]** (pattern in Schedule C) |
| School tutoring classification | **[Miscellaneous Award level]** |
| Tertiary tutoring classification | **[Post-Secondary Award level, or Not applicable]** |
| Admin classification (only if CLG has accepted you for admin work) | **[Clerks Award level, or Not applicable]** |
| Your rates | Schedule B |

## The short version
- You are a part-time or full-time employee of CLG, paid weekly through Xero Payroll for your agreed hours, even if a family cancels.
- You get paid annual leave, paid personal and carer's leave, and paid public holidays on your usual working days.
- You must hold a current Working With Children Check and child safety training for the state of each learner you teach, and tell CLG straight away if anything changes.
- You follow CLG's [Child Safe Policy](https://claude.ai/artifact/X9PAk2dXuhFKpcwsPn1cpC) and [Staff Code of Conduct](https://claude.ai/artifact/JFWkbD2CVWMp49UCg8s7Kz) at all times.
- Give notice of changes in the CLG app: at least 2 weeks to ask for a change to your agreed pattern, and at least 4 weeks if you plan to leave (at the end of a school term where possible).
- CLG's materials and learner records stay with CLG. Do not copy or take them.
- After you sign, you read and acknowledge the Fair Work Information Statement (see Acknowledgements, after the signatures).

## 1. Your employment

1.1 This contract is between CLG Tutoring, ABN 61 247 841 912 (**CLG**), and **[Tutor name]** (**you**).

1.2 **Position:** Tutor. **Start date:** **[Start date]**. **Location:** online, at learners' homes, or at venues CLG arranges. For in-person sessions, you choose how far you will travel, measured in kilometres in a straight line from your home or from another address you set in the CLG app. You can set a different distance and address for each block of your agreed hours. **Work week:** Monday to Sunday.

1.3 **Employment type:** as shown in Details for this contract.
- **Full-time:** 38 ordinary hours a week, on the pattern in Schedule C.
- **Part-time:** fewer than 38 hours a week, on the regular pattern agreed in Schedule C. Your agreed hours are guaranteed each week.

1.4 **Awards and classifications:**
- School tutoring is covered by the [Miscellaneous Award 2020 (MA000104)](https://awards.fairwork.gov.au/MA000104.html), with tutors classified at Level 1 to Level 4.
- Tertiary and other post-school tutoring is covered by the [Educational Services (Post-Secondary Education) Award 2020 (MA000075)](https://awards.fairwork.gov.au/MA000075.html), with tutors classified as a Teacher and Tutor/Instructor, Level 1 to Level 4.
- Admin work that CLG has accepted you for is covered by the [Clerks (Private Sector) Award 2020 (MA000002)](https://awards.fairwork.gov.au/MA000002.html).

Your classifications are listed in Details for this contract. A classification sets the lowest rate the law allows for your work. It is not a limit on your pay: CLG may pay you more, and your pay is talked about at your regular check-ins (1.7). Where an award or the National Employment Standards give you more than this contract, they apply instead.

1.5 **Introductory period:** your first 3 months or your first 30 sessions, whichever comes first. During this period CLG observes at least one session and gives you feedback.

1.6 You report to Carla Gore (Director and Child Safety Officer). Day-to-day bookings may come from another CLG admin.

1.7 **Regular check-ins.** CLG meets with you at the end of your introductory period (1.5) and then at least every 6 months, and you can ask for a check-in at any time. A check-in is for you: how your sessions are going, what support or training would help, your goals, and your pay. CLG also uses it to give you feedback on your work.

1.8 **CLG visits to sessions.** A CLG representative may join any session, in person or online, to support you, check the quality of sessions and keep learners safe. CLG will usually tell the family (the parent or guardian, and the learner) beforehand. CLG may not tell you beforehand, so that it sees sessions as they normally run.

1.9 **If you were a casual tutor with CLG,** this contract replaces your casual contract from the start date. Your earlier service with CLG still counts where the law says it does.

## 2. Pay

2.1 You are paid your agreed hours each week at your rates in Schedule B, with no casual loading. A CLG admin enters your rates in the CLG app.
| Type of work | Award and classification | Your rate |
|---|---|---|
| School tutoring | Miscellaneous Award 2020, Level 1 to Level 4 | Your school rate in Schedule B, never below the award rate for your level |
| Tertiary and other post-school tutoring | Educational Services (Post-Secondary Education) Award 2020, Teacher and Tutor/Instructor, Level 1 to Level 4 | Your tertiary rate in Schedule B, never below the award rate for your level |
| Admin (only if CLG has accepted you for admin work) | Clerks (Private Sector) Award 2020 | Your admin rate in Schedule B, never below the award rate for your level |

Where an award sets a higher rate for the time you work, such as weekday evenings after 7pm, mornings before 7am, weekends or public holidays, CLG pays that higher rate.

2.2 For each school lesson you are also paid 15 minutes, counted in your hours: 5 minutes to write the session summary in the CLG app and 10 minutes to prepare. Your total pay for all time worked must never fall below the minimum the law sets. CLG checks this each pay run and tops up your pay if needed.

2.3 **Tertiary and other post-school lessons.** Each hour of teaching counts as 1.25 hours of work, which covers preparation, marking, the session summary and consultation (Post-Secondary Award clause 14.3(c)). This replaces the 15 minutes in 2.2 for these lessons. On any day you teach these lessons, you are rostered for at least 2 hours in a row (Post-Secondary Award clause 10.4).

2.4 **Breaks.** You must have an unpaid meal break of at least 30 minutes before you work more than 5 hours in a row. Your meal break is set in your agreed pattern (Schedule C). Other gaps between lessons inside your agreed hours are paid, and CLG may fill them with other work.

2.5 **Cancellations and no-shows.** If a family cancels, or a learner does not attend, you are still paid your agreed hours. CLG may fill that time with another learner, preparation, training, or set tutor admin duties if CLG has accepted you for admin work.

2.6 **When a learner does not arrive.** If a learner has not arrived 15 minutes after the start, and neither the family nor CLG has told you the learner is running late, record a no-show in the CLG app. You do not need to stay at the venue or in the online meeting. For the rest of the session time, keep working on the training, preparation or other work CLG has set for you in the CLG app, and record what you did (2.7). If the family or CLG has told you the learner is running late, wait, and run the session until its normal finish time (the family loses the time they missed).

2.7 **Recording work outside lessons.** For any paid time outside a lesson, such as training, extra preparation, admin, or work during a no-show, record in the CLG app what you did and how long it took. Your notes must be clear enough for CLG to check that the work was done. CLG reviews these records and may ask you about them. Not doing the work set for paid time is a performance matter (3.8).

2.8 **Extra hours and overtime.** CLG must ask you first.
- **Full-time:** hours beyond an average of 38 a week, or beyond 10 hours in a day (12 if agreed), are overtime (Miscellaneous Award clauses 13.5 and 19.1).
- **Part-time:** hours beyond your agreed pattern are overtime (Miscellaneous Award clause 19.1; Post-Secondary Award clause 10.6). If you and CLG agree in writing, before the hours are worked, to change your pattern for a week or longer, the new hours become your agreed hours and are paid at your normal rate (Miscellaneous Award clause 10.3; Post-Secondary Award clause 10.3).
- Overtime is paid at the award rate (Miscellaneous Award: 150% for the first 3 hours, then 200%).

2.9 **More than one type of work.** If your pattern includes different types of work, such as school tutoring and admin, Schedule C shows the hours of each type. Each type is paid at its own rate in Schedule B, for the time you spend on it.

2.10 **How pay works.** You confirm each lesson in the CLG app after it ends. CLG pays weekly through Xero Payroll, with a payslip available within 1 working day of payment.

2.11 **Superannuation** is paid on top of your pay into your chosen fund at the legal rate (currently 12%), on each payday (Payday Super, from 1 July 2026). Your fund can take several business days to receive and show it. The law allows up to 7 business days after payday, or up to 20 business days for the first payment to a new fund.

2.12 **Travel.** Travel time and costs to, from and between home sessions are not paid, so CLG books home sessions for at least 2 hours. Your total pay for each working period still meets the award minimum (2.2).

2.13 **Accepting pay.** If you accept pay under this contract and keep working without telling CLG in writing that you disagree with its terms, this also shows that you accept this contract and the acknowledgements below, in addition to your signature.

## 3. Hours, your pattern and notice of changes

3.1 **Your agreed pattern.** Before you start, you and CLG agree in writing the hours each week, the days, the start and finish times each day, your meal break, and any weeks off (such as school holidays). These are set out in Schedule C. Changes to the pattern must be agreed in writing.

3.2 **School holidays.** Your pattern can include holiday weeks with fewer hours or none, as long as this is agreed in writing up front. Otherwise CLG will offer admin, training or preparation work during the holidays to keep your agreed hours.

3.3 **Adequate notice.** Learners do best with a steady tutor and routine, so please give:
| Change | Notice to CLG |
|---|---|
| Ending your work with CLG | At least 4 weeks, at the end of a school term where possible |
| Asking to change your agreed pattern | At least 2 weeks |
| Planned leave | At least 4 weeks for annual leave; as early as you can for other leave |
| Illness or emergency | As soon as you know, and at least 2 hours before the session when you can |

Give every notice in the CLG app. For leave or time away, add your dates once under **Sessions > Away dates**. This covers every session in those dates, so you do not need to give notice for each session. For illness or an emergency on the day, also phone or message CLG straight away, because away dates take 2 hours to apply. To end your employment, send CLG your notice in writing through the CLG app or by email.

3.4 Tell CLG, not the family. CLG tells the family and arranges a replacement, so the family hears one clear message.

3.5 CLG will give you as much notice as it can of any change to your sessions. A change to one of your sessions, such as a new day, time, place or learner, is only official once you agree to it in the CLG app. A family or CLG cancelling a session is not a change that needs your agreement (see 2.5).

3.6 **Being on time.** Arrive, or log in, ready to start at the session time. If you will be late, tell CLG and the family in the CLG app as soon as you know. You are paid only for the time you work: if you start late, the time you missed is not paid, unless you make it up that day as CLG agrees. CLG records lateness. Being late without a good reason is a performance matter (3.8).

3.7 **Contact outside working hours.** You do not have to read or answer work messages outside your working hours unless it is reasonable for CLG to contact you (the right to disconnect). Reasonable reasons include a change or cancellation of a session within the next 24 hours, a child safety matter, a check that is about to expire, or a question about a learner you teach that only you can answer. Only a child safety matter needs an answer straight away. Anything else can wait until your next working time, unless it affects your next session. Quiet hours are 9pm to 5am (the family's local time). The CLG app holds messages to families sent during quiet hours until 5am, and anything sent or done in the CLG app during quiet hours counts as sent or done at 5am.

3.8 **If there is a concern about your work.** If CLG is concerned about your work, for example lateness, missed sessions, set work not done, or poor session notes, CLG will first talk with you and agree how to fix it. If the concern continues, CLG will give you a written warning that says what must change and by when. If it still continues after a written warning, CLG may end your employment (section 8). Serious misconduct is dealt with under 8.2.

## 4. Screening checks

4.1 This job is conditional on you holding, and keeping current, all of these:
| Check | Rule |
|---|---|
| Working With Children Check | Current for the state of every learner you teach |
| Child safety training | RRHAN-EC Fundamentals, plus Masterclass when due, for South Australian learners |
| First aid certificate | Upload with its expiry date if you hold one **(optional, not required)** |
| Right to work in Australia | Before your first session |

A National Police Check is not required, because the Working With Children Check already includes a criminal history check.

4.2 You must upload a copy of each certificate or check document to the CLG app, with its number and expiry date, and upload the new copy each time you renew. CLG verifies each one. Copies are stored privately: only you and CLG admins can open them. CLG keeps them, and its screening records, for 7 years after your employment ends, then deletes them, as set out in the [Privacy Policy](/privacy).

4.3 **Tell CLG within 24 hours** if you are charged with or convicted of an offence, if any check is suspended, refused, cancelled or under review, or if you become subject to an order involving children.

4.4 **No current check, no sessions.** If a check lapses, you cannot run sessions until it is renewed. CLG may give you other work during that time, or ask you to take leave. CLG may end your employment if a check is refused or cancelled.

4.5 You may only be matched with learners in states where you hold the right checks. The checks follow the learner's state, not yours: for example, a tutor living in Victoria who teaches a South Australian learner online needs the South Australian checks. CLG may ask you to get the checks for another state. The more states you hold checks for, the more learners you can be matched with.

## 5. Child safety and conduct

5.1 You must follow CLG's [Child Safe Policy](https://claude.ai/artifact/X9PAk2dXuhFKpcwsPn1cpC) and [Staff Code of Conduct](https://claude.ai/artifact/JFWkbD2CVWMp49UCg8s7Kz). They form part of this contract. Once they are published in the CLG app, the version in the app applies. A serious breach may lead to dismissal.

5.2 **Home sessions.** A parent or guardian aged 18 or over must be in the home from the start of the session until the whole session is complete. If no adult is home when you arrive, do not start the session. If the adult leaves before the session is complete, stop the session. In either case, leave safely and tell CLG straight away. Work in a shared space of the home, never a bedroom with the door closed.

5.3 **Contact.** Only contact learners and families through CLG's channels (the CLG app and CLG's Teams). Never use personal phones, personal email or social media with learners. Never meet a learner outside a booked session, or drive them anywhere.

5.4 **Recording.** Never record a session, or take photos of a learner, unless CLG has written consent from the parent or guardian first.

5.5 **Gifts.** You may accept a small gift worth up to $100, and must record it in the CLG app. Never accept cash, or gifts worth more than $100. Never give gifts to a learner.

5.6 **Reporting concerns.** If you are worried about a child's safety, you must report it, whatever your state's mandatory reporting law says. If a child is in immediate danger, call 000. Then report to the child protection line for the child's state as soon as you reasonably can (in South Australia, the Child Abuse Report Line on 13 14 78), and tell the Child Safety Officer, Carla Gore. Telling CLG does not replace your own duty to report. In South Australia, tutors are mandated notifiers under the Children and Young People (Safety) Act 2017, so failing to report a reasonable suspicion of harm can be an offence. Concerns about Carla go to Emma, the deputy Child Safety Officer.

5.7 **Safety at work.** CLG will take reasonable steps to keep you safe, as required by the Work Health and Safety Act 2012 (SA). If you feel unsafe at a session, leave and tell CLG. You will be paid for that session.

5.8 **Checking writing for child safety.** To keep children safe, the CLG app checks what is written in it, including your session summaries and notes, for words that may point to a risk to a child. A match is seen only by CLG's Child Safety Officer or deputy, who decide whether any action is needed. Nothing happens automatically. This clause is your written notice of this check, wherever you work.

## 6. Confidentiality, privacy and CLG materials

6.1 **Confidential information** includes learner and family details, session notes, progress records, prices, and CLG's methods and plans. Use it only to do your job. Do not share it with anyone outside CLG, during or after your employment.

6.2 **Privacy.** Handle personal information as set out in CLG's [Privacy Policy](/privacy). Keep learner records in the CLG app only, not on personal devices, personal cloud storage or paper you take home. Report any lost device, wrong message or other possible data breach to CLG within 24 hours, so CLG can follow its Data Breach Response Plan.

6.3 **CLG materials stay with CLG.** Lesson plans, worksheets, resources, templates and records that CLG gives you, or that you create for CLG while working for CLG, belong to CLG. You must not copy, download for personal use, share, sell or take them, during or after your employment.

6.4 Materials you made before joining CLG stay yours. List them in Schedule A. If you use them in CLG sessions, you give CLG a free licence to keep using them, unless you mark them "Not for CLG use" in Schedule A.

6.5 **When you leave,** return or delete all CLG materials and confidential information and confirm this in writing. CLG removes your app access on your last day.

6.6 **Families.** For 12 months after you leave, you must not approach any family that you know has dealt with CLG in any way while you worked for CLG (for example as a client, or by enquiring or booking), to offer them tutoring privately or through another business. If a court finds 12 months too long, the period is 6 months, and if that is too long, 3 months.

6.7 **Work outside CLG.** While you work for CLG, you must tell CLG, through the CLG app, about any educational support or administrative role you do outside CLG, paid or unpaid. This includes tutoring privately or through another business. Tell CLG before you start the role, and again if it changes or ends.

## 7. Leave

7.1 **Annual leave:** 4 weeks a year (pro rata for part-time, based on your agreed hours), building up from your start date. Please give at least 4 weeks' notice of planned annual leave, ideally in school holidays.

7.2 **Personal and carer's leave:** 10 days a year (pro rata for part-time), paid, for when you are sick or injured, or caring for a family or household member. CLG may ask for evidence, such as a medical certificate.

7.3 **Compassionate leave:** 2 days paid each time a member of your immediate family or household dies, or has a life-threatening illness or injury.

7.4 **Family and domestic violence leave:** 10 days of paid leave each year, paid at your full rate for the hours you would have worked. CLG keeps these requests confidential.

7.5 **Public holidays:** you are paid for a public holiday that falls on one of your usual working days, at your normal rate for the hours you would have worked.

7.6 **Other leave:** community service leave (such as jury duty), parental leave, and long service leave under the Long Service Leave Act 1987 (SA): 13 weeks after 10 years of continuous service (or a pro rata amount after 7 years), paid at your ordinary rate for your agreed hours.

## 8. Ending employment, policies and disputes

8.1 **Ending employment.** Either side can end this contract by giving notice in writing. CLG gives at least 4 weeks' notice, or pay instead, plus 1 more week if you are over 45 and have worked for CLG for at least 2 years. You agree to give at least 4 weeks' notice, at the end of a school term where possible, so learners can be handed over well.

8.2 CLG may end your employment straight away for serious misconduct, a child safety breach, or if a required check is refused or cancelled.

8.3 **Policies.** You must follow CLG's policies as they are updated. Policies are not part of this contract, except the [Child Safe Policy](https://claude.ai/artifact/X9PAk2dXuhFKpcwsPn1cpC) and [Staff Code of Conduct](https://claude.ai/artifact/JFWkbD2CVWMp49UCg8s7Kz) (5.1).

How We Do Things sets out CLG's values and ways of working, including how problems are solved and when Carla is told. You must follow it. It is a CLG policy and does not form part of this contract.

8.4 **Disputes.** Raise any concern with Carla Gore first. If it is not resolved, either side may contact the [Fair Work Ombudsman](https://www.fairwork.gov.au) or the Fair Work Commission.

8.5 **Changes** to this contract must be agreed in writing.

## Signatures

Signing in the CLG app (typing your full name and pressing Accept) is your signature.
|  | Name | Signature | Date |
|---|---|---|---|
| For CLG | Carla Gore, Director |  |  |
| Tutor | **[Tutor name]** |  |  |

## Acknowledgements

After signing, open and read each document below, then acknowledge it in the CLG app. Each acknowledgement is signed and dated separately. By acknowledging, you confirm that CLG gave you the document as a link and that you have read it. For the Child Safe Policy, Staff Code of Conduct and How We Do Things, you also confirm that you agree to follow them. Each policy is acknowledged separately, and again each time CLG publishes a new version of it.
| Document | I have read it (signature) | Date |
|---|---|---|
| [Fair Work Information Statement](https://www.fairwork.gov.au/employment-conditions/information-statements/fair-work-information-statement) |  |  |
| [Child Safe Policy](https://claude.ai/artifact/X9PAk2dXuhFKpcwsPn1cpC) |  |  |
| [Staff Code of Conduct](https://claude.ai/artifact/JFWkbD2CVWMp49UCg8s7Kz) |  |  |
| How We Do Things |  |  |

## Schedule A: your own materials

List any materials you made before joining CLG that stay yours (6.4). They remain your property. If you use one in a CLG session, CLG may keep using it for free, unless you mark it "Not for CLG use" below. Leave the table blank if you have none.
| Item | Short description (type, subject, year level) | Date made | CLG may use it (yes, or Not for CLG use) |
|---|---|---|---|
| 1 |  |  |  |
| 2 |  |  |  |
| 3 |  |  |  |

## Schedule B: your rates

Entered by a CLG admin in the CLG app. If a rate changes, CLG updates the app and tells you in writing before the change.
| Type of work | Classification | Hourly rate | From date |
|---|---|---|---|
| School tutoring (Miscellaneous Award) | **[Miscellaneous Award level]** | **[School tutoring rate]** | **[School tutoring rate from]** |
| Tertiary and other post-school tutoring (Post-Secondary Award) | **[Post-Secondary Award level, or Not applicable]** | **[Tertiary tutoring rate, or Not applicable]** | **[Tertiary tutoring rate from, or Not applicable]** |
| Admin (Clerks Award) | **[Clerks Award level, or Not applicable]** | **[Admin rate, or Not applicable]** | **[Admin rate from, or Not applicable]** |

## Schedule C: agreed weekly pattern

Filled in by a CLG admin in the CLG app and agreed with you.
| Day | Start | Finish | Meal break | Hours | Type of work (school tutoring, tertiary tutoring, admin) |
|---|---|---|---|---|---|
| **[Day 1]** | **[Start 1]** | **[Finish 1]** | **[Break 1]** | **[Hours 1]** | **[Type 1]** |
| **[Day 2, or Not applicable]** | **[Start 2, or Not applicable]** | **[Finish 2, or Not applicable]** | **[Break 2, or Not applicable]** | **[Hours 2, or Not applicable]** | **[Type 2, or Not applicable]** |
| **[Day 3, or Not applicable]** | **[Start 3, or Not applicable]** | **[Finish 3, or Not applicable]** | **[Break 3, or Not applicable]** | **[Hours 3, or Not applicable]** | **[Type 3, or Not applicable]** |

Total hours each week: **[Total weekly hours]**. Weeks when no work is needed (such as school holidays): **[Weeks off, or None]**.
$pt$; -- the part-time and full-time contract wording
  v_policy text := $cs$
Version 0.1 · 26 October 2026

## 1. Our commitment

CLG (Confidently Learn Grow) puts the safety and wellbeing of every child first, in every service, online and in person. We have zero tolerance for abuse, neglect, grooming, bullying and exploitation of children.

We commit to:
- Listen to children and take what they say seriously.
- Involve parents and carers in keeping their children safe.
- Employ only people who are suitable to work with children, and train and supervise them.
- Design our app, online sessions and materials to reduce the chance of harm.
- Act quickly and report to the right authority when a child may be at risk.
- Respect every child's culture, identity, abilities and needs.

Everyone who works for or with CLG must read, sign and follow this policy.

## 2. Scope

This policy covers every person, service and place where CLG works with children (anyone under 18).
| Covers | Includes |
|---|---|
| People | Directors, employed tutors, admin staff, contractors, volunteers, work experience students and anyone else acting for CLG |
| Services | Tutoring and every other kind of educational support CLG offers, now and in future |
| Places | Online sessions (Teams now, CLG's own video later), the CLG app (web, phone and PC), messages and email, and any in-person session |
| Content | CLG learning materials, uploaded work (including NAPLAN reports), educational games and session summaries |
| Locations | Every Australian state and territory. Today all students live in SA and one tutor works from Victoria. Appendix A lists each state's rules. Other countries are added before CLG launches there |

Students aged 18 and over (for example tertiary students) are not children under the law. CLG still applies the same code of conduct to all students, and treats an adult student who may be vulnerable with the same care.

## 3. Standards and laws this policy follows

This policy is built on the 10 [National Principles for Child Safe Organisations](https://www.childsafety.gov.au/what-we-do/child-safe-organisations/national-principles-child-safe-organisations). Every state and territory's child safe rules are built on these principles, so meeting them gives CLG one standard that works across Australia. Each state's extra steps are in Appendix A (see also [Education Standards Board](https://esb.sa.gov.au/news/requirements-comply-child-safety-legislation-sa)).
| National Principle | Where this policy covers it |
|---|---|
| 1. Child safety and wellbeing is embedded in leadership, governance and culture | Sections 1, 4 |
| 2. Children are informed about their rights, participate in decisions and are taken seriously | Section 8 |
| 3. Families and communities are informed and involved | Section 8 |
| 4. Equity is upheld and diverse needs are respected | Section 8 |
| 5. People working with children are suitable and supported | Section 6 |
| 6. Complaint and concern processes are child focused | Sections 8, 9, 10 |
| 7. Staff are equipped through ongoing education and training | Section 6 |
| 8. Physical and online environments promote safety and minimise harm | Section 7 |
| 9. Implementation is regularly reviewed and improved | Section 12 |
| 10. Policies and procedures document how the organisation is safe | This policy |

Laws and codes that apply or that CLG follows by choice:
| Law or code | What it means for CLG | Status |
|---|---|---|
| State and territory child safe schemes (for example SA's Children and Young People (Safety) Act 2017, the NSW and Victorian Child Safe Standards, Queensland's Child Safe Organisations Act 2024 and Tasmania's Child and Youth Safe Organisations Act 2023) | Most states now require organisations that work with children to meet child safe standards based on the National Principles. CLG meets the National Principles everywhere, so it starts from the common base, then adds each state's extra steps (Appendix A) | Whether each scheme covers private educational support is to confirm, state by state |
| Mandatory reporting laws in each state | Who must report, and what, differs by state. CLG's own rule is simpler: every CLG worker reports a reasonable suspicion of harm, whether or not their state's law requires it (section 9) | Applies everywhere |
| Working with children laws in each state | Anyone doing child-related work needs a check valid in the state where the children are (Appendix A) | Applies |
| Privacy Act 1988 (Cth) and OAIC Children's Online Privacy Code | Rules for handling children's personal information online | CLG follows by choice (turnover under $3m); see section 11 |
| Online Safety Act 2021 (Cth) | eSafety Commissioner handles cyberbullying and image-based abuse reports | Reporting route in section 9 |

## 4. Roles and responsibilities

Carla, as director, is accountable for child safety at CLG and is the Child Safety Officer. All concerns come to Carla, unless a concern is about Carla, in which case it goes to Lauren.
| Role | Responsibilities |
|---|---|
| Director (Carla) | Approves this policy, makes sure it is resourced, sees all serious concerns, reports child safety to any future board or investors |
| Child Safety Officer (Carla) | Receives every concern and confidential flag, makes or supports reports to authorities, keeps records, runs training, reviews this policy |
| Deputy Child Safety Officer and adviser for concerns about Carla (Lauren) | Steps in when Carla is away, receives and handles any concern or flag about Carla, and can involve outside help (CLG's lawyer, once appointed) where needed |
| Tutors | Follow the code of conduct, keep WWCC, first aid certificate (if held) and training current, report concerns the same day, write session summaries |
| Admin staff | Follow the code of conduct, check screening before a tutor is matched, pass on any concern they see |
| Parents and carers | Stay in the family's Teams team or app space, tell CLG about concerns, help their child understand their rights |
| Students | Encouraged to speak up, using the app's flag or any trusted adult |

If a concern is about the director, it goes to Lauren as adviser, who can involve outside help (such as a lawyer) where needed.

## 5. Child safe code of conduct

Every CLG worker signs this code before their first session and again each year. Breaking it can lead to removal from sessions, dismissal and a report to authorities.

**Always**
- Treat every child with respect, patience and kindness, and use language suited to their age.
- Contact students and families only through CLG channels: the family's Teams team, the CLG app and CLG email.
- Keep a parent or carer able to see every message and session for students under 16. For students 16 and 17, keep messages in channels the family and CLG admin can see.
- Run sessions in a quiet, neutral, professional space, dressed appropriately, with a blurred or plain background.
- Write a session summary after every session, as CLG requires.
- Report any concern, breach of this code or disclosure the same day (section 9).

**Never**
- Message, call, email or video call a student privately, or from a personal account or phone number.
- Connect with students on social media, gaming platforms or private chat apps.
- Meet a student outside a booked CLG session, or drive a student anywhere.
- Take, keep or share photos, video or recordings of a student, except through the app with the family's consent.
- Give or accept gifts worth more than $100, or give money, or accept any gift without telling CLG.
- Use physical contact, except to keep a child safe from immediate harm.
- Ask a child to keep a secret, or promise to keep one.
- Use sexual, humiliating, discriminatory or threatening language or behaviour, or ignore it from others.
- Work while your WWCC or required training has expired.

**In-person sessions (most CLG sessions today)**
- Sessions at home happen in a shared, open area, with a parent or carer present in the home at all times.
- Doors stay open, and the tutor is never alone with a child in a closed room.
- The tutor leaves if no responsible adult is present, and tells CLG.

## 6. Recruitment, screening and training

No one works with a CLG student until every check below is done and recorded in the app. Tutors upload a copy of each check and certificate, which only the tutor and CLG admins can open. The app blocks matching and session booking for anyone whose check is missing or expired. Contracts and check details move out of email into the app, so no check can expire without CLG and the tutor knowing.
| Step | What CLG does | When |
|---|---|---|
| Job ad and role description | States CLG's child safe commitment and that screening is required | Every role |
| Interview | Includes values and behaviour questions about working with children and online boundaries | Before offer |
| Identity and qualifications | Sights photo ID and checks qualifications | Before offer |
| Referee checks | At least 2 referees, one asked directly about suitability to work with children | Before offer |
| WWCC | Checks the WWCC is valid for the state where each of the worker's students lives, and in the state the worker works from, including for online-only work. Appendix A names each state's check, verifies it with the issuing agency, records number and expiry | Before first session; app reminders 60 and 30 days before expiry |
| First aid certificate (if held) | Tutor uploads a copy of any first aid certificate they hold; CLG records its expiry date | When the tutor adds it; app reminders 60 and 30 days before expiry |
| Child protection and reporting training recognised in the state where the worker's students live (in SA, RRHAN-EC Fundamentals and Masterclass; see Appendix A) | Records completion and expiry dates | Before first session; refreshed before expiry |
| Induction | Reads and signs this policy and the code of conduct; learns how to use the concern flag and the reporting routes | Before first session |
| Probation and supervision | Spot checks of session summaries and messages; regular check-ins with the Child Safety Officer | First 3 to 6 months, then ongoing |
| Annual refresher | Re-signs the code; short training on online safety, grooming signs and reporting | Every year |

If a WWCC is barred, suspended or expires, the worker stops all contact with students at once and the Child Safety Officer is told.

## 7. Online sessions, messaging and materials

All contact with students happens in spaces CLG controls and that a parent and CLG admin can see. There is no private tutor-to-child chat anywhere in CLG.

**Online sessions**
- Sessions run only through the link CLG provides: the family's Teams team and the student's channel now, CLG's own video later.
- A parent or carer is a member of the family's team and can join or check in at any time.
- Students join from a shared space at home, not a bedroom, where possible. Tutors gently ask to move if a student joins from a bedroom.
- Sessions are not recorded. Any future recording needs written agreement from CLG and the family, and is kept in CLG's system only.
- Tutors share only their lesson screen, close personal tabs and notifications, and never ask a student to share anything beyond their work.
- If a session drops, the tutor reconnects through the same CLG link, never a personal one.

**Messaging**
- Messages go in the student's channel or the app, where a parent and CLG admin can read them.
- Tutors message only about learning and scheduling. Quiet hours are 9pm to 5am (the family's local time). Messages to a family sent during quiet hours are held by the app and delivered at 5am.
- No messages that are disappearing, private or sent from personal accounts.
- The app keeps a full message history that tutors cannot delete.

**Materials, uploads and games**
- Tutors use CLG-approved materials stored in the app, matched to the student's level.
- External websites, videos and games are checked by CLG before use and must be age-appropriate and free of chat with strangers.
- Uploaded work and NAPLAN reports are seen only by the family, the student's assigned tutors and CLG admin.
- Photos of work must not show the child's face or other people.

**Online harms tutors watch for**
- Grooming signs: an adult seeking secret contact, gifts, flattery or moving to another app.
- Cyberbullying, sextortion and image-based abuse.
- A child mentioning a new online "friend" asking for photos or secrecy.

Any of these is a concern to report under section 9.

## 8. Children's voice, families and complaints

Students and parents can raise any worry, including a private flag about a tutor that the tutor never sees.

**Children's voice**
- At sign-up, each student gets a short, age-appropriate explanation of their rights, what a tutor should and should not do, and how to ask for help.
- Students can see a "Help, I am worried" button in the app at all times, with simple words and pictures for younger children.
- CLG asks students for feedback about how safe and comfortable they feel, including in the end-of-period check-in two weeks before each education period ends.

**Families**
- Families get this policy and the code of conduct at enrolment, and are told when it changes.
- Parents can see their child's sessions, summaries and messages.

**Equity and diverse needs**

CLG pays extra attention to the safety of Aboriginal and Torres Strait Islander children, children with disability, children from culturally and linguistically diverse backgrounds and LGBTIQA+ young people. Tutors respect culture and identity, adapt communication to each child, and treat racism and discrimination as concerns.

**Confidential flagging of tutors**
| Rule | Detail |
|---|---|
| Who can flag | Any student or parent, about any tutor or CLG worker |
| Who sees it | Only Carla, or Lauren when the flag is about Carla |
| Tutor notified? | No. The tutor sees no change in the app and is not told who flagged |
| Two types | "I am worried about safety" goes to the concern route in section 10; "I am unhappy with teaching" goes to a service review |
| Response time | Safety flags: same day, and acknowledged to the person who flagged. Service flags: within 2 business days |
| Telling the tutor later | Only when CLG decides it is safe and fair, and only after checking with police or child protection if they are involved |
| No punishment | No child or family is treated worse for raising a concern |

The tutor still gets fair treatment: they are told the substance of any allegation and can respond before CLG makes a final decision, unless authorities ask CLG to wait.

## 9. Reporting concerns

If a child is in immediate danger, call 000 first. Otherwise, a worker with a reasonable suspicion of harm reports to child protection in the state where the child lives, then tells CLG the same day. Telling CLG never replaces the report to authorities. This is CLG's rule for every worker in every state, even where the state's law does not make that worker a mandatory reporter.

**What every worker does**
1. Make the child safe. If there is immediate danger, call 000.
2. Listen calmly. Do not question in detail, investigate or promise to keep a secret. Tell the child you will get help.
3. Report to child protection in the state where the child lives (table below) as soon as practicable. Serious or urgent concerns always go by phone, never by an online form.
4. Tell the Child Safety Officer the same day, through the app's concern flag or by phone.
5. Write down what you saw or heard, in the child's own words, with date and time. Do not share it with anyone else.

**Child protection reporting lines**
| State or territory | Who to contact |
|---|---|
| South Australia | Child Abuse Report Line (CARL) 13 14 78, 24 hours. Registered mandated notifiers can use e-CARL online for non-urgent reports only |
| New South Wales | Child Protection Helpline 13 21 11 |
| Victoria | Business hours (8:45am to 5pm): Child Protection for the child's area: North 1300 598 521, South 1300 555 526, East 1300 360 452, West 1300 360 462. After hours: 13 12 78 |
| Queensland | Business hours: Regional Intake Service for the child's area. After hours: 1800 177 135, 24/7. Not sure who to call: 13 74 68 |
| Western Australia | Central Intake Team 1800 273 889. After hours: Crisis Care (08) 9223 1111 |
| Tasmania | Strong Families Safe Kids Advice and Referral Line 1800 000 123 |
| ACT | Child and Youth Protection Services 1300 556 729, or the online Child Concern Report |
| Northern Territory | Child Abuse Hotline 1800 700 250 |

Numbers checked on 26 October 2026 against state government pages and Sport Integrity Australia's 2026 reporting guide (Sources). Check them again at each yearly review.

**Other routes**
| Concern | Where to report |
|---|---|
| Online child sexual exploitation or sextortion | Australian Centre to Counter Child Exploitation (ACCCE), accce.gov.au/report, and police |
| Cyberbullying or image-based abuse | eSafety Commissioner, esafety.gov.au/report |
| A crime against a child | Police, 000 in an emergency or 131 444 otherwise |
| A child who wants to talk to someone | Kids Helpline, 1800 55 1800, 24 hours |

Outside Australia, the routes for each country are added to this table before CLG enrols students there.

## 10. Responding to concerns and the app's concern flag

The app's concern flag sends every safety concern down one route, and picks the reporting line from the state where the child lives, as recorded in their profile.

The flag never replaces a worker's own duty to report. It shows the right number, records that a report was made, and alerts CLG. For now the route is the same shape in every Australian state, with only the phone numbers and online systems changing (section 9).

**What the Child Safety Officer does**
1. Confirms the child is safe and that a report to child protection or police has been made where needed. If not, makes it.
2. If the concern is about a CLG worker, removes them from that child's sessions straight away, without telling them why until police or child protection say it is safe. Their access to that child's records is switched off.
3. Supports the child and family, and offers contacts such as Kids Helpline.
4. Records every step in the app's restricted child safety log.
5. Where the concern is about a worker, follows a fair process before any final decision, and considers whether a WWCC agency must be told.
6. Reviews what happened and changes this policy or the app if something should be done differently.

**App rules this creates**
- The flag is on every screen for students, parents and tutors, and works without an app download.
- A child's state is a required profile field, so the route is always known.
- Safety flags cannot be deleted or edited after sending, and are hidden from the tutor named in them.

## 11. Privacy and records

Child safety records are kept for at least 45 years, locked to Carla, and to Lauren for concerns about Carla.
- CLG follows the Australian Privacy Principles and the OAIC Children's Online Privacy Code by choice, even though its turnover is under $3 million. Where the app or a CLG practice might not meet the Code, it is flagged to Carla before it goes live.
- Concerns and confidential flags are stored apart from learning records, so tutors and general admin cannot see them.
- CLG shares child safety information only with the people who need it to keep the child safe, and with authorities as the law allows or requires (each state has its own information sharing rules, listed in Appendix A where known).
- Children under 16 use their parent's account, and students 16 and 17 have their own login linked to a parent, as set out in CLG's app foundation plan.
- Records include: who raised the concern and when, what was seen or said, who was told, reports made to authorities (with reference numbers) and every action taken.
- Worker screening records (WWCC, first aid certificate, training, references) are kept for 7 years after employment ends.

## 12. Review and continuous improvement

CLG reviews this policy every year, after any serious incident, and before entering a new state or country. Some state laws set a maximum time between reviews (for example 5 years in SA); a yearly review meets them all.
- Each review asks students, families and tutors what is working, starting with the pilot group (Carla, Lauren, Amy and their students).
- The Child Safety Officer reports to the director each term on concerns raised (numbers only, no names), screening expiries, training completion and app changes.
- Where a state requires CLG to register with, or lodge a compliance statement with, its child safe regulator, CLG updates it after each review (Appendix A).
- Before CLG enrols its first student or hires its first worker in a new state, admin checks that state's row in Appendix A and confirms any extra steps. Every change is listed in the version table below.
| Version | Date | Change | Approved by |
|---|---|---|---|
| 0.1 | 26 October 2026 | First draft for review, rewritten for Australia-wide use | Not yet approved |

## Appendix A. State and territory guide

The policy above applies everywhere; this table lists what changes by state. Reporting lines are in section 9.
| State or territory | Working with children check (issuer) | Child safe scheme (regulator) | Covers CLG? |
|---|---|---|---|
| South Australia | Working With Children Check (Department of Human Services) | Children and Young People (Safety) Act 2017, s 114 to 115 (Department of Human Services) | To confirm; CLG follows it now, as all students are in SA |
| New South Wales | Working With Children Check (Office of the Children's Guardian) | NSW Child Safe Scheme and Child Safe Standards (Office of the Children's Guardian) | To confirm before enrolling NSW students |
| Victoria | Working with Children Check (Working with Children Check Victoria); from 19 October 2026 applicants must first complete WWC Child Safety Training. The scheme lists private tuition and counts online contact | Victorian Child Safe Standards, 11 standards (Commission for Children and Young People) | To confirm before enrolling Victorian students |
| Queensland | Blue Card (Blue Card Services) | Child Safe Organisations Act 2024, standards in force since 1 October 2025 (Queensland Family and Child Commission) | To confirm against Schedule 1 of the Act |
| Western Australia | Working with Children Check (Department of Communities) | No state law found yet; follow the National Principles | To confirm |
| Tasmania | Registration to Work with Vulnerable People | Child and Youth Safe Organisations Act 2023 (Independent Regulator) | To confirm |
| ACT | Working with Vulnerable People registration (Access Canberra) | ACT child safe standards scheme | To confirm |
| Northern Territory | Ochre Card (SAFE NT) | No state law found yet; follow the National Principles | To confirm |

**Extra steps by state (known so far)**
| State | Extra steps for CLG |
|---|---|
| South Australia | Check with the Department of Human Services whether CLG must lodge a child safe environments compliance statement; review the policy at least every 5 years; RRHAN-EC Fundamentals and Masterclass for tutors; e-CARL online reports only for non-urgent concerns by registered notifiers; share information under SA's Information Sharing Guidelines |
| Victoria | Workers need WWC Child Safety Training before applying for a check (from 19 October 2026); online contact with children counts as direct contact |
| Other states | Confirm the regulator's requirements before CLG's first student or worker there, and add a row here |

The check names and schemes in this table come partly from general knowledge. Confirm each row with the state regulator, or a lawyer, before CLG starts work in that state.

## Sources

Checked 26 October 2026:
- [National Principles for Child Safe Organisations](https://www.childsafety.gov.au/what-we-do/child-safe-organisations/national-principles-child-safe-organisations), National Office for Child Safety
- [Child safe environments, Law Handbook SA](https://lawhandbook.sa.gov.au/ch06s05s01.php)
- [Requirements to comply with child safety legislation in SA](https://esb.sa.gov.au/news/requirements-comply-child-safety-legislation-sa), Education Standards Board (2022)
- [Process for mandated notifiers](https://childprotection.sa.gov.au/report-suspected-harm/process-for-mandated-notifiers), SA Department for Child Protection

Added for the Australia-wide version, checked 26 October 2026:
- [Child Safeguarding Reporting Information (2026)](https://www.sportintegrity.gov.au/sites/default/files/SIA712-0626-SG-Child-Reporting-Information-1-DIG.pdf), Sport Integrity Australia
- [Reporting child abuse in other states](https://www.families.qld.gov.au/our-work/child-safety/protecting-children/report-child-abuse/reporting-child-abuse-other-states), Queensland Government
- [Report child abuse](https://www.families.qld.gov.au/our-work/child-safety/parents-families/report-child-abuse), Queensland Child Safety
- [Reporting child abuse](https://services.dffh.vic.gov.au/node/1751), Victorian Government
- [Child protection](https://www.wa.gov.au/organisation/department-of-communities/child-protection), WA Department of Communities
- [NSW Child Safe Scheme](https://ocg.nsw.gov.au/child-safe-scheme), Office of the Children's Guardian
- [Child Safe Organisations Act 2024 (Qld)](https://www.legislation.qld.gov.au/view/whole/html/inforce/2026-01-01/act-2024-049)
- [Do I need a Working with Children Clearance?](https://www.vic.gov.au/do-i-need-WWC-Clearance) and [Working with Children Check](https://www.vic.gov.au/working-with-children-check), Victorian Government

The wording of the 10 principles, the SA mandated notifier rule and some of Appendix A's check and scheme names come from general knowledge and must be checked against official sources before adoption.
$cs$; -- the Child Safe Policy wording
  v_code text := $cc$
Version 0.1 · 26 October 2026

This code sits alongside the [CLG Child Safe Policy](/policies/child_safe_policy) and uses the same terms.

## 1. Who this applies to

Everyone who works with or for CLG: the director, admins, tutors (employed or contracted), volunteers and anyone on a trial or placement. It applies in person, online, in the CLG app, on Teams, by phone and on social media, during and outside working hours whenever you are dealing with CLG students or families.

You must read it, sign it before your first session, and sign it again each year or when it changes.

## 2. Why we have it

The [National Principles for Child Safe Organisations](https://www.childsafety.gov.au/resources/national-principles-child-safe-organisations) say every organisation working with children needs a clear code of conduct that sets out what is and is not acceptable behaviour (Principle 7). It protects students, and it protects you, by making the boundaries clear before anything goes wrong.

## 3. Our values
- **Children and young people come first.** Their safety and wellbeing outweigh any other concern, including a family's wishes or CLG's business.
- **Every learner is respected.** We value each student's culture, identity, ability, language and background, and we adapt to them.
- **We are honest and professional.** We do what we say, keep accurate records, and admit mistakes.
- **We speak up.** If something feels wrong, we say so.

## 4. What you must do
- Hold a valid working with children check for the state of every student you work with, plus the state you work from. Tell CLG straight away if any check changes, lapses or is withdrawn.
- Treat students with respect, patience and encouragement. Use positive, strengths-based language.
- Run sessions where you can be seen or heard: in shared areas of a home with a parent or carer present in the home at all times (if no adult is home, do not start or continue the session, and tell CLG), in a public place such as a library, or online with the camera on and a parent able to drop in.
- Use only CLG channels to contact students and families: the CLG app and CLG's Teams. Keep all messages about learning and logistics.
- Quiet hours are 9pm to 5am (the family's local time). Messages to families sent during quiet hours are held by the app and delivered at 5am.
- Log every session in the CLG app on the day, with accurate notes.
- Keep student information private, and only look at the records you need for your work.
- Report any concern about a child's safety or wellbeing, any breach of this code, and any data or privacy problem (see section 7).
- Tell CLG if you are charged with or convicted of any offence, or if anything else could affect your suitability to work with children.

## 5. What you must never do
- Be alone with a student behind a closed door, or move a session to a private space without the parent's knowledge.
- Contact a student privately: no personal phone numbers, personal email, social media, gaming platforms or messaging apps. Do not accept or send friend or follow requests.
- Give gifts, money or favours to a student, or accept a gift worth more than $100 (tell CLG about any gift you receive).
- Give a student a lift, or meet them outside a booked session, unless the parent and the director have agreed in writing.
- Photograph, film or record a student or a session, unless the parent has agreed in writing and the recording is stored in CLG's systems only.
- Touch a student, except where a brief, appropriate contact is needed for safety (for example, stopping a fall). Never physical punishment, restraint or rough handling.
- Use language, jokes or material that is sexual, discriminatory, humiliating or frightening, or swear at or near a student.
- Share personal or intimate details about your own life, or ask about theirs beyond what learning needs.
- Promise to keep a secret that may put a child at risk.
- Be affected by alcohol or drugs while working.
- Work with a CLG family privately, outside CLG, while you are with CLG. This keeps every session covered by CLG's safeguards and insurance.

## 6. Online sessions
- Use CLG's Teams link, posted by the admin on the lesson in the app. Never your own meeting link.
- Join from a quiet, neutral space with appropriate clothing and background. Students should do the same, and in a shared area of their home where possible.
- Keep cameras on for both of you unless there is an agreed reason not to.
- Do not record. If a recording is ever agreed, follow section 5.
- End the session if anything inappropriate appears on screen, and report it.

## 7. Raising a concern

If a child is in immediate danger, **call 000** first.

Then, for South Australian students, report to the Child Abuse Report Line on **13 14 78**. Serious concerns must be reported by phone, not online. For students in other states, use that state's reporting line (listed in the Child Safe Policy, section 9). CLG expects every worker to report, whether or not the law in their state makes them a mandatory reporter.

Then tell Carla, the Child Safety Officer, through the private concern flag in the app or directly. All concerns go to Carla. If the concern is about Carla, tell Lauren instead.

You will not be punished for raising a concern in good faith, even if it turns out to be unfounded. You may also have legal protection as a whistleblower.

## 8. If the code is breached

CLG will look into every reported breach fairly and promptly. While that happens, you may be stood down from student contact. Depending on what is found, outcomes range from guidance and extra training to a formal warning, ending your work with CLG, and reports to police, the screening unit or other authorities. Breaches that involve possible harm to a child are always reported to the right authority.

## 9. Related documents
- [CLG Child Safe Policy](/policies/child_safe_policy)
- [CLG Privacy Policy](/privacy)
- [National Principles for Child Safe Organisations](https://www.childsafety.gov.au/resources/national-principles-child-safe-organisations)
- [SA Child Abuse Report Line](https://www.childprotection.sa.gov.au/reporting-child-abuse)

## 10. Agreement

I have read and understood this code of conduct and agree to follow it. I understand that breaching it may end my work with CLG and may be reported to authorities.

You sign this in the CLG app. Your acknowledgement is stored against your profile, with the version and date.
$cc$; -- the Staff Code of Conduct wording
  v_draft public.employment_contract_templates; -- the part-time and full-time draft, if there is one
begin -- start
  -- Part 1: the part-time and full-time contract template.
  if exists (select 1 from public.employment_contract_templates where contract_type = 'tutor_permanent' and body like '%| 1 | 18 November 2026 |%') then -- this wording is already in:
    null; -- nothing to do for the contract
  else -- not in yet:
    select * into v_draft from public.employment_contract_templates where contract_type = 'tutor_permanent' and status = 'draft'; -- the draft, if any
    if v_draft.id is null then -- no draft yet:
      insert into public.employment_contract_templates (contract_type, version, title, body, status) -- adds one:
      values ('tutor_permanent', coalesce((select max(version) from public.employment_contract_templates where contract_type = 'tutor_permanent'), 0) + 1, -- the part-time and full-time contract, the next version number,
              'CLG Part-time and Full-time Tutor Employment Contract', btrim(v_contract, E'\n'), 'draft'); -- its title and wording (without blank lines at the ends), as a draft
    elsif strpos(v_draft.body, 'The owner pastes the final wording here before publishing') > 0 then -- the draft is still the starter wording:
      update public.employment_contract_templates set title = 'CLG Part-time and Full-time Tutor Employment Contract', body = btrim(v_contract, E'\n'), updated_at = now() where id = v_draft.id; -- puts the wording in it
    else -- the owner has already edited the draft:
      raise notice 'The part-time and full-time contract draft has your own edits, so it was left as it is.'; -- says so, and changes nothing
    end if; -- end of the choices
  end if; -- end of part 1

  -- Part 2: the two policies, only where the page is still empty, and never approved here.
  update public.employment_contract_documents set body = btrim(v_policy, E'\n'), approved_at = null, approved_by = null, updated_at = now() -- the Child Safe Policy wording, as a draft
  where key = 'child_safe_policy' and btrim(body) = ''; -- only if it has no wording yet
  if not found and not exists (select 1 from public.employment_contract_documents where key = 'child_safe_policy' and body = btrim(v_policy, E'\n')) then -- skipped, and the page holds other wording:
    raise notice 'The Child Safe Policy page already has your own wording, so it was left as it is.'; -- says so
  end if; -- end of the check
  update public.employment_contract_documents set body = btrim(v_code, E'\n'), approved_at = null, approved_by = null, updated_at = now() -- the Code of Conduct wording, as a draft
  where key = 'code_of_conduct' and btrim(body) = ''; -- only if it has no wording yet
  if not found and not exists (select 1 from public.employment_contract_documents where key = 'code_of_conduct' and body = btrim(v_code, E'\n')) then -- skipped, and the page holds other wording:
    raise notice 'The Code of Conduct page already has your own wording, so it was left as it is.'; -- says so
  end if; -- end of the check

  -- Part 3: swap the private Claude links in the contract drafts.
  update public.employment_contract_templates set -- in each draft:
    body = replace(replace(body, -- changes two links:
      'https://claude.ai/artifact/WJfZfxVdnXjNj7hHAdWquS', '/privacy'), -- the Privacy Policy opens the app's privacy page,
      '[Data Breach Response Plan](https://claude.ai/artifact/KdNCmEibUVrk4VjR7PfrN7)', 'Data Breach Response Plan'), -- and the breach plan is named without a link
    updated_at = now() -- when it changed
  where status = 'draft' and contract_type in ('tutor_casual', 'tutor_permanent') -- only tutor drafts, never a published contract
    and (strpos(body, 'WJfZfxVdnXjNj7hHAdWquS') > 0 or strpos(body, 'KdNCmEibUVrk4VjR7PfrN7') > 0); -- and only where an old link is still there
end; -- finish
$do$; -- end of the block
