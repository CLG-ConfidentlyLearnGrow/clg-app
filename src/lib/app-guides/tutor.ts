// Summary: the app guide for tutors: what they can do in the CLG app and
// how, step by step. This is the "how to use the app" guide. CLG's policies
// and "what to do if" pages stay in the tutor Handbook, which admins write
// in Training setup. The text below is the guide itself, in the simple
// layout read by parseGuide in ./index.ts ("##" a part, "###" a task, "1." a
// step, "-" a bullet point, "Tip:" a tip; **stars** mark the exact names of
// buttons and menu items). Update this text whenever a tutor feature changes.
//
import type { GuideSource } from "./index"; // The shape of a guide's words (for type checking only).

// The tutor guide's words. (Text inside the backticks is the guide itself,
// not code, so its lines don't carry code comments.)
export const TUTOR_GUIDE: GuideSource = { // The guide:
  title: "App guide for tutors", // its title,
  who: "For CLG tutors.", // who it's for,
  text: `
## Getting started

Your dashboard opens on **Overview**, a quick look at everything that needs you. Your side menu has **Overview**, **Your students**, **Sessions**, **Weekly calendar**, **What you teach**, **Child safety checks**, **Hours and availability**, **CLG materials**, **Training**, **Handbooks**, **App guide**, **My Pay** and **My contract**. A number next to an item means something is waiting for you there. A menu item with smaller items under it (for example **Sessions**) has an arrow at the end of its row. Click the arrow to open or close those smaller items from any page, without leaving the page you are on. When they are folded away, the number beside the menu item adds up all of theirs.

Tip: When you open a training module, a handbook page or a student's progress page, a **Back** button at the top (and at the bottom of long pages) takes you back to the list.

Tip: This guide is about using the app. For CLG's policies and what to do when something happens, open **Handbooks**.

### Join CLG from your invitation
1. Open the invitation email from CLG. The link works once, for 7 days, and only for your email.
2. Enter your first and last name and choose a password.
3. Set up two-step login (below).

### Sign your employment contract
CLG sends your contract in the app. A card on your dashboard and **My contract** in the side menu take you to it.
1. Read the whole contract. If anything is unclear or looks wrong, ask CLG in **Help chat** before signing.
2. Under **Sign your contract**, tick that you have read it and agree, and that you agree to sign electronically.
3. Type your full name exactly as shown, then choose **Sign and accept**. You need two-step login to sign.
4. Under **Acknowledgements**, choose the **Open** button for each document (the Fair Work Information Statement, the Casual Employment Information Statement if you are casual, the Child Safe Policy and the Staff Code of Conduct), tick that you have read it, type your name and acknowledge it. CLG's own policies open as pages inside the app, and buttons in the contract open them too.
5. CLG then sends you an email from Xero to enter your tax, bank and superannuation details.

Tip: Your signed contract stays in **My contract**, so you can read it again at any time.

Tip: When CLG updates a policy linked to your contract, **My contract** shows a number. Open your contract, read the new version (what changed is shown) and tick it again with your name.

### Tell CLG about work outside CLG
Your contract asks you to tell CLG about any educational support or administrative role you do outside CLG, paid or unpaid, including tutoring privately or through another business. Tell CLG before you start, and again if it changes or ends.
1. In the side menu, choose **My contract**.
2. Under **Work outside CLG**, open **Tell CLG about a role outside CLG**.
3. Choose the kind of role, write the role and where (leave it blank for private work), say whether it is paid, and add the start date. Do not include students' names. Choose **Tell CLG**.
4. To change it or say it has ended, open **Change or end this** under the role.

Only you and CLG's owner see these.

### See what needs you on the Overview
**Home** (top of every page) and the **Tutor** tab open your **Overview**. It shows:
- **Next 7 days** (sessions and hours), **Next session**, **Your students** and **Child safety checks**. Tap a box to open that page.
- **Needs your attention**: one line for each thing waiting for you (for example session notes or term reviews to write, a booking to accept, a check to renew, or training to do). Tap a line to go straight to it. When nothing is waiting, it says **All caught up**.
- **Coming up**: your next sessions in the coming week.
- **Plans for your coming sessions**: the focus of your plan for each coming session, or **No plan linked yet**, with a link to open it.
- **Child safety checks to sort out**: any check that is missing, expired or due to renew within 60 days, with a link to add or renew it.

### Set up and use two-step login
Tutors and admins need two-step login, because the app holds children's information.
1. Install an authenticator app on your phone (for example Microsoft Authenticator or Google Authenticator).
2. After you sign in the first time, choose **Set up two-step login**.
3. Scan the code with your authenticator app, enter the 6-digit code it shows, and choose **Turn on two-step login**.
4. Each time you sign in, enter the 6-digit code from your authenticator app.

### Put CLG on your phone's home screen
Choose **Add CLG to your home screen** at the bottom of any page and follow the steps for your phone.

### Get a refresher on the page you are on
Every page has a **Show me how** button next to its heading. Choose it to see the App guide steps for that page, without leaving it. From there you can also choose **Open the whole App guide**, or **Take the app tour again**.

### Take the app tour again
The first time you open your dashboard, a short **app tour** shows the main parts of the app and why each one matters. To take it again, choose **Show me how** next to any page heading, then **Take the app tour again**. You can also open **App guide** in the side menu and choose **Take the tour again** at the top. If you stopped part-way, the button says **Carry on the tour** and starts where you left off.

## Your profile: checks, subjects and hours

CLG can only match you with students, and show you their sessions, while your child safety checks and training are confirmed and in date for the state or territory where each student lives. You do not need the check of the state or territory you live in unless you have students there. Until you have students, **Where you stand** lists South Australia's checks, because CLG is based there.

### Add or renew a child safety check
1. In the side menu, choose **Child safety checks**.
2. Under **Add or renew a check**, choose the check (for example Working with Children Check, RRHAN-EC training, Victoria's mandatory child safety training or first aid). RRHAN-EC is needed for South Australian students, and Victoria's training for Victorian students.
3. Enter the card or certificate number (not needed for training or first aid), the date it was done or issued, and the expiry date for a working with children card.
4. Add a copy: a PDF or a clear photo of the whole card or certificate. Only you and CLG admins can open it.
5. Choose **Send to CLG**. CLG checks it against the official record and confirms it.

Tip: **Where you stand** shows what is confirmed and when each check runs out. A check you have sent shows **Sent, waiting for CLG** until CLG confirms it. You get a reminder 60 days and again 30 days before a check expires (CLG's admins are told at 30 days too). If a check lapses, your sessions are hidden until it is renewed.

### Say what you teach
1. In the side menu, choose **What you teach**.
2. Choose a subject and the year levels you teach it at (for example Maths from Year 3 to Year 10).
3. Choose **Add subject**. Add each subject separately.

### Set your hours and availability
1. In the side menu, choose **Hours and availability**.
2. Enter the most hours you can work each week, then choose **Save hours**.
3. Under **Where you travel from**, add your home or another address you travel from (for example "Home" or "Uni"), then choose **Add address**. Only you and CLG admins can see it.
4. Add each time you are available: the day, from and to, and where you can teach. Casual tutors give each time as a block of at least 2 hours, because each day a casual tutor works is at least 2 hours. A shorter time is refused, and any older time shorter than 2 hours is marked so you can replace it. This does not apply to part-time or full-time staff with agreed weekly hours. Tick **Online**, **At public libraries within my travel distance**, **At learners' homes within my travel distance**, or a mix. For in-person times, choose the address you are **Travelling from** and the **Most km I will travel** (in a straight line). Choose **Add time**.
5. The address and distance can be different for each time. Libraries within your distance (and within the family's) are offered for you, so you do not need to pick libraries.
6. Remove a time you no longer have with its remove link. An address cannot be removed while a time still uses it.

### Say where you teach
1. In **Sessions**, choose **Where you teach**.
2. Tick how you teach (online, in-person, or both), then save. If you set travel distances on your times, you do not need to tick libraries here.
3. Library not in the list? Add its name and suburb, and choose **Suggest library**. CLG checks it before families can book it.

### Confirm your availability for next term
About 4 weeks before a term ends, CLG asks **Is your availability right for next term?** on your Sessions overview. Check your hours, then choose **No changes** or **I have updated it**.

## Sessions

Open **Sessions** in the side menu. Its sections are **Overview**, **Bookings**, **Away dates**, **Requests**, **Blocks**, **Notices** and **Where you teach**. Times are Adelaide time. Tutors do not book sessions: CLG offers them, and you accept.

### Accept or decline a booking request
1. When you have a request, the Overview shows **You have (number) booking requests to answer**. Choose **See requests**.
2. Check the student, subject, day, time and place.
3. Choose **Accept**, or **Decline** with a note to the family saying why.
4. Answer within 48 hr, or the request runs out and the time is freed.

Tip: When CLG offers a time to both you and the family, you see **Approve** and **This time does not suit** instead. It is confirmed once you both say yes. You have 3 days, with a reminder after 2. After that the offer closes for now.

### Sign on to a session
1. From 30 minutes before the session, **Sign on** appears next to it on the Overview.
2. Choose **Sign on**. For a library session, your phone asks once to share your location. The app only checks that you are at the library and keeps the result, never your location.
3. You are signed off automatically at the booked end time.

### Tell the family and CLG you are running late
1. From 3 hours before a session until 30 minutes after it starts, **Running late?** shows next to it on the Overview (until you sign on).
2. Open it, choose about how late you will be, and say briefly why. Only CLG sees the reason.
3. Choose **Tell the family and CLG**. The parents (and the learner, if they have their own login) get an app notice and an email. CLG gets an app notice.
4. If you sign on more than 5 minutes after the start, the app records a late start, whether or not you sent a notice. Session pay starts from when you sign on.
5. **Your late starts (last 90 days)** on the Overview lists your own late starts. CLG reviews these.

### Join an online session
Choose **Join** next to the session on the Overview, or on your **Weekly calendar**. It opens Microsoft Teams.

### Mark whether a session happened
After a session, **Did these sessions happen?** shows on the Overview. Choose **Done** or **No-show** for each one. To record a no-show you must be signed on, so always sign on when you arrive or open the online session. If the student has not arrived, wait 15 minutes after the start, then choose **No-show**. The app will not take a no-show before then. You are paid for the full session, so keep working on your set training, preparation or tutor admin. The app tells you how long and until about when: the booked time, or up to 2 hr if the 2 hr minimum applies and you have no other sessions that day. Record it on **My pay**. If you could not sign on, contact CLG to record the no-show. You do not write a summary for a no-show: the app shows the no-show as that session's summary under **Recent sessions**, and your plan from the last session moves on to the student's next session with you. The 15 minutes for the summary and plan are not paid for a no-show.

### Record a different finish time
1. On the Overview, open **Your recent sessions**.
2. Choose **Finished at a different time?** next to the session.
3. Enter the time you finished and why, then choose **Send to CLG**. Do this within a week. CLG confirms it before pay.

Tip: Only record a finish that is more than 15 minutes early, or a session that ran over. Finishing up to 15 minutes early counts as finishing on time.

### Move a session
If one of your sessions needs to move and it is more than 24 hr away, you can ask the family instead of cancelling. No CLG admin is needed.
1. On the Overview, find the session and choose **Move**.
2. Choose a new day and start time within 7 days (and a second choice if you like), then choose **Send the new times**. The family picks one, and the session moves (same length and place).

Tip: The family has 48 hr to answer (or until 24 hr before the session), with a reminder every 6 hr. If nobody answers, the session stays where it is. A session can be moved once, and a make-up session cannot be moved. Families do not move sessions: asking for another time gives up their booked time, so they cancel and pick up to three of your free times instead.

### Cancel a session
1. On the Overview, find the session and choose **Cancel**.
2. Choose a reason (please do not include health details).
3. Offer up to three other times within 7 days after the session. The family picks one. If no time works, tick that box and CLG will help.
4. Choose **Cancel this session**.

### Pick or confirm a make-up time
If a family cancels 24 to 2 hr before a session, they pick up to three of your free times, and **Pick a make-up time** shows on the Overview. Accept one by 2 hr before the original session to book it, or choose **None of these work** and say why. If you do not accept one in time, it is a late cancellation: you are paid 50% of the session (up to 1 hr). If you accept one, you are paid for the new session only. If the family found no free time, **Can you offer a make-up time?** shows instead: offer up to three extra times if you can (this is not required). If CLG offered the times and the family picked one, confirm it under **Confirm a make-up time**.

If the student does not come, you are paid for the full session (see above). If a family or CLG cancels with less than 2 hr notice, you can choose:
- **Sign on** next to the cancelled session (from 30 minutes before the start until the booked finish) and work on your set training, preparation or tutor admin. You are paid for the full session, and the app tells you how long to work (up to 2 hr if the 2 hr minimum applies). Record the work on **My pay**.
- Or do not sign on. You are then paid 50% of the booked time, up to 1 hr.

### Confirm a change of tutor or time
If CLG wants to move a student's sessions to you (or change the day and time), a **Please confirm a change** card shows on the Overview. Choose **Confirm**, or **Decline** and say why. Nothing changes until everyone has confirmed. If the change is still waiting 24 hr before a session, that session is cancelled. The current tutor is told not to go. As the new tutor, a **Session cancelled: please choose what happens** card shows: choose **Confirm the change** (the session comes back with you if everyone confirms in time), **Offer other times**, or **Keep it cancelled**. A session less than 2 hr away when the change is sent stays booked, and it is not a no-show for you or the family: if you choose **No-show**, CLG is told, follows up and rebooks it, and there is no no-show pay for it.

### Add away dates
1. In **Sessions**, choose **Away dates**.
2. Choose yourself, then the first and last day away.
3. Under **Is this full time off?**, choose **Yes, full time off: no tutoring at all**, or **No, I am still available for online tutoring**.
4. If you are still tutoring online, choose **In my usual online times (from Hours and availability)**, or **In different times**. For different times, choose a day, a **From** time and a **To** time for each time you can tutor online, every week of this time off. Choose **Add another day or time** for more.
5. Add times you could offer instead that week, if any. CLG uses them when it contacts the families.
6. Choose **Save away dates**. New bookings skip those days, except online sessions in your online times. If you made a mistake, choose **Remove** within 2 hours.
7. After 2 hours, if you are still tutoring online, each family with an in-person session at a time you can do online is asked whether they would like it online with you instead. If they say yes, the session becomes an online session with a Teams link and you are told. If they say no, or do not answer by 24 hr before the session, it is cancelled and you are told.
8. CLG is told about your other booked sessions on those days (sessions in person at times you cannot do online, or online sessions outside your online times). Online sessions in your online times stay booked as normal. CLG contacts each family to offer another time, an online session or another tutor, or cancels the session.

Tip: Tutoring online during time off is your choice. Only tick it if you really want to work then.

### Offer a time for a family's request
1. In **Sessions**, choose **Requests**.
2. Find the request from your student's family (for example an extra session before a significant date, such as a test, exam or assignment due date).
3. If the family picked times from your free times, they show under the note, each with online or in person and the length. These were free when the family picked them.
4. If you can, choose a date, time, length and place (one of the picked times if one suits), add a note for the family, and choose **Offer this time**. The family then approves it.

Tip: Families only see your free times from **Hours and availability** (and your online times during time off), never why you are busy or who else you teach. Keep your hours up to date so the times they see are right.

### Answer a check-in about a new student
When you start with a new student, a card on your dashboard asks how it is going 1 week, 2 weeks and 6 weeks after your first session together.
1. Choose how the sessions are going (1 to 5) and whether you think you are a good fit for the student.
2. Add a comment if you like, and tick **Please contact me about this** if you would like CLG to get in touch.
3. Choose **Send**, or **Skip this check-in**.

When you stop working with a student (for example after a change of tutor), a card asks how the sessions went and how well the ending was handled. Answer it the same way.

Tip: Only CLG's office team sees your answers. The family does not, and you do not see theirs.

### If a match is not working
1. In **Sessions**, choose **Blocks**, then **Block a student**.
2. Write why. Only CLG sees the reason, and the family is not told.
3. Choose **Block this student**. CLG will follow up with you.

### See your week, and add sessions to your own calendar
1. In the side menu, choose **Weekly calendar**.
2. Under **Add to your own calendar**, choose **Make my calendar link** and follow the steps for Google, Outlook or Apple calendar.
3. The calendar shows only each student's first name, the subject, the time and the place. Join online sessions from the app.
4. If you share the link by mistake, choose **Make a new link**.

### Notices and reminders
In **Sessions**, choose **Notices**. Under a notice, choose **Mark as seen** once you have read it, or **Mark as done** once you have dealt with it (it moves to the **Done** list at the bottom; choose **Not done yet: put it back** if you ticked one by mistake). You get a reminder 24 hr before each session and another 1 hr before.

Quiet hours are off unless you turn them on. Under **Your quiet hours** in **Notices**, tick **Turn on quiet hours**, choose the times (10pm to 5am is suggested) and choose **Save**. During your quiet hours, requests (such as a session request or a make-up time) still arrive in the app straight away, and any time to answer starts when they arrive, not when your quiet hours end. Only pop-ups and emails wait.

### Get pop-up notifications on your phone or computer
Pop-ups tell you straight away about reminders, booking news, progress note reminders and help chat replies, even when the app is closed or you have been signed out. They never show a student's name or other details, so they are safe on a locked screen.
1. The first time you sign in on a phone or computer, a **Turn on notifications** box asks you. CLG uses notifications mainly for session reminders and messages about CLG's services. Choose **Turn on notifications**, then **Allow** when your phone or browser asks. If you chose **Not now**, go to **Sessions**, choose **Notices**, and choose **Turn on pop-ups on this device** on the **Pop-up notifications** card.
2. When your browser asks, choose **Allow**.
3. Choose **Send me a test** to check it works.

Tip: On an iPhone or iPad, add CLG to your home screen first, open it from there, then turn on pop-ups. To stop them on a device, choose **Turn off on this device**.

## Students and progress

### See your students
1. In the side menu, choose **Your students**.
2. Each student shows their subject and a **Progress and notes** link.
3. You only see students you are matched with, and only what you need to teach them.

### Write the session summary and plan
When each session ends, you get a **Session summary and next plan** notice as a prompt. After each session you send two things in one form: the session summary and your plan for the next session. You are paid 15 minutes for both: about 5 minutes for the summary and about 10 minutes for the plan. A no-show needs neither: the recorded no-show is that session's summary, your last plan carries over, and the 15 minutes are not paid. The form shows the minutes so far. Both are due before your next session with that student, or within 24 hr of the session, whichever is first. Writing them never stops you being booked straight after a session: you can write them later, as long as they are in by the due time. The app reminds you before the due time if one is missing, and CLG follows up anything still missing after it. Families are promised the summary within 48 hr.
1. On **Your students**, **Session notes to write** lists what is due. Choose **Write summary and plan**.
2. **Part 1: Session summary**: fill in what went well, the next step, any homework or practice and its due date, and one thing to try at home. Use **Note for CLG staff only** for anything just for CLG.
3. To share a photo of the whiteboard or a worked example, choose a file under **File from this session** (a PDF or photo up to 3.5 MB) and give it a name. Photograph the work only, never the student.
4. **Part 2: Plan for the next session**: write the **Focus for the next session** and **How you will teach it**. You can add what to **Review first** and **How you will know it worked**. The plan is optional when the student was absent, or when no next session with you is booked yet.
5. Tick the **Materials for the next session** you will use from the materials library, and add any **Other resources** (textbook pages, websites, equipment).
6. Choose **Save summary and plan**. The family and student see the summary and any files (not the staff-only part). The plan is only for you, any cover tutor and CLG staff.

Tip: Build the plan's focus on the next step you just wrote. One clear focus is enough. For a session that was not booked in the app, use the link under **Session summary and plan**.

### Use your plan before the next session
1. Your **Overview** has **Plans for your coming sessions**, with each plan's focus. Choose **Open plan**.
2. On the student's progress page, **Plan for the next session** shows the focus, the steps and the materials. Choose a material to open it.
3. To add or change the plan (for 7 days after the summary), open **Change this plan** on that card, then choose **Save changes to the plan**.

### Add or remove a session file later
For 7 days after the summary, open the student's progress page. Under **Recent sessions**, choose **Add a file to this session**, pick the file and choose **Add file**. Choose **Remove** next to a file to take it away.

### Write or change the yearly study plan
1. Open the student's progress page and open the **Yearly study plan** card.
2. Choose **Write the (year) plan**, or **Change the (year) plan** if there is one.
3. Write an **Overview of the year**, then for each term a **Focus** (topics and skills). Tick the goals and assessments from the roadmap that belong to each term.
4. When you change a plan, add a short note under **What changed and why**. The family sees it.
5. Choose **Save the plan**. Each save is kept as a dated version, and the family is told.
6. Before your first yearly plan, finish the study plan training in **Training**.

### Set goals and skills
1. Open the student's **Progress and notes**.
2. Under **Add a goal**, write the goal, choose the curriculum skills it covers, and an aim-by date if you like.
3. Choose **Add goal**. As the student improves, move the skill levels up on **Goals and skills**.

### Read and add learner notes
1. Open the student's **Progress and notes** and open **Learner notes**.
2. Read what CLG has noted, such as goals the family mentioned when they first got in touch, and what works well for the learner.
3. To add a note (for example a goal you agreed with the learner), write it and choose **Add note**. CLG admins and the learner's other tutors can see it. The family cannot.

### Look at work the family uploaded
When a family uploads a school report, a school learning plan or marked work, it shows under **New uploads from families**. Choose **Have a look**, then **Look at it and link skills** to add a comment and link any skills it shows.

### Write a term review
1. When a family books a term review, it shows under **Term reviews and end-of-year reports to write**. Choose **Write review**. If the family chose a yearly review, it is called an **End-of-year report**: it looks back over the whole year, not just the last term, and you are paid 2 hours for it instead of 1.
2. Write how the term went, the focus for next term and your recommendation.
3. Send it by the date shown. CLG checks it before the family sees it, and may send it back with changes to make.
4. Before you can send a term review, finish the term review modules in **Training**. You can save your draft at any time.
5. Allow about 1 hour to write it. Once CLG approves it, 1 hour at your tutor rate is added to your pay for you. Do not log it.

### Find materials
1. In the side menu, choose **CLG materials**.
2. **For your students' goals** shows materials tagged with skills your students are working on.
3. Use **Find a material** to search by subject or year level. You see materials for the subjects and year levels you teach.

## Training, handbook and pay

### Do your training
1. In the side menu, choose **Training**. **To do now** lists your compulsory and due modules.
2. Open a module, read each lesson, then do the quiz. You need 100%, and you can try as often as you like.
   - Short of time? Choose **Done, save my place** under each lesson you finish, or **Save my answers and finish later** in the quiz. Next time, **Carry on from lesson** takes you back to where you were.
   - Compulsory modules, and modules CLG assigns to you, are paid for the time you really spend on them, once you finish. While one of these modules is open, the page shows **Time recorded so far**. The time pauses when you leave the page or do nothing for 5 minutes (a lesson video playing counts as active), and it adds up over several visits. Only the minutes are recorded, nothing about what you click or type. Each module also shows a guide time (most take about 5 to 10 minutes, and modules with a practice task about 25 minutes): take as long as you need. Other modules you choose to do in your own time are only paid if CLG approved it first.
   - When you finish, **Check your time** shows the recorded minutes. If they are wrong (for example you read part of the module offline, or the page lost its connection), change them and say why, then choose **Save my time**. You can do this once, by the end of the day you finish. After that, the recorded time is used. CLG approves the time before it is paid, and may ask you about a time that is much longer than usual.
   - Going back over a module you have already finished is not recorded or paid again.
   - If you are a casual, you can only do training on a day you are booked to work (a lesson, or other work you log for that day under Log hours), so it is part of your paid hours that day. On other days the module shows a note instead of its lessons and quiz.
   - If you are a new casual tutor, your compulsory training is not due until your first student is confirmed. The app then books a 2-hour training block in your available times on the day of your first session, before it (straight before it when your times allow), and tells you the day and time. It shows on **Training** and on each module. Before you start, keep the whole 2 hours free: 30 minutes is to prepare for your first student, and the rest is for the compulsory safety modules (about 70 minutes). All of it is paid. The block is busy time, so no other session can be booked into it. If the session moves, the block moves with it. If it is cancelled, the block is removed until a new first session is booked. The rest of the starting course is due 4 weeks after the block, on your working days.
   - If your safety modules are not finished by your first session, that session still goes ahead. They must be finished at least 24 hours before your next session, or CLG cancels that session (the family is not charged, and you are not paid for it).
   - If all your students are adults (18 or over), the three child safety modules show as **Optional** for you. You must finish them before you can be matched with a student under 18.
   - Some quiz questions show a screenshot of the app and ask what you would press or where you would write.
   - Some modules end with a **Practice task (checked by CLG)**, for example a session summary for a made-up student. Write it in the box and choose **Send to CLG to check**. Lauren or Carla approves it or sends it back with what to change. The module is finished once the quiz is passed and the task is approved. Never write about a real student in a practice task.
   - The safety modules (1 to 8) are done in order. If an earlier one is not finished, the module tells you which one to do first.
   - Before your first term review or drafting job, finish the modules for it. If you are given a term review before you have done them, they are added to your To do list and you are told.
   - If you teach a student whose family pays for study plans, the study plan module is added to your To do list, due before your next session with them, and you are told. It is paid for the time you spend on it.
3. When you finish, download your certificate from the module. Compulsory safety modules must be done before new students are matched with you.

### Do your set work
CLG may set you tutoring admin work, such as making resources. It shows under **Set work from CLG** on your **Training** page, with about how long it takes and any due date.
1. Do it when a student does not come, or a family cancels with under 2 hours' notice. You are paid for that session time, so use it for set work and training still to do. A training module you finish in that time is not paid again for the part already paid as session time.
2. Do it by the due date if it has one.
3. When it is finished, write a line under **What you did** (for example, where you saved it) and choose **Mark done**.

### Use the handbook
In the side menu, choose **Handbooks**. Search for a word (for example late, concern, sick or privacy). **Something has happened** is pinned at the top in red.

### Keep and share learnings
1. In the side menu, choose **Learnings**. **Team learnings** shows what CLG has learned together.
2. Under **My learnings**, give a learning a **Short title**, write **What was learned** and choose **Save learning**. Only you can see your own learnings. Do not write students' or families' names.
3. To share one, open **Change, remove or suggest for the team** under it and choose **Suggest for the team**. Carla or Emma may change the words so they work for everyone, then add it to the team learnings. You are told either way, and if it is not added you see their note and can change it and suggest it again.

### Check your pay and log extra hours
1. In the side menu, choose **My Pay**. **Your rates** shows your pay rates.
2. Under **Log hours**, choose **What kind of work?** (for example **Lesson preparation and planning** or **Making learning materials**), then the day and hours. Write **What you did** and **What you finished or achieved**. CLG checks both before approving. Log each pay week's hours by the day after the pay week ends.
   - For **Work during a no-show or late cancel**, also choose the session under **Which session?**. That time is already paid with the session, so it is recorded and checked, not paid again.
   - If a family or CLG cancels with under 2 hr notice and you do not sign on to do set work, you get late-cancel pay (50%, up to 1 hr). Notice counts from the real time the cancel was saved, even late at night: a 7am session cancelled at 11pm the night before is 8 hr notice.
   - The 15 minutes after each session (summary and planning), 30 minutes of **First-session preparation** for your first session with a student (and your first session with them each year), app training modules, and 1 hour for each term review CLG approves (2 hours for an end-of-year report) are added for you. Do not log them.
   - **At least 2 hours each day you work (casual tutors).** On each day you teach a lesson or do admin work, do and record at least 2 hours of paid work. Lessons, the 15 minutes after each session, training, preparation and other set work all count. If a day has less than 2 hours recorded, the next morning you get a notice **Less than 2 hours recorded for** that day: log the other work you did that day under **Log hours**. Hours you have logged count even before CLG approves them. CLG always pays at least what the award requires.
3. Changed your mind? Choose **Take back** before it is approved.
4. **Last 8 weeks** shows your sessions and hours. If you tutor school students on a weekday before 7am or after 7pm, a weekend or a public holiday, and your rate is below the award rate for that time, a **Penalty rate top-up** line pays the difference. Under the award you move from Level 1 to Level 2 after 3 months with CLG, and the app raises your school rate then if it is below the Level 2 minimum. If a time looks wrong, record the right finish time on the session, or contact CLG.

### Record drafting feedback
Students in the Student Success Program get drafting feedback time each year (Year 12 20 hr, Year 11 15 hr, Year 10 10 hr, Years 7 to 9 5 hr), and families can buy more in Billing.
1. Finish the drafting modules in **Training** first.
2. In **My Pay**, under **Drafting feedback**, choose the student (it shows the time they have left this year), the day, the hours (in 15-minute steps) and **What did you review?**. Choose **Record drafting feedback**.
3. It comes off the student's time and is added to your hours under **Log hours** for CLG to approve. Do not log it again. If you choose **Take back**, or CLG declines it, the time goes back to the student.
4. If a student does not have enough time left, the app says so. Let the family know they can buy more drafting feedback in Billing, or ask CLG.

### Check your decision steps
1. In the side menu, choose **Decision steps**. **My decision steps** has one line for each kind of problem, for example a student who does not show up. It shows your step (how much you need Carla before you act), your goal, and when it last moved. Open **What each step means** for the five steps.
2. Carla moves your steps at your check-ins and you get an app notice. During probation everything is at Step 1.
3. At Step 4, open **Record a decision** under **My decisions log**. Write **The problem**, the **Options you considered** (at least three) and **The one you chose, and why**, then choose **Record decision**. Carla and Emma can read your log and add notes, which you see under **Notes on this record**.

## Help and safety

### If you are worried about a child
1. If a child is in danger now, call 000.
2. Choose **Child safety** (in red, top of every page). Report to the child protection line for the child's state, then tell CLG with the form.
3. In the form, answer **Is this about someone who works for CLG?** (Yes or No). If Yes, type a name in the search box and tick each person it is about (up to five).
4. Under **Which child is it about?**, type a name to search and choose the child. If they are not listed, choose **Someone not listed**, then give their name and state.
5. Concerns are confidential. If your concern is about someone at CLG, they never see it.
6. **Policies and the law** on that page opens the CLG Child Safe Policy and the CLG Staff Code of Conduct as PDFs.

### Ask CLG a question (Help chat)
1. Choose **Help chat** at the top of any page (on a phone, tap **Menu** first), then **Ask CLG a question**.
2. Choose what it is about (for example **My Pay (CLG staff)** or **Sessions and bookings**). If it is about one of your students, choose them under **Who is it about?**.
3. Give it a short title, write your message and choose **Send to CLG**. CLG replies in the chat, and you get an email saying there is a reply.
4. CLG may also start a chat with you. A number next to **Help chat** shows chats with a new reply.

Tip: Families talk to CLG in their own chats, which tutors do not see, so you do not need to chase families for missing details.

### Book a meeting with Carla
1. In the side menu, choose **Meet with Carla**.
2. Fill in **About**, **Context** and **Goal**, so Carla can prepare. Use first names or initials only for students. Choose **How urgent?**, **How long?** and **How to meet?**. If you are not sure whether it is urgent, choose urgent.
3. Suggest 2 or 3 times you can do (Adelaide time) and choose **Send to Carla**. Carla replies within 1 business day, and straight away when it is urgent.
4. Carla confirms one of your times, offers a different time (choose **Accept this time**, or cancel), or answers without a meeting. You get an app notice each time, and a number next to **Meet with Carla** shows a time waiting for your answer. A quick question may be better in Help chat.

### Give feedback or report an app issue
- **Feedback**: praise, ideas or worries about the app, CLG's service or people at CLG.
- **Report app issue**: something in the app is not working. Add a screenshot if you can.

### Your privacy and name
Choose **Your privacy** to download your information or ask CLG about it. Under **Quoting what you write**, you can let CLG quote what you write in its advertising without your name (off unless you turn it on). Tap your name under **Signed in as** to change it (on a phone, tap **Menu** at the top right first).
`, // End of the guide's text.
}; // End of the tutor guide.
