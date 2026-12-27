-- Summary: brings the app's stored Child Safe Policy, Staff Code of Conduct
-- and tutor contract drafts up to date with Carla's handwritten notes of 21
-- December 2026 and her decisions of 11 December 2026 (thread "Finish the
-- child safe policy", 24 December 2026).
--
-- What changes:
-- 1. The Child Safe Policy page gets the updated wording (Emma Niven-Aitken
--    as Deputy Child Safety Officer, Microsoft Teams used only for session
--    links, no contractors or volunteers, flags under the person's own name,
--    the bedroom-door rule, gifts up to $200, "owner" not "director",
--    "in-person", "CLG Tutoring", and every contact number and state rule
--    checked against official government pages on 24 December 2026).
-- 2. The Staff Code of Conduct page gets the matching wording.
--    Both stay NOT approved, so staff still see the "Draft" label until the
--    owner ticks Approved. A page is only changed if it still holds the 9
--    December wording (or is empty), so any wording the owner typed in the
--    app is never overwritten; a notice says when a page is left alone.
-- 3. The casual and part-time tutor contract drafts get the same fixes:
--    "owner" not "Director", "in-person", quiet hours 10pm to 5am by default,
--    contact only through the CLG app (Teams only for session links), gifts
--    up to $200, and links to the policy pages inside the app instead of
--    private Claude pages. If a kind of contract has no draft but its
--    published version has old wording, a new draft is made from it for the
--    owner to check and publish. Published versions are never edited, and
--    contracts that were sent or signed are never touched (each keeps its
--    own copy of the wording in public.employment_contracts).
--
-- Source: the Claude Docs X9PAk2dXuhFKpcwsPn1cpC (policy) and
-- JFWkbD2CVWMp49UCg8s7Kz (code), turned into the simple Markdown the app
-- shows. Left out of the app copies, as before: the open questions, the
-- "still to decide" list, the picture (shown as numbered steps) and the
-- paper signature lines.
--
-- The documents' lines below are wording, not code, so they carry no
-- comments.
--
-- Safe to run more than once. Run after 20261212400100_tutoring_enquiries.sql.

-- Section: the wording fixes for the tutor contracts, as one short-lived
-- function so the block below can test whether a contract still needs them.
-- It lives in this session's temporary area only and disappears afterwards.
-- It only returns changed text; it never saves anything itself.
create or replace function pg_temp.contract_wording_fixes(p_body text) -- takes a contract's wording
returns text -- gives back the wording with the 24 December 2026 fixes
language sql -- plain SQL
immutable -- the same wording always gives the same answer
as $fn$ -- start of the function body
  select -- one result:
    replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(p_body, -- the wording, with each change below in turn:
      'Carla Gore (Director and Child Safety Officer)', 'Carla Gore (owner and Child Safety Officer)'), -- Carla signs as owner, not director (Carla, 11 Dec 2026)
      'Carla Gore, Director |', 'Carla Gore, owner |'), -- the same in the signature table
      'in person or online', 'in-person or online'), -- "in-person" spelling (Carla, 21 Dec 2026)
      'Quiet hours are 9pm to 5am', 'Quiet hours are 10pm to 5am by default'), -- quiet hours (Carla, 11 Dec 2026)
      'through CLG''s channels (the CLG App and CLG''s Teams)', 'through the CLG App (Microsoft Teams is used only for the online session links that the CLG App provides)'), -- contact only in the app (Carla, 21 Dec 2026), casual wording
      'through CLG''s channels (the CLG app and CLG''s Teams)', 'through the CLG app (Microsoft Teams is used only for the online session links that the CLG app provides)'), -- the same, part-time wording
      'worth up to \$100', 'worth up to \$200'), -- gift limit $200 (Carla, 21 Dec 2026), casual wording
      'more than \$100', 'more than \$200'), -- the same, casual wording
      'worth up to $100', 'worth up to $200'), -- the same, part-time wording
      'more than $100', 'more than $200'), -- the same, part-time wording
      'https://claude.ai/artifact/X9PAk2dXuhFKpcwsPn1cpC', '/policies/child_safe_policy'), -- the Child Safe Policy link opens the app page tutors can see
      'https://claude.ai/artifact/JFWkbD2CVWMp49UCg8s7Kz', '/policies/code_of_conduct') -- the Code of Conduct link opens the app page tutors can see
$fn$; -- end of the function body

do $do$ -- a one-off block
declare -- working values
  v_policy text := $cs$
Version 0.1, updated · 24 December 2026

## 1. Our commitment

CLG Tutoring (CLG) puts the safety and wellbeing of every child first, in every service, online and in-person. We have zero tolerance for abuse, neglect, grooming, bullying and exploitation of children.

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
| --- | --- |
| People | The owner, employed tutors, admin staff and anyone else employed by CLG. CLG does not use contractors or volunteers |
| Services | Tutoring and every other kind of educational support CLG offers, now and in future |
| Places | The CLG app (web, phone and PC), emails sent by the CLG app, online sessions through the Microsoft Teams links provided in the CLG app, and in-person sessions |
| Content | CLG learning materials, uploaded work (including NAPLAN reports), educational games and session summaries |
| Locations | Every Australian state and territory. Appendix A lists each state's rules |

Students aged 18 and over (for example tertiary students) are not children under the law. CLG still applies the same code of conduct to all students, and treats an adult student who may be vulnerable with the same care.

## 3. Standards and laws this policy follows

This policy is built on the 10 [National Principles for Child Safe Organisations](https://www.childsafety.gov.au/what-we-do/child-safe-organisations/national-principles-child-safe-organisations). Every state and territory's child safe rules are built on these principles, so meeting them gives CLG one standard that works across Australia. Each state's extra steps are in Appendix A.

| National Principle | Where this policy covers it |
| --- | --- |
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

| Law or code | What it means for CLG | Does it apply to CLG? |
| --- | --- | --- |
| State and territory child safe laws (Appendix A) | Most states require organisations that work with children to meet child safe standards based on the National Principles. CLG meets the National Principles everywhere, then adds each state's extra steps (Appendix A) | Yes in South Australia now. For other states, Appendix A says whether the law covers tutoring. CLG follows the same standards everywhere either way |
| Mandatory reporting laws | In South Australia, everyone who provides education services to children for CLG is a [mandated notifier](https://www.childprotection.sa.gov.au/reporting-child-abuse/mandated-notifiers-and-their-role) by law. Who must report differs in other states. CLG's own rule is simpler: every CLG worker reports a reasonable suspicion that a child is at risk of harm, in every state (section 9) | Yes |
| Laws that make every adult tell police about child abuse (NSW, Victoria, Queensland, Tasmania, ACT; in the NT every person must report) | Some concerns must also go to police, not only to child protection (Appendix A) | Yes, in those states and territories |
| Working with children check laws | Anyone doing child-related work needs a check valid in the state where the children are (Appendix A) | Yes |
| Privacy Act 1988 (Cth) and the Australian Privacy Principles | CLG's annual turnover is $3 million or less, so the [small business exemption](https://www.oaic.gov.au/privacy/privacy-guidance-for-organisations-and-government-agencies/organisations/small-business) applies and the Act does not yet bind CLG | CLG follows it by choice. **Once CLG's annual turnover is more than $3 million, the Act applies by law, and this row, section 11 and the Privacy Policy must change** |
| [Children's Online Privacy Code](https://www.oaic.gov.au/privacy/privacy-registers/privacy-codes/childrens-online-privacy-code) | Registered by the OAIC on 10 December 2026 and starts in December 2027. It applies to online services covered by the Privacy Act that children are likely to use | CLG follows it by choice; check again before December 2027 |
| Online Safety Act 2021 (Cth) | The [eSafety Commissioner](https://www.esafety.gov.au/report) handles cyberbullying and image-based abuse reports | Reporting route in section 9 |

## 4. Roles and responsibilities

Carla Gore, as owner, is accountable for child safety at CLG and is the Child Safety Officer. All concerns come to Carla, unless a concern is about Carla, in which case it goes to Emma Niven-Aitken, the Deputy Child Safety Officer.

| Role | Responsibilities |
| --- | --- |
| Owner (Carla Gore) | Approves this policy, makes sure it is resourced, sees all serious concerns, reports on child safety to any future board or investors |
| Child Safety Officer (Carla Gore) | Receives every concern and confidential flag, makes or supports reports to authorities, keeps records, runs training, reviews this policy |
| Deputy Child Safety Officer (Emma Niven-Aitken) | Steps in when Carla is away, receives and handles any concern or flag about Carla, and can involve outside help (such as CLG's lawyer) where needed |
| Tutors | Follow the code of conduct, keep their working with children check, child protection training and first aid certificate (if held) current, report concerns the same day, write session summaries |
| Admin staff | Follow the code of conduct, check screening before a tutor is matched, report any concern they see the same day |
| Parents and carers | Use the CLG app for all contact with CLG, tell CLG about concerns, keep their child's state up to date in the app, help their child understand their rights |
| Students | Encouraged to speak up, using the app's flag, Kids Helpline or any trusted adult |

## 5. Child safe code of conduct

Every CLG worker signs this code before their first session and again each year. Breaking it can lead to removal from sessions, dismissal and a report to authorities.

**Always**

- Treat every child with respect, patience and kindness, and use language suited to their age.
- Contact students and families only through the CLG app. Use Microsoft Teams only through the online session links that the CLG app provides.
- Keep a parent or carer able to see every message and session for students under 16. For students 16 and over, keep every message in the CLG app, where CLG admin can see it.
- Run sessions in a quiet, neutral, professional space, dressed appropriately, with a blurred or plain background.
- Write a session summary after every session, as CLG requires.
- Report any concern, breach of this code or disclosure the same day (section 9).

**Never**

- Message, call, email or video call a student privately, or from a personal account or phone number.
- Connect with students on social media, gaming platforms or private chat apps.
- Meet a student outside a booked CLG session, or drive a student anywhere.
- Take, keep or share photos, video or recordings of a student, except through the app with the family's consent.
- Give a student gifts or money, accept a gift worth more than $200, or accept any gift without telling CLG.
- Use physical contact, except to keep a child safe from immediate harm.
- Ask a child to keep a secret, or promise to keep one.
- Use sexual, humiliating, discriminatory or threatening language or behaviour, or ignore it from others.
- Work while your WWCC or required training has expired.

**In-person sessions**

- Sessions at home happen in a shared, open area, with a parent or carer present in the home at all times.
- Doors stay open, and the tutor is never alone with a child in a closed room.
- The tutor leaves if no responsible adult is present, and tells CLG.

## 6. Recruitment, screening and training

No one works with a CLG student until every check below is done and recorded in the app. Tutors upload a copy of each check and certificate, which only the tutor and CLG admins can open. The app blocks matching and session booking for anyone whose check is missing or expired. Contracts and check details are in the app, so no check can expire without CLG and the tutor knowing.

| Step | What CLG does | When |
| --- | --- | --- |
| Job ad and role description | States CLG's child safe commitment and that screening is required | Every role |
| Interview | Includes values and behaviour questions about working with children and online boundaries | Before offer |
| Identity and qualifications | Sights photo ID and checks qualifications | Before offer |
| Referee checks | At least 2 referees, one asked directly about suitability to work with children | Before offer |
| WWCC | Checks the WWCC is valid for the state where each of the worker's students lives, and in the state the worker works from, including for online-only work. Appendix A names each state's check, verifies it with the issuing agency, records number and expiry | Before first session; app reminders 60 and 30 days before expiry |
| First aid certificate (if held) | Tutor uploads a copy of any first aid certificate they hold; CLG records its expiry date | When the tutor adds it; app reminders 60 and 30 days before expiry |
| Child protection and reporting training recognised in the state where the worker's students live (see Appendix A) | Records completion and expiry dates | Before first session; refreshed before expiry |
| Induction | Reads and signs this policy and the code of conduct; learns how to use the concern flag and the reporting routes | Before first session |
| Probation and supervision | Spot checks of session summaries and messages; regular check-ins with the Child Safety Officer | The 3-month introductory period, then ongoing |
| Annual refresher | Re-signs the code; short training on online safety, grooming signs and reporting | Every year |

If a WWCC is barred, suspended or expires, the worker stops all contact with students at once and the Child Safety Officer is told.

## 7. Online sessions, messaging and materials

All contact with students happens in spaces CLG controls and that a parent and CLG admin can see. There is no private tutor-to-child chat anywhere in CLG.

**Online sessions**

- Sessions run only through the Microsoft Teams link that the CLG app provides for each session. CLG uses Teams for nothing else: all other contact happens in the CLG app.
- The tutor and the student receive the same link through the app. A parent or carer can join or check in at any time.
- Students join from a shared space at home where possible. A student may join from their bedroom only if the bedroom door stays open for the whole session. If the door is closed, the tutor asks for it to be opened, and if it is not, ends the session and tells CLG.
- Sessions are not recorded. Any future recording needs written agreement from CLG and the family, and is kept in CLG's system only.
- Tutors share only their lesson screen, close personal tabs and notifications, and never ask a student to share anything beyond their work.
- If a session drops, the tutor reconnects through the same link in the CLG app, never a personal one.

**Messaging**

- All messages go through the CLG app. A parent or carer can read the messages of students under 16, and CLG admin can read every message, whatever the student's age.
- Tutors message only about learning and scheduling.
- Quiet hours are 10pm to 5am in the family's local time by default. Messages sent to a family during quiet hours are held by the app and delivered at 5am.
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

Students and parents can raise any worry, including a private flag about a tutor or any other CLG worker, which the person named never sees.

**Children's voice**

- Every student, parent and carer can open “Your rights at CLG” in the app at any time, from the Child safety page. It has two versions: one for children under 16, written to read together with a parent or carer, and one for students 16 and over, which also covers privacy and when CLG may have to tell the child protection service. Both explain being safe and heard, what a tutor should and must never do, and how to get help.
- Students 16 and over have their own login and see a red "Help, I am worried" button at the top of every page. It opens a simple page with pictures: call 000, contact Kids Helpline, tell a trusted adult, or tell CLG. Everyone else sees the same red button labelled “Child safety”. Children under 16 do not have their own login, so a parent or carer uses it with them.
- CLG asks students for feedback about how safe and comfortable they feel, including in the end-of-period check-in two weeks before each education period ends.

**Families**

- Families get this policy and the code of conduct at enrolment, and are told when it changes.
- Parents can see their child's sessions, summaries and messages.

**Equity and diverse needs**

CLG pays extra attention to the safety of Aboriginal and Torres Strait Islander children, children with disability, children from culturally and linguistically diverse backgrounds and LGBTIQA+ young people. Tutors respect culture and identity, adapt communication to each child, and treat racism and discrimination as concerns.

**Confidential flagging of tutors**

| Rule | Detail |
| --- | --- |
| Who can flag | Any student or parent, about any tutor or other CLG worker, including admin staff |
| Name on the flag | Every flag is made under the person's own name. No law that applies to CLG requires an anonymous option (checked 24 December 2026). Anyone who wants to talk to someone in confidence can call Kids Helpline on 1800 55 1800, or their state's child protection line (section 9) |
| Who sees it | Only Carla, or Emma Niven-Aitken when the flag is about Carla |
| Worker notified? | No. The person named sees no change in the app and is not told who flagged |
| Two types | "I am worried about safety" goes to the concern route in section 10; "I am unhappy with teaching" goes to a service review |
| Response time | Safety flags: same day, and acknowledged to the person who flagged. Service flags: within 2 business days |
| Telling the worker later | Only when CLG decides it is safe and fair, and only after checking with police or child protection if they are involved |
| No punishment | No child or family is treated worse for raising a concern |

The worker still gets fair treatment: they are told the substance of any allegation and can respond before CLG makes a final decision, unless authorities ask CLG to wait.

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
| --- | --- |
| South Australia | [Child Abuse Report Line (CARL)](https://www.childprotection.sa.gov.au/report-suspected-harm/process-for-mandated-notifiers) 13 14 78, 24 hours. Registered mandated notifiers can use e-CARL online for non-urgent reports only |
| New South Wales | [Child Protection Helpline](https://dcj.nsw.gov.au/children-and-families/protecting-our-kids/mandatory-reporters/mandatory-reporters--how-to-make-a-child-protection-report.html) 13 21 11, 24 hours. Mandatory reporters can also use the online Mandatory Reporter Guide and eReport |
| Victoria | Business hours (8:45am to 5pm, Monday to Friday): [Child Protection intake](https://services.dffh.vic.gov.au/node/1756) for the child's area: North 1300 598 521, South 1300 555 526, East 1300 360 452, West 1300 360 462. After hours, weekends and public holidays: [Child Protection Emergency Service](https://services.dffh.vic.gov.au/node/1751) 13 12 78 |
| Queensland | Business hours (9am to 5pm, Monday to Friday): [Regional Intake Service](https://www.families.qld.gov.au/contact-us/department-contacts/child-family-contacts/child-safety-service-centres/regional-intake-services) for the child's area: Brisbane and Moreton Bay 1300 682 254; Far North Queensland 1300 684 062; North Queensland 1300 706 147; South East (Logan, Gold Coast and Bayside) 1300 679 849; South West (Darling Downs, Toowoomba) 1300 683 390; South West (West Moreton, Ipswich) 1800 316 855; Sunshine Coast and Central Queensland 1300 703 762. After hours: [Child Safety After Hours Service Centre](https://www.families.qld.gov.au/our-work/child-safety/protecting-children/report-child-abuse) 1800 177 135, 24 hours. Not sure which area: Child Safety Enquiries Unit 13 74 68 |
| Western Australia | [Central Intake Team](https://www.wa.gov.au/organisation/department-of-communities/child-protection) 1800 273 889. After hours: [Crisis Care](https://www.wa.gov.au/service/community-services/community-support/crisis-care) 1800 199 008 |
| Tasmania | [Strong Families Safe Kids Advice and Referral Line](https://strongfamiliessafekids.tas.gov.au/) 1800 000 123 |
| ACT | Risk from someone in the child's family: Child and Youth Protection Services 1300 556 729, or the online [Report risk of significant harm form](https://forms.act.gov.au/smartforms/servlet/SmartForm.html?formCode=1136). Risk from someone outside the family: ACT Policing 131 444 ([ACT Government](https://act.gov.au/community/child-protection-and-youth-justice/report-child-abuse-or-neglect)) |
| Northern Territory | [Child Protection Hotline](https://nt.gov.au/law/crime/report-child-abuse) 1800 700 250, 24 hours |

Every number was checked on 24 December 2026 against the official government page linked beside it. CLG checks every number and link in this policy every 12 months, each December, so the policy is ready for the start of each school year.

**Other routes**

| Concern | Where to report |
| --- | --- |
| Online child sexual exploitation or sextortion | [Australian Centre to Counter Child Exploitation](https://www.accce.gov.au/report), and police |
| Cyberbullying or image-based abuse | [eSafety Commissioner](https://www.esafety.gov.au/report) |
| A crime against a child | Police: 000 in an emergency, or the Police Assistance Line 131 444 otherwise |
| A child who wants to talk to someone | [Kids Helpline](https://kidshelpline.com.au/) 1800 55 1800, 24 hours |

## 10. Responding to concerns and the app's concern flag

The app's concern flag sends every safety concern down one route, and picks the reporting line from the state where the child lives, as recorded in their profile.

**The concern flag route**

1. Anyone (a student, parent, tutor or admin) raises a concern flag in the app.
2. If there is immediate danger, the app shows: call 000 first.
3. The app shows the reporting line for the state where the child lives, taken from the child's profile.
4. The app alerts Carla, the Child Safety Officer, or Emma Niven-Aitken if the concern is about Carla. The worker named is never notified.
5. The Officer acts the same day: checks the report, plans for the child's safety and keeps records.

The flag never replaces a worker's own duty to report. It shows the right number, records that a report was made, and alerts CLG. The route is the same shape in every Australian state, with only the phone numbers and online systems changing (section 9).

**What the Child Safety Officer does**

1. Confirms the child is safe and that a report to child protection or police has been made where needed. If not, makes it.
2. If the concern is about a CLG worker, removes them from that child's sessions straight away, without telling them why until police or child protection say it is safe. Their access to that child's records is switched off.
3. Supports the child and family, and offers contacts such as Kids Helpline.
4. Records every step in the app's restricted child safety log (Child safety, then “Open concerns sent to you”). Only the person a concern was sent to can open it, and notes cannot be changed or deleted.
5. Where the concern is about a worker, follows a fair process before any final decision, and considers whether a WWCC agency must be told.
6. Reviews what happened and changes this policy or the app if something should be done differently.

**App rules this creates**

- The flag is on every screen for students, parents and tutors, and works without an app download.
- A child's state is a required profile field, so the route is always known. Families must update it in the app if the child moves to another state or territory, and CLG asks every family to confirm it at the start of each year.
- Safety flags cannot be deleted or edited after sending, and are hidden from the worker named in them.

## 11. Privacy and records

Child safety records are kept for at least 45 years, locked to Carla, and to Emma Niven-Aitken for concerns about Carla.

- CLG follows the Australian Privacy Principles by choice, because its annual turnover is $3 million or less (section 3). **Once CLG's annual turnover is more than $3 million, the Privacy Act applies by law, and this policy and the Privacy Policy must be updated.** CLG also follows the OAIC Children's Online Privacy Code, which starts in December 2027. Where the app or a CLG practice might not meet the Code, it is flagged to Carla before it goes live.
- Concerns and confidential flags are stored apart from learning records, so tutors and general admin cannot see them.
- CLG shares child safety information only with the people who need it to keep the child safe, and with authorities as the law allows or requires (each state has its own information sharing rules; in South Australia these are the Information Sharing Guidelines).
- Children under 16 use their parent's account, and students 16 and 17 have their own login linked to a parent.
- Records include: who raised the concern and when, what was seen or said, who was told, reports made to authorities (with reference numbers) and every action taken.
- Worker screening records (working with children checks, child protection training such as RRHAN-EC, first aid certificates and references) are kept for 7 years after employment ends.

## 12. Review and continuous improvement

CLG reviews this policy every year, after any serious incident, and before entering a new state or country. South Australia requires a review at least every 5 years, so a yearly review meets that rule.

- Each review asks students, families, tutors and staff what is working.
- The Child Safety Officer reports to the owner each term on concerns raised (numbers only, no names), screening expiries, training completion and app changes.
- Every December, CLG checks every phone number and link in this policy against its official source, so the policy is ready for the start of each school year.
- In South Australia, CLG lodges a new Child Safe Compliance statement with the Department of Human Services after every change to this policy (Appendix A).
- Before CLG enrols its first student or hires its first worker in a new state, admin checks that state's rows in Appendix A and completes its extra steps. Every change is listed in the version table below.
- **Changes that must be made when they happen:** when CLG's annual turnover is more than $3 million (the Privacy Act then applies by law: update sections 3 and 11 and the Privacy Policy); when the Children's Online Privacy Code starts in December 2027; and if CLG ever uses contractors or volunteers (this policy is written for employed staff only).

| Version | Date | Change | Approved by |
| --- | --- | --- | --- |
| 0.1 | 2026-10-26 | First draft for review, rewritten for Australia-wide use | Not yet approved |
| 0.1, updated | 2026-12-24 | Carla's notes of 21 December 2026: Emma Niven-Aitken as Deputy Child Safety Officer, Teams used only for session links, no contractors or volunteers, flags under own name, bedroom rule, gifts up to $200, owner not director, all contact numbers and state rules checked against official sources | Not yet approved |

## Appendix A. State and territory guide

The policy above applies everywhere; this table lists what changes by state. Reporting lines are in section 9.

| State or territory | Working with children check (issuer) | Child safe law (regulator) | Does the child safe law cover CLG's tutoring? |
| --- | --- | --- | --- |
| South Australia | [Working with Children Check](https://www.sa.gov.au/topics/rights-and-law/rights-and-responsibilities/screening-checks/screening-wwcc/who-needs-a-working-with-children-check) (Department of Human Services); coaching or tuition services for children is child-related work | Children and Young People (Safety) Act 2017 and Child Safety (Prohibited Persons) Act 2016 ([Department of Human Services](https://dhs.sa.gov.au/csec)) | Yes. It applies now, because CLG provides services to children in South Australia |
| New South Wales | [Working with Children Check](https://ocg.nsw.gov.au/working-children-check/who-needs-check) (Office of the Children's Guardian); tutors are listed as needing a check | [Child Safe Scheme](https://ocg.nsw.gov.au/child-safe-scheme/implementing-child-safe-standards/who-child-safe-standards-apply) (Office of the Children's Guardian) | Not clearly: tutoring is not named in the list of organisations that must comply. CLG follows the standards anyway |
| Victoria | [Working with Children Check](https://www.vic.gov.au/do-i-need-WWC-Clearance) (Social Services Regulator); private tuition is child-related work, and online contact counts | [Child Safe Standards](https://www.vic.gov.au/who-child-safe-standards-apply), 11 standards (Social Services Regulator) | Yes, once CLG has Victorian students: “coaching or tuition services for children” must comply |
| Queensland | [Blue card](https://www.qld.gov.au/jobs/blue-card/required/individuals-businesses) (Blue Card Services); “private teaching, coaching or tutoring” is a blue card category | [Child Safe Organisations Act 2024](https://www.qfcc.qld.gov.au/childsafe/timeline) (Queensland Family and Child Commission) | Yes, once CLG has Queensland students: “coaching, tutoring or private teaching services” are covered, with all sectors in force from 1 April 2026 |
| Western Australia | [Working with Children Check](https://www.wa.gov.au/organisation/department-of-communities/working-children-check-what-the-wwc-check) (Department of Communities) | No state child safe law. CLG follows the National Principles | No state law to cover it |
| Tasmania | [Registration to Work with Vulnerable People](https://www.justice.tas.gov.au/rwvp) (Department of Justice) | [Child and Youth Safe Organisations Act 2023](https://oir.tas.gov.au/organisations/scope-tester) (Office of the Independent Regulator) | Yes, once CLG has Tasmanian students: “coaching and tuition services for children (including sole traders)” have had to comply since 1 July 2024 |
| ACT | [Working with Vulnerable People registration](https://www.accesscanberra.act.gov.au/business-and-work/working-with-vulnerable-people/wwvp-compliance-and-reporting) (Access Canberra) | [ACT Child Safe Standards](https://www.hrc.act.gov.au/childrenyoungpeople/act-child-safe-standards/about-the-standards/who-do-the-standards-apply-to) (ACT Human Rights Commission) | Yes, once CLG has ACT students: “tutoring” is listed, with the standards in force since 1 August 2024 |
| Northern Territory | [Working with Children Clearance, the Ochre Card](https://nt.gov.au/emergency/child-safety/working-with-children-clearance-before-you-apply/for-employers-or-volunteer-coordinators) (SAFE NT) | No territory child safe law. CLG follows the National Principles | No territory law to cover it |

**Extra steps by state**

These are the steps each state's law adds to what this policy already says. Steps that are already part of the policy are not repeated here.

| State or territory | Extra steps for CLG |
| --- | --- |
| South Australia | 1. Lodge a Child Safe Compliance statement online with the Department of Human Services now, and again after every change to this policy. Not lodging can bring a fine of up to $10,000 ([Department of Human Services](https://dhs.sa.gov.au/csec)). 2. Give the Department a copy of this policy within 7 days if it asks. 3. Register an interest in each worker in the Screening SA organisation portal, so CLG is told when a check expires ([Government of South Australia](https://www.sa.gov.au/topics/rights-and-law/rights-and-responsibilities/screening-checks/screening-wwcc/for-organisations/who-needs-a-check)) |
| New South Wales | 1. Register CLG as an employer with the Office of the Children's Guardian, verify each worker's check online, and keep a record of each verification ([Office of the Children's Guardian](https://ocg.nsw.gov.au/working-children-check/organisation/role-employer)). 2. Any adult who knows or believes that a serious child abuse offence has happened must tell NSW Police, unless it has already been reported, for example to the Child Protection Helpline ([NSW Health](https://www.health.nsw.gov.au/parvan/childprotect/Pages/criminal-justice-changes.aspx)) |
| Victoria | 1. Verify and link every worker through WWC Connect, which tells the Social Services Regulator who CLG engages (required since 19 October 2026). 2. Workers complete the free mandatory child safety training (about 45 minutes) when they apply for or renew a check ([Victorian Government](https://www.vic.gov.au/mandatory-child-safety-training-working-children-clearance-holders)). 3. Any adult who reasonably believes that an adult has sexually offended against a child under 16 in Victoria must tell Victoria Police ([Department of Justice and Community Safety](https://justice.vic.gov.au/node/1662)) |
| Queensland | 1. Link every blue card holder to CLG in the Blue Card Services Organisation Portal before they start, and remove the link when they leave ([Queensland Government](https://www.qld.gov.au/law/laws-regulated-industries-and-accountability/queensland-laws-and-regulations/regulated-industries-and-licensing/blue-card/organisations/linking-requirements-for-organisations)). 2. Keep a register of blue card workers ([Queensland Government](https://www.qld.gov.au/law/laws-regulated-industries-and-accountability/queensland-laws-and-regulations/regulated-industries-and-licensing/blue-card/organisations/blue-card-obligations-for-organisations)). 3. Provide an environment that upholds cultural safety for Aboriginal and Torres Strait Islander children, as the Act's universal principle requires ([Child Safe Organisations Act 2024](https://www.legislation.qld.gov.au/view/whole/html/inforce/current/act-2024-049)) |
| Western Australia | Keep copies of each worker's online card validation and any notices from the Working with Children Screening Unit ([Department of Communities](https://www.wa.gov.au/organisation/department-of-communities/working-children-check-obligations-and-compliance)) |
| Tasmania | 1. Register CLG as an employer and verify each worker's registration before they start ([Department of Justice](https://www.justice.tas.gov.au/rwvp)). 2. Follow the Reportable Conduct Scheme, which covers tutoring, by telling the Independent Regulator about reportable allegations against a worker ([Office of the Independent Regulator](https://oir.tas.gov.au/organisations/scope-tester)). 3. Any person who reasonably believes that a child has been abused must tell Tasmania Police ([Director of Public Prosecutions](https://www.dpp.tas.gov.au/guidelines/10.-failing-to-report-the-abuse-of-a-child)) |
| ACT | 1. Check that each worker's registration is current by emailing wwvp@act.gov.au, keep records and monitor expiry dates ([Access Canberra](https://www.accesscanberra.act.gov.au/business-and-work/working-with-vulnerable-people/wwvp-compliance-and-reporting)). 2. Any adult who believes that a child sexual offence has been committed must tell ACT Policing ([ACT Government](https://www.act.gov.au/community/child-protection-and-youth-justice/reporting-child-abuse-the-law)) |
| Northern Territory | Ask every worker to list CLG on their SAFE NT application, so CLG is told if their clearance changes ([Northern Territory Government](https://nt.gov.au/emergency/child-safety/working-with-children-clearance-before-you-apply/for-employers-or-volunteer-coordinators)). Every person in the NT must report harm to Territory Families or NT Police; section 9 already covers this |

## Sources

Every source below is an official government page, opened and checked on 24 December 2026. Each phone number and state rule in this policy also links to its source where it appears.

**National**

- [National Principles for Child Safe Organisations](https://www.childsafety.gov.au/what-we-do/child-safe-organisations/national-principles-child-safe-organisations), National Office for Child Safety
- [Small business and the Privacy Act](https://www.oaic.gov.au/privacy/privacy-guidance-for-organisations-and-government-agencies/organisations/small-business) and [Children's Online Privacy Code](https://www.oaic.gov.au/privacy/privacy-registers/privacy-codes/childrens-online-privacy-code), Office of the Australian Information Commissioner
- [Report online harm](https://www.esafety.gov.au/report), eSafety Commissioner; [Report child exploitation](https://www.accce.gov.au/report), Australian Centre to Counter Child Exploitation

**South Australia**

- [Child Safe Compliance statements](https://dhs.sa.gov.au/csec) and [Creating a child safe policy](https://dhs.sa.gov.au/how-we-help/ngo-and-sector-support/child-safe-environment/creating-a-policy), Department of Human Services
- [Who needs a Working with Children Check](https://www.sa.gov.au/topics/rights-and-law/rights-and-responsibilities/screening-checks/screening-wwcc/who-needs-a-working-with-children-check) and [Checks for organisations](https://www.sa.gov.au/topics/rights-and-law/rights-and-responsibilities/screening-checks/screening-wwcc/for-organisations/who-needs-a-check), Government of South Australia
- [Mandated notifiers and their role](https://www.childprotection.sa.gov.au/reporting-child-abuse/mandated-notifiers-and-their-role) and [Process for mandated notifiers](https://www.childprotection.sa.gov.au/report-suspected-harm/process-for-mandated-notifiers), Department for Child Protection
- [RRHAN-EC training for external organisations](https://www.education.sa.gov.au/working-us/rrhan-ec/rrhan-ec-training-requirements-external-organisations), Department for Education

**Other states and territories**

- New South Wales: [Who the Child Safe Standards apply to](https://ocg.nsw.gov.au/child-safe-scheme/implementing-child-safe-standards/who-child-safe-standards-apply), [Who needs a Check](https://ocg.nsw.gov.au/working-children-check/who-needs-check) and [Role of an employer](https://ocg.nsw.gov.au/working-children-check/organisation/role-employer), Office of the Children's Guardian; [How to make a child protection report](https://dcj.nsw.gov.au/children-and-families/protecting-our-kids/mandatory-reporters/mandatory-reporters--how-to-make-a-child-protection-report.html), Department of Communities and Justice; [Failure to report and failure to protect](https://www.health.nsw.gov.au/parvan/childprotect/Pages/criminal-justice-changes.aspx), NSW Health
- Victoria: [Who the Child Safe Standards apply to](https://www.vic.gov.au/who-child-safe-standards-apply), [Do I need a Working with Children Check](https://www.vic.gov.au/do-i-need-WWC-Clearance), [Changes to the Working with Children Check](https://www.vic.gov.au/changes-working-children-check) and [Mandatory child safety training](https://www.vic.gov.au/mandatory-child-safety-training-working-children-clearance-holders), Victorian Government; [Child protection contacts](https://services.dffh.vic.gov.au/node/1756), Department of Families, Fairness and Housing; [Failure to disclose offence](https://justice.vic.gov.au/node/1662), Department of Justice and Community Safety
- Queensland: [Who the standards apply to](https://www.qfcc.qld.gov.au/childsafe/timeline), Queensland Family and Child Commission; [Child Safe Organisations Act 2024](https://www.legislation.qld.gov.au/view/whole/html/inforce/current/act-2024-049); [Regional Intake Services](https://www.families.qld.gov.au/contact-us/department-contacts/child-family-contacts/child-safety-service-centres/regional-intake-services) and [Report child abuse](https://www.families.qld.gov.au/our-work/child-safety/protecting-children/report-child-abuse), Department of Families; [Blue card linking requirements](https://www.qld.gov.au/law/laws-regulated-industries-and-accountability/queensland-laws-and-regulations/regulated-industries-and-licensing/blue-card/organisations/linking-requirements-for-organisations) and [Failing to report sexual offences against children](https://www.qld.gov.au/law/crime-and-police/types-of-crime/sexual-offences-against-children/failure-to-report), Queensland Government
- Western Australia: [Child protection](https://www.wa.gov.au/organisation/department-of-communities/child-protection), [Crisis Care](https://www.wa.gov.au/service/community-services/community-support/crisis-care), [Working with Children Check obligations](https://www.wa.gov.au/organisation/department-of-communities/working-children-check-obligations-and-compliance) and [Mandatory reporting of child sexual abuse](https://www.wa.gov.au/mandatoryreporting), Department of Communities
- Tasmania: [Scope tester](https://oir.tas.gov.au/organisations/scope-tester), Office of the Independent Regulator; [Registration to Work with Vulnerable People](https://www.justice.tas.gov.au/rwvp), Department of Justice; [Strong Families Safe Kids](https://strongfamiliessafekids.tas.gov.au/); [Failing to report the abuse of a child](https://www.dpp.tas.gov.au/guidelines/10.-failing-to-report-the-abuse-of-a-child), Director of Public Prosecutions
- ACT: [Who the standards apply to](https://www.hrc.act.gov.au/childrenyoungpeople/act-child-safe-standards/about-the-standards/who-do-the-standards-apply-to), ACT Human Rights Commission; [Report child abuse or neglect](https://act.gov.au/community/child-protection-and-youth-justice/report-child-abuse-or-neglect) and [Reporting child abuse: the law](https://www.act.gov.au/community/child-protection-and-youth-justice/reporting-child-abuse-the-law), ACT Government; [WWVP compliance and reporting](https://www.accesscanberra.act.gov.au/business-and-work/working-with-vulnerable-people/wwvp-compliance-and-reporting), Access Canberra
- Northern Territory: [Report child abuse](https://nt.gov.au/law/crime/report-child-abuse) and [Working with Children Clearance for employers](https://nt.gov.au/emergency/child-safety/working-with-children-clearance-before-you-apply/for-employers-or-volunteer-coordinators), Northern Territory Government; [Mandatory Reporters Guide](https://families.nt.gov.au/__data/assets/pdf_file/0005/1213844/Mandatory-Reporters-Guide-March-2023.pdf), Territory Families

Kids Helpline is run by yourtown, a national charity, and is the helpline that government pages point children to.
$cs$; -- the updated Child Safe Policy wording
  v_code text := $cc$
Version 0.1, updated · 24 December 2026

This code sits alongside the [CLG Child Safe Policy](/policies/child_safe_policy) and uses the same terms.

## 1. Who this applies to

Everyone who works for CLG Tutoring (CLG): the owner, admin staff and tutors. CLG employs all of its workers and does not use contractors or volunteers. This code applies in-person, online, in the CLG app, in online sessions on Microsoft Teams, by phone and on social media, during and outside working hours, whenever you are dealing with CLG students or families.

You must read it, sign it before your first session, and sign it again each year or when it changes.

## 2. Why we have it

The [National Principles for Child Safe Organisations](https://www.childsafety.gov.au/what-we-do/child-safe-organisations/national-principles-child-safe-organisations) say every organisation working with children needs a clear code of conduct that sets out what is and is not acceptable behaviour (Principle 1). It protects students, and it protects you, by making the boundaries clear before anything goes wrong.

## 3. Our values

- **Children and young people come first.** Their safety and wellbeing outweigh any other concern, including a family's wishes or CLG's business.
- **Every learner is respected.** We value each student's culture, identity, ability, language and background, and we adapt to them.
- **We are honest and professional.** We do what we say, keep accurate records, and admit mistakes.
- **We speak up.** If something feels wrong, we say so.

## 4. What you must do

- Hold a valid working with children check for the state of every student you work with, plus the state you work from. Tell CLG straight away if any check changes, lapses or is withdrawn.
- Treat students with respect, patience and encouragement. Use positive, strengths-based language.
- Run sessions where you can be seen or heard: in shared areas of a home with a parent or carer present in the home at all times (if no adult is home, do not start or continue the session, and tell CLG), in a public place such as a library, or online with the camera on and a parent able to drop in.
- Contact students and families only through the CLG app. Use Microsoft Teams only through the online session links that the CLG app provides. Keep all messages about learning and logistics.
- Quiet hours are 10pm to 5am in the family's local time by default. Messages to families sent during quiet hours are held by the app and delivered at 5am.
- Log every session in the CLG app on the day, with accurate notes.
- Keep student information private, and only look at the records you need for your work.
- Report any concern about a child's safety or wellbeing, any breach of this code, and any data or privacy problem (see section 7).
- Tell CLG if you are charged with or convicted of any offence, or if anything else could affect your suitability to work with children.

## 5. What you must never do

- Be alone with a student behind a closed door, or move a session to a private space without the parent's knowledge.
- Contact a student privately: no personal phone numbers, personal email, social media, gaming platforms or messaging apps. Do not accept or send friend or follow requests.
- Give gifts, money or favours to a student, accept a gift worth more than $200, or accept any gift without telling CLG (record it in the CLG app).
- Give a student a lift, or meet them outside a booked session, unless the parent and the owner have agreed in writing.
- Photograph, film or record a student or a session, unless the parent has agreed in writing and the recording is stored in CLG's systems only.
- Touch a student, except where a brief, appropriate contact is needed for safety (for example, stopping a fall). Never physical punishment, restraint or rough handling.
- Use language, jokes or material that is sexual, discriminatory, humiliating or frightening, or swear at or near a student.
- Share personal or intimate details about your own life, or ask about theirs beyond what learning needs.
- Promise to keep a secret that may put a child at risk.
- Be affected by alcohol or drugs while working.
- Work with a CLG family privately, outside CLG, while you are with CLG. This keeps every session covered by CLG's safeguards and insurance.

## 6. Online sessions

- Use only the Microsoft Teams link that the CLG app provides for the session. Never use your own meeting link.
- Join from a quiet, neutral space with appropriate clothing and background. Students should do the same, from a shared area of their home where possible. A student may join from their bedroom only if the bedroom door stays open for the whole session; if it is not, end the session and tell CLG.
- Keep cameras on for both of you unless there is an agreed reason not to.
- Do not record. If a recording is ever agreed, follow section 5.
- End the session if anything inappropriate appears on screen, and report it.

## 7. Raising a concern

If a child is in immediate danger, **call 000** first.

Then, for South Australian students, report to the Child Abuse Report Line on **13 14 78**. Serious concerns must be reported by phone, not online. For students in other states, use that state's reporting line (listed in the Child Safe Policy, section 9). CLG expects every worker to report, whether or not the law in their state makes them a mandatory reporter. In some states, some concerns must also go to police (Child Safe Policy, Appendix A).

Then tell Carla, the Child Safety Officer, through the private concern flag in the app or directly. All concerns go to Carla. If the concern is about Carla, tell Emma Niven-Aitken, the Deputy Child Safety Officer, instead.

You will not be punished for raising a concern in good faith, even if it turns out to be unfounded.

## 8. If the code is breached

CLG will look into every reported breach fairly and promptly. While that happens, you may be stood down from student contact. Depending on what is found, outcomes range from guidance and extra training to a formal warning, ending your work with CLG, and reports to police, the screening unit or other authorities. Breaches that involve possible harm to a child are always reported to the right authority.

## 9. Related documents

- [CLG Child Safe Policy](/policies/child_safe_policy)
- [CLG Privacy Policy](/privacy)
- [National Principles for Child Safe Organisations](https://www.childsafety.gov.au/what-we-do/child-safe-organisations/national-principles-child-safe-organisations)
- [SA Child Abuse Report Line](https://www.childprotection.sa.gov.au/report-suspected-harm/process-for-mandated-notifiers)

## 10. Agreement

I have read and understood this code of conduct and agree to follow it. I understand that breaching it may end my work with CLG and may be reported to authorities.

You sign this in the CLG app. Your acknowledgement is stored against your profile, with the version and date.
$cc$; -- the updated Staff Code of Conduct wording
  v_type text; -- each kind of tutor contract, in turn
  v_draft public.employment_contract_templates; -- that kind's draft, if any
  v_live public.employment_contract_templates; -- that kind's published version, if any
begin -- start
  -- Part 1: the two policy pages, only where they still hold the 9 December wording or nothing.
  update public.employment_contract_documents set body = btrim(v_policy, E'\n'), approved_at = null, approved_by = null, updated_at = now() -- the new Child Safe Policy wording, as a draft
  where key = 'child_safe_policy' and (btrim(body) = '' or md5(body) = 'e39ef7462a92eb7ec2b4fc49f466657e'); -- only if empty or still the 9 December wording
  if not found and not exists (select 1 from public.employment_contract_documents where key = 'child_safe_policy' and body = btrim(v_policy, E'\n')) then -- skipped, and the page holds other wording:
    raise notice 'The Child Safe Policy page has wording typed in the app, so it was left as it is. Paste the new wording from the Claude Doc if you want it.'; -- says so
  end if; -- end of the check
  update public.employment_contract_documents set body = btrim(v_code, E'\n'), approved_at = null, approved_by = null, updated_at = now() -- the new Code of Conduct wording, as a draft
  where key = 'code_of_conduct' and (btrim(body) = '' or md5(body) = '9b890ee94088e65fa8e36a4c1484d106'); -- only if empty or still the 9 December wording
  if not found and not exists (select 1 from public.employment_contract_documents where key = 'code_of_conduct' and body = btrim(v_code, E'\n')) then -- skipped, and the page holds other wording:
    raise notice 'The Code of Conduct page has wording typed in the app, so it was left as it is. Paste the new wording from the Claude Doc if you want it.'; -- says so
  end if; -- end of the check

  -- Part 2: the tutor contract drafts (never a published version, never a sent or signed contract).
  foreach v_type in array array['tutor_casual', 'tutor_permanent'] loop -- each kind of tutor contract
    select * into v_draft from public.employment_contract_templates where contract_type = v_type and status = 'draft'; -- its draft, if any
    if v_draft.id is null then -- no draft:
      select * into v_live from public.employment_contract_templates where contract_type = v_type and status = 'published'; -- its published version, if any
      if v_live.id is not null and pg_temp.contract_wording_fixes(v_live.body) <> v_live.body then -- the published version has old wording:
        insert into public.employment_contract_templates (contract_type, version, title, body, status) -- adds a new draft for the owner to check:
        values (v_type, coalesce((select max(version) from public.employment_contract_templates where contract_type = v_type), 0) + 1, -- this kind, the next version number,
                v_live.title, pg_temp.contract_wording_fixes(v_live.body), 'draft'); -- the same title, the fixed wording, as a draft
        raise notice 'A new % contract draft was made with the 24 December wording fixes. Check it under Contracts > Templates and publish it.', v_type; -- says so
      end if; -- end of the published check
    elsif pg_temp.contract_wording_fixes(v_draft.body) <> v_draft.body then -- the draft has old wording:
      update public.employment_contract_templates set body = pg_temp.contract_wording_fixes(body), updated_at = now() where id = v_draft.id; -- fixes it in place
    end if; -- end of the choices for this kind
  end loop; -- next kind
end; -- finish
$do$; -- end of the block
