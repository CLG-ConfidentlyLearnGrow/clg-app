// Summary: the app guide for parents and carers: what they can do in the
// CLG app and how, step by step. The text below is the guide itself, in
// the simple layout read by parseGuide in ./index.ts ("##" a part, "###" a
// task, "1." a step, "-" a bullet point, "Tip:" a tip). Words in **stars**
// are shown in bold: they are the exact names of buttons and menu items,
// so people can find them on screen. Update this text whenever a feature
// for parents changes.
//
import type { GuideSource } from "./index"; // The shape of a guide's words (for type checking only).

// The parent guide's words. (Text inside the backticks is the guide itself,
// not code, so its lines don't carry code comments.)
export const PARENT_GUIDE: GuideSource = { // The guide:
  title: "App guide for families", // its title (the Family profile: Carla, 20 Nov 2026),
  who: "For parents and carers who use the Family dashboard. An adult learner who pays for themselves uses the Student guide.", // who it is for,
  text: `
## Getting around

The app has a few parts that are always there:

- **Home** (top of every page) takes you to your **Overview**: a quick look at what needs you, your children and their next sessions.
- A page you open from your dashboard, such as a child's progress page, has a **Back** button at the top that takes you back.
- The side menu on your dashboard has **Overview**, **Your children**, one **(name)'s learning** item for each child (for example **John's learning**), **Sessions**, **Weekly calendar**, **Add a child**, **Billing** (only if you pay) and **App guide**. A number next to a menu item means something is waiting for you there. A menu item with smaller items under it (for example **Sessions**) has an arrow at the end of its row. Click the arrow to open or close those smaller items from any page, without leaving the page you are on. When they are folded away, the number beside the menu item adds up all of theirs.
- **Child safety** (in red, top of every page) is where to go if you are ever worried about a child.
- **Help chat**, **Feedback**, **Your privacy** and **Report app issue** are at the top of every page too. On a phone, tap **Menu** (top right) to see them, your name and **Sign out**.
- If you have more than one role (for example you look after a child and also learn with CLG yourself), tabs at the top (such as **Family** and **Student**) let you switch between your dashboards.

### Sign in
1. Go to app.clgtutoring.com and choose **Sign in**.
2. Enter your email and password.
3. Forgot your password? Choose **Forgot your password?** and follow the email from CLG.

Tip: If CLG set up your account for you, open the link in your welcome email to choose your password. The link works once. If it has run out, ask CLG to send a new one.

### Register interest first (no account needed)
Not ready to create a profile yet? Choose **Register tutoring interest** on the CLG home page (app.clgtutoring.com/interest). Fill in your details and a few details about each child, then choose **Register interest**. A member of the CLG team will contact you, usually within two business days.

### Create a profile yourself
1. Choose **Create a profile** on the CLG home page or the sign-in page.
2. Under **I am signing up as**, choose **A family (a parent or carer)**.
3. Enter your name, email and a password (at least 12 characters, with upper and lowercase letters and a number).
4. Tick that you agree to the privacy policy and terms, then choose **Create profile**.
5. Check your email and open the link to confirm your account.

### See what needs you on the Overview
Your dashboard opens on **Overview** (also first in the side menu). It shows, at a glance:
- **Next session**, **Next 7 days**, **Times to approve** and **New from tutors**. Tap a box to open that page.
- **Needs your attention**: one line for each thing waiting for you (for example a session time to approve, or a child's details to finish). Tap a line to go straight to it. When nothing is waiting, it says **All caught up**.
- **Your children**: each child with their tutors and next session, and a **Progress** link.
- **Coming up**: your family's next sessions in the coming week.
- **Billing** (only if you pay): invoices to pay and anything still to set up.

Tip: If your family's sessions are on hold because an invoice is overdue, an amber **Sessions on hold** box shows at the top, even if someone else pays.

### Agree to the family terms
The first time you sign in, the app shows **Welcome to CLG**. Read the summary of the privacy policy and terms, then agree to carry on. You can read them again at any time from **Privacy** at the bottom of each page.

### Put CLG on your phone's home screen
1. Choose **Add CLG to your home screen** at the bottom of any page.
2. Follow the steps for your phone or computer (iPhone uses Safari's **Share** button, Android uses Chrome's three dots).

### Change your name
Your name is shown at the top right under **Signed in as** (on a phone, tap **Menu** at the top right to see it). Tap it to change your first or last name.

### Read announcements from CLG
When CLG sends news for every family (for example a policy change or term dates), you get an email and an **Announcement from CLG** box at the top of your **Overview**. Read it, then choose **Mark as read** to clear it. If you turned on pop-ups, a pop-up tells you there is a new notice.

### See what has changed in the app
After an app update, a **What is new** box shows the changes for your dashboard once. To see them again, choose **What is new** at the bottom of any page.

### Get a refresher on the page you are on
Every page has a **Show me how** button next to its heading. Choose it to see the App guide steps for that page, without leaving it. From there you can also choose **Open the whole App guide**, or **Take the app tour again**.

### Take the app tour again
The first time you open your dashboard, a short **app tour** shows the main parts of the app and why each one matters. To take it again, choose **Show me how** next to any page heading, then **Take the app tour again**. You can also open **App guide** in the side menu and choose **Take the tour again** at the top. If you stopped part-way, the button says **Carry on the tour** and starts where you left off.

## Your children

### Add a child
1. In the side menu, choose **Add a child**.
2. Enter your child's full name, date of birth, the state they live in, their year level this year and their school (or "Home schooled").
3. Choose the subjects they would like help with, and the level they work at if you know it.
4. Add what you would like CLG's support to achieve, and anything else that helps (please leave out medical details; CLG will ask privately if needed).
5. If your child has learning needs, you can add them and give consent for CLG to use them to plan support.
6. Choose **Add child**.

Tip: If another parent or guardian has already added this child, say so on the form. CLG links you to the same profile instead of making a second one.

### What happens after you add a child
1. CLG checks your child's details. The child shows "CLG is checking the details" until this is done.
2. CLG matches your child with a tutor who suits their year level, subject and location.
3. CLG sends you a session time to approve (see **Sessions** below).
4. Once matched, you see your child's tutor on **Your children**, and a **Progress** link.

### Finish details CLG started for you
If CLG set up your child's profile during a phone call, **Your children** shows a card saying **Please finish (name)'s details**. Fill in what it asks for and save. CLG needs these details to choose the right tutor.

### See a child's learning
Each child has their own item in the side menu, named for them, for example **John's learning** and **Maddie's learning**. Children under 16 do not have their own login, so this is where you see their learning.
1. In the side menu, choose your child's item, for example **John's learning**.
2. See **New updates** from their tutors, **(name)'s steps this week** (tick a step when it is done), and **(name)'s tutors**.
3. Choose **Open (name)'s progress page** to see their goals, progress and next step.

Tip: Until CLG has checked your child's details, the page says **CLG is checking the details**.

### See or change your child's details
1. In the side menu, choose **Your children**.
2. Under your child's name, choose **See or change details**.
3. Make your changes and save.

Tip: Moving to another state or territory? Tell CLG before you move: choose **Tell CLG about a move** under your child's details. Each state has its own child safety rules and tutor checks, so CLG updates your child's state for you.

### Ask about the Student Success Program
The Student Success Program is a planned run of sessions with a study plan, each term review included, and priority when CLG finds a tutor. Places are limited, so CLG looks at each request first.
1. In **Your children**, choose **Student Success Program** under your child's name.
2. Tick **Yes, I would like to ask about a place**, add anything CLG should know, and choose **Send my request**. You can choose **Cancel my request** until CLG answers.
3. If CLG offers a place, you get a notice and an email. The $500 deposit secures the place and must be paid within 72 hours, or the place is forfeited. It is taken from your saved card or bank account, or the person who pays can choose **Pay now** in **Billing**. They get a reminder at 48 hours if it has not been paid.
4. Once the deposit is paid, the box says the place is secured. The rest is paid in full by the finish date, or monthly (with a $10 plan fee each payment) or weekly (with a $5 plan fee each payment), as CLG set up. The person who pays sees each payment and its date in the box and in **Billing**, and is reminded the day before each one.
5. Once everything is paid, the box says your child is in the Student Success Program.

If a payment is missed, the person who pays is told, and the place is forfeited after 7 days unless it is paid or a payment plan is agreed with CLG. If you pay weekly and sessions are missed two weeks in a row because the weekly invoice was not paid, the place is also forfeited unless a plan is agreed with CLG. A forfeited place puts your child back on the waiting list. If CLG cannot offer a place, you are told, and you can ask again later.

### Give your child their own login (16 and over)
A child aged 16 or over can have their own login. They keep their details, history and tutor, and you can still see everything. Each child with their own login sees only their own profile, never a brother's or sister's.
1. In **Your children**, choose **Give (name) their own login** under their name.
2. Enter your child's own email address.
3. Choose **Send login link**. Your child gets an email to choose their password.

## Sessions

Sessions are booked by CLG for now. CLG finds a time with a tutor who suits, and you approve it in the app. Open **Sessions** in the side menu. Along the top (or in the side menu on a phone) are its sections: **Overview**, **Bookings**, **Preferred times**, **How long to book**, **Away dates**, **Requests**, **Blocks**, **Notices** and **Book again**. All times are Adelaide time.

### Tell CLG which days and times suit
1. In **Sessions**, choose **Preferred times**.
2. For each child, tick the days and parts of the day that suit (morning, middle of the day, afternoon, evening).
3. Add any tutor preferences, for example experience with dyslexia or exam preparation.
4. Choose **Save preferences**.
5. Under **How far you will travel**, enter your street address (or another place you travel from) and the most km you will travel to a library, in a straight line. Choose **Save travel distance**. Only your family and CLG admins can see the address; tutors do not.
6. Under the study period, choose your child's school terms (SA government or SA private), or add your own study dates for university or TAFE.
7. Add your child's last day of school in Term 4 (this changes by school and year level), then save.

Tip: These are preferences, not guarantees. CLG offers libraries within your travel distance and within the tutor's.

### Say how long to book sessions for
1. In **Sessions**, choose **How long to book**.
2. Choose the last date for sessions (up to a year ahead), or pick the end of a term.
3. Say whether you want sessions in the school holidays and on public holidays.
4. Save. You can change this later.

### Approve a session time CLG offers
When CLG offers a time, you see a notice and a number on **Sessions**.
1. In **Sessions**, choose **Bookings** (or **See offers** on the Overview).
2. Check the day, time, tutor and place.
3. Choose **Approve**, or **This time does not suit** and say why.
4. The booking is confirmed once you and the tutor have both said yes. You have 3 days to answer, with a reminder after 2. If it is not approved by everyone in time, the offer closes for now and CLG gets in touch about another time.

Tip: One parent (or a child 16+ with their own login) can answer for the family. The first answer counts.

### See upcoming sessions and join online
1. In **Sessions**, choose **Overview**.
2. **Upcoming sessions** lists each session with the tutor, subject and place.
3. For an online session, choose **Join** a few minutes before it starts. It opens Microsoft Teams. You do not need a Microsoft account.

### See your week, and add sessions to your own calendar
1. In the side menu, choose **Weekly calendar** to see one week at a time. Use **Last week**, **This week** and **Next week** to move around.
2. To see sessions in Google, Outlook or Apple calendar, choose **Make my calendar link** under **Add to your own calendar**, then follow the steps shown.
3. The link is private. If you share it by mistake, choose **Make a new link** and the old one stops working.

Tip: Calendar apps can take a few hours to update, and online session links stay in the app. Check the app for last-minute changes.

### Ask for another time
Asking for another time gives up the booked time, and a new time is not guaranteed. To ask, cancel the session and pick up to three of your tutor's free times (see **Cancel one session**). If your tutor asks to move a session, an **Answer a request to move a session** card shows on the **Overview**. Choose a **Move to** time, or **Keep the current time** and say why.

### Cancel one session
1. In **Sessions**, choose **Overview** and find the session.
2. Choose **Cancel**.
3. Choose a reason (please do not include health details).
4. Pick up to three of your tutor's free times within 7 days after the session. Your tutor accepts one by 2 hr before the session. If none of the times suit, tick that box: your tutor is asked whether they can offer an extra time, but this is not guaranteed.
5. Choose **Cancel this session**.

What you pay: more than 24 hr before gets full credit. 24 to 2 hr before: if your tutor accepts one of your times by 2 hr before the session, you pay only for the new session; if not, you get half credit. Under 2 hr before (or a missed session) gets no credit, and the session cannot be moved. A session can only be moved once. Notice counts from when you save the cancel in the app, at any time of day or night. If CLG or the tutor cancels, you get full credit.

Tip: If your child is suddenly unwell or there is a family emergency, contact CLG (not your tutor). CLG can waive the late-cancel rule once a year for each child; after that, CLG needs to see proof.

### Pick or confirm a make-up time
If your tutor or CLG cancels a session, a **Pick a make-up time** card shows on the **Overview**.
1. Choose one of the times to book it, or choose **None of these work** and say why. If your tutor offers extra times after you cancelled, you pick one here too.
2. If CLG offered the times and the tutor picked one, you see **Confirm a make-up time** instead. Confirm it, or say it does not work.

### Confirm a change of tutor or time
Sometimes CLG needs to move sessions to a new tutor or a new day and time. A **Please confirm a change** card shows on the **Overview**.
1. Read what will change and from when.
2. Choose **Confirm**, or **Decline** and say why it does not suit.
3. Nothing changes until you and the new tutor have both confirmed.

Tip: If the change is still waiting 24 hr before a session, that session is cancelled, with no charge. A **Session cancelled: please choose what happens** card shows. Choose **Confirm the change** (the session comes back with the new tutor if everyone confirms in time), **Offer other times** (pick up to three of the new tutor's free times, or write which days and times suit, and CLG rebooks it), or **Keep it cancelled**. The first answer from you or your child counts.

### Stop a booking
1. In **Sessions**, choose **Bookings**.
2. Find the booking and choose **Stop booking**.
3. Add a reason if you like, then choose **Stop booking and cancel future sessions**.

### Add away dates
1. In **Sessions**, choose **Away dates**.
2. Choose who will be away, then the first and last day away.
3. Add a reason if you like (for example family holiday or school camp).
4. Choose **Save away dates**. Sessions on those days are cancelled, and new bookings skip them.

Tip: Adding away dates early gets you full credit for those sessions.

### When your tutor is away but can tutor online
If your tutor takes time off but can still tutor online, and you have an in-person session at a time they can do online, a **Your tutor is away: online instead?** card shows in **Sessions**, **Overview**, and you get a notice.
1. Choose **Yes, online with the same tutor** to keep the session at the same day and time on Teams. The Teams link shows on the session.
2. Or choose **No, not online**. Then choose **Cancel this session**. There is no charge. If you would like a different time instead, first pick up to three of your tutor's free times (see **Pick from your tutor's free times** below), or write the days and times that suit, and CLG will contact you to arrange it.

Tip: Please answer by the time shown on the card (24 hr before the session). If there is no answer by then, the session is cancelled with no charge, and you can ask for another time under **Sessions**, **Requests**.

### Ask for an extra or one-off session
1. In **Sessions**, choose **Requests**, then **Ask for a session**.
2. Choose your child, the subject and what you would like: an extra session before a significant date (a test, exam or assignment due date), a one-off in a public holiday week, or another time or tutor while your tutor is away.
3. For an extra session, enter the **Significant date** (the day of the test or exam, or the day the assignment is due) and what it is for. The extra session is booked before that day.
4. Under **Pick from your tutor's free times**, pick up to three times (see below), or write other times that suit in the box.
5. Choose **Send request**. CLG or your tutor offers a time for you to approve.

### Pick from your tutor's free times
When you ask for a different or extra time, you can pick from your tutor's free times over the next 4 weeks.
1. Choose **In person** or **Online**. For a request, also choose the **Length**.
2. Pick a **First choice**, and a second and third if you like. Each time says **online or in person**, **online only** or **in person only**. Times that do not suit the place you chose are greyed out: choose the other place to pick them.
3. Send the form as usual. Picking a time does not book it: your tutor or CLG offers a time, and you approve it.

Tip: Only your tutor's free times show. If none suit, or none show, write the days and times that suit in the box instead.

### Skip public holidays
1. In **Sessions**, choose **Requests**.
2. **Public holiday weeks** lists sessions that fall on a public holiday.
3. Choose **Skip public holidays** for that booking, then ask for a one-off at another time that week if you like.

Tip: Most libraries are closed on public holidays, so a library session that falls on one does not go ahead. The list shows **library closed** for those weeks, and you can ask for a one-off at another time that week.

### Book again before your book-till date
About 3 weeks before your child's book-till date (the date you chose in **How long to book**), CLG asks whether you would like to keep going. You get a notice called **Book again?**.
1. In **Sessions**, choose **Book again**.
2. Say whether you want the same day, time and tutor again.
3. Choose a new book-till date. You can pick the end of a term from the list.
4. Say again whether you want sessions during school holidays and on public holidays.
5. If you want a change, say what (day and time, tutor, or both) and why.
6. Choose **Send answer**. If you chose the same again, the tutor is asked to confirm the new dates.

### Answer a check-in about a new tutor
After your child starts with a new tutor, a card asks how it is going 1 week, 2 weeks and 6 weeks after the first session. It appears at the top of your dashboard.
1. Choose how the sessions are going (1 to 5) and whether you would like your child to keep working with the tutor.
2. Add anything else you would like CLG to know, and tick **Please contact me about this** if you would like a call or message.
3. Choose **Send**, or **Skip this check-in** if you would rather not answer.

When your child finishes with a tutor (for example after a change of tutor), a card asks how the sessions went and how well the ending was handled. Answer it the same way.

Tip: Only CLG's office team sees your answers. The tutor does not.

### If a tutor is not the right fit
1. In **Sessions**, choose **Blocks**, then **Block a tutor**.
2. Choose the tutor and write why. Only CLG sees the reason, and the tutor is not told.
3. Choose **Block this tutor**. The app stops suggesting that tutor for your child, and CLG will contact you to talk it through.

### Read and tick off notices
1. In **Sessions**, choose **Notices** to read news about bookings and reminders before each session.
2. Under a notice, choose **Mark as seen** once you have read it, or **Mark as done** once you have dealt with it. Done notices move to the **Done** list at the bottom (choose **Not done yet: put it back** if you ticked one by mistake).
3. You get a reminder 24 hr before each session and another 1 hr before.

Tip: Quiet hours are off unless you turn them on. In **Sessions**, **Notices**, under **Your quiet hours**, tick **Turn on quiet hours**, choose the times (10pm to 5am is suggested) and choose **Save**. During your quiet hours, notices and requests still arrive in the app straight away and any time to answer starts then; only pop-ups and emails wait until your quiet hours end.

### Get pop-up notifications on your phone or computer
Pop-ups tell you straight away when there is a reminder, booking news, a help chat reply or a "your tutor is running late" notice, even when the app is closed or you have been signed out. They only say what kind of notice it is, never your child's name or other details. Tap one to open the app (sign in again if asked).
1. The first time you sign in on a phone or computer, a **Turn on notifications** box asks you. CLG uses notifications mainly for session reminders and messages about CLG's services. Choose **Turn on notifications**, then **Allow** when your phone or browser asks. If you chose **Not now**, go to **Sessions**, choose **Notices**, and choose **Turn on pop-ups on this device** on the **Pop-up notifications** card.
2. When your browser asks, choose **Allow**.
3. Choose **Send me a test** to check it works.
4. Do this on each phone or computer you use. To stop pop-ups on a device, choose **Turn off on this device** there, or **Remove** next to it in the list.

Tip: On an iPhone or iPad, add CLG to your home screen first (see **Add CLG to your home screen** at app.clgtutoring.com/install), open it from there, then turn on pop-ups. If you said no to pop-ups before, allow them for CLG in your phone or browser settings.

## Progress and learning

### See your child's progress
1. In **Your children**, choose **Progress** next to your child.
2. **Next step** shows what your tutor suggests next, with a tip to try at home.
3. **Roadmap** shows this week's steps and what is coming up.
4. **Goals and skills** shows what your child is working on and how far they have come.
5. **Recent sessions** shows the notes from each session, and any files the tutor added (for example a photo of the whiteboard). Choose a file's name to open it. A session your child did not come to shows as **No-show**.

### See the yearly study plan
1. On your child's progress page, open **Yearly study plan**.
2. It shows the plan for the year term by term, with the goals and school assessments for each term.
3. Plans change during the year. You are told each time, with the tutor's note on what changed, and **Earlier versions** shows how the plan looked before.

### Tell the tutor how it went
1. On the progress page, use **How did it go?** after a session to share how your child felt about it.
2. Use **Tell the tutor** to share feedback, or how practice is going at home. The tutor and CLG see it.

### Share school reports, school plans and marked work
1. On the progress page, find **Work and reports**.
2. Choose the file or photo, say what it is, and add any grade or comment. If the school has made a learning plan for your child (for example a one-plan or a subject plan), choose **School learning plan**.
3. Choose **Upload**. The tutor sees it and can use it to plan.

### Add steps to the roadmap
1. On the progress page, find **Roadmap**.
2. Choose **Add a step**, or add a school assessment or goal with its date. When you add an assessment (a test, exam or assignment due date), CLG is told straight away, so the tutor can plan for it.
3. If your child has study plans with CLG, choose **Plan study steps for me** next to an upcoming assessment, and the app breaks it into small weekly steps.

### Term reviews
Before a term ends, you may be offered a written review of the term from your tutor. It is a paid extra, and the price is shown. For a child in the Student Success Program, each term review is included: you are told it is booked, and there is nothing to pay.
1. On the progress page, find **Term review for (term)?**
2. Under **Would you like a review?**, choose **Yes, please** (it goes on an invoice) or **No, thanks**, then **Save answer**. You can change your mind until the term ends.
3. Once your tutor has written it and CLG has checked it, the review shows on the progress page. You can reply to it there.
- At the end of the year you can choose a **Term 4 review**, which looks at the last term, or a **yearly review**, which looks back over the whole year. The yearly review is called the **End-of-year report**. It takes your tutor longer, so it costs more, and both prices are shown. The card is called **Term 4 review or yearly review?**

## Billing and payments

Only the person or people paying see billing. If you pay, open **Billing** in the side menu. If another parent or carer pays, you will not see Billing, but you will still see **Sessions on hold** on your dashboard if an invoice is overdue.

Tip: Until your family has a bill payer, any parent can set it up. The first parent to choose how often to pay (or agree to the payment terms) becomes the bill payer. To change who pays, or to share invoices between two people, contact CLG.

### Choose how often to pay
1. In **Billing**, find **How often would you like to pay?**
2. Choose weekly, monthly, per term or upfront. Monthly and weekly plans have a small payment plan fee on each invoice ($10 a month or $5 a week to start), shown next to each choice. Per term and upfront plans have no fee.
3. Save. You need to choose before you can book or approve sessions.

### Change how often you pay
1. In **Billing**, open **Change how often you pay** under your family's name.
2. Choose the new plan and choose **Save change**.
3. If you already have an invoice, the change is booked: you stay on your current plan until your next invoice, and the new plan starts with that invoice. The page shows the change and the day your next invoice is expected. Invoices you already have stay as they are, so pay those as usual. Weekly plans pay by card.
4. To stay on your current plan, choose **Cancel this change** before it starts.

### Agree to the payment terms
Before your first invoice, read the **Payment terms** card and agree. Sessions are paid in advance, and if an invoice is overdue, all your family's sessions go on hold until it is paid.

### Set up automatic payment
1. In **Billing**, choose **Set up automatic payment**.
2. Enter your card or bank details on Stripe's secure page. CLG never sees or stores them.
3. To change them later, choose **Change card or bank account**.
4. CLG reminds you 24 hours before every payment, by app notice and email, with the amount and invoice number. Payments are taken from your saved card or bank account automatically, so you do not need to do anything unless you want to change it.

Tip: Weekly plans pay by card. Bank debit gets a small discount on monthly plans, because it costs CLG less.

### If an invoice is updated
If CLG changes your family's hourly rate, unpaid invoices are updated to the new rate. You get a notice with the new total, the invoice shows when it was updated, and the amended invoice is emailed to you. Paid invoices do not change: if your rate goes down, you get credit for the difference on your next invoice.

### Pay an invoice now
1. In **Billing**, find the invoice under **Invoices**.
2. Choose **Pay (amount) now**. If your family shares invoices, it shows your share.

### Credit and sessions on hold
- Your credit is shown on your Billing card. Credit comes off your next invoice.
- If you see **Sessions on hold**, an invoice is overdue. Once the person who pays has paid it, sessions start again straight away. Your tutor is told sessions are on hold, but not why.
- While sessions are on hold, the person who pays gets a notice 48 hr before each session, saying when the session will be cancelled. If the payment is not made, or a payment plan agreed with CLG, by 24 hr before the session (or within 2 hr of the notice, if the hold started later), that session is cancelled with no charge, the tutor is told, and CLG contacts the person who pays to find a time to talk with Carla about how we can help.
- Per term invoices are due on the Wednesday before term starts. If you pay by hand, you get a reminder on the Monday and on the Wednesday, and a follow-up on the Friday if it is still unpaid. Sessions go on hold if it is still unpaid when term starts.
- If your family terms include a booking deposit, it is shown on your Billing card. It equals 2 weeks of your child's sessions, and CLG uses it to pay for their last 2 weeks of sessions, so it is not an extra cost if you stay. If you stop with less than 2 weeks' notice, CLG keeps it. If CLG ends the sessions, it all comes back to you as credit.

### Drafting feedback time
If your child is in the Student Success Program, they get drafting feedback time each year: Year 12 20 hr, Year 11 15 hr, Year 10 10 hr, Years 7 to 9 5 hr. Drafting feedback you buy as an add-on is added to it. Your **Billing** card shows the time left this year. Your tutor records the time as they give feedback. When it runs out, you can buy more in **Add-ons**.

### Buy an add-on
Add-ons are extra support for a child, paid separately from tutoring. You do not need to have tutoring to buy one. Only the person who pays for your family can buy them.
1. In **Billing**, find the **Add-ons** card.
2. Choose the child and the add-on. For an ongoing add-on, choose how often to pay: **Weekly**, **Per term** or **Yearly**. For materials access, name the subject.
3. Choose **Buy add-on**. The invoice is shown under **Invoices** and is taken from your saved card or bank account.
- One-off add-ons (such as a holiday pack or a practice exam) are arranged by CLG once paid.
- Ongoing add-ons start once paid and renew at the end of each period. You get a notice before each renewal. Per term covers the school holidays after the term, and if you buy part way through a term you only pay for the weeks left.
- To stop one, choose **Cancel add-on**. It stops at the end of the period you have paid for, and nothing more is charged. If a renewal is not paid within 14 days, the add-on ends.

## Help, privacy and safety

### If you are worried about a child
1. If a child is in danger right now, call 000.
2. Choose **Child safety** (in red, top of every page) and follow the steps: report to the child protection line, then tell CLG using the form.
3. In the form, answer **Is this about someone who works for CLG?** (Yes or No). If Yes, type a name in the search box and tick each person it is about. Then choose your child under **Which child is it about?** (or **Someone not listed**, then give their name and state).
4. Your concern is kept confidential and is sent under your name, so CLG can follow it up. **Concerns you have raised** on that page shows only you what you sent.
5. **Policies and the law** on that page opens the CLG Child Safe Policy and the CLG Staff Code of Conduct as PDFs.

### Talk with your child about their rights
On the **Child safety** page, choose **Your rights at CLG**. The version for children under 16 is written to read together with your child: what they can expect from their tutor, what a tutor must never do, and how to get help. There is a separate version for students aged 16 and over.

### Ask CLG a question (Help chat)
1. Choose **Help chat** at the top of any page (on a phone, tap **Menu** at the top right first).
2. Choose **Ask CLG a question**.
3. Choose what it is about and, if it is about one of your children, choose them under **Who is it about?**.
4. Give it a short title, write your message and choose **Send to CLG**.
5. CLG replies in the chat. You get an email when there is a reply (the email does not include the message, so sign in to read it). A number next to **Help chat** shows chats with a new reply.
6. When your question is answered, choose **Close this chat**. Write in it again any time to reopen it.

Tip: If CLG asks you for a missing detail (such as your child's school or year level), the notice has a link to ask CLG about it. It opens the help chat with your child and the detail already filled in.

Tip: Only you and CLG's admins can read your chats. Other parents, your child's tutor and your other children cannot see them. Do not use the help chat for child safety worries: use **Child safety** instead.

### Give feedback
1. Choose **Feedback** at the top of any page.
2. Choose what it is about (the app, CLG's service, or people at CLG), and whether it is praise, an idea or a worry.
3. Write your feedback and choose **Send feedback**. You can see your past feedback on the same page.

### Report something not working in the app
1. Choose **Report app issue** at the top of any page (on a phone, tap **Menu** at the top right first).
2. Say what went wrong and what you were trying to do. Add screenshots if you can.
3. Send it. **Your reports** shows where each report is up to.

### Your privacy
1. Choose **Your privacy** at the top of any page.
2. Under **Download your information**, tick the parts you want (for example session summaries, work and reports you uploaded, documents tutors uploaded, feedback you gave, or the study plan) and who they are about (you and each child). Choose **Download (.zip file)**. Open **your-information.html** in the download to read or print it; any documents are in the **files** folder. Keep it somewhere safe.
3. Use **Ask CLG about your information** to see, fix or delete one piece of information, withdraw consent, or make a complaint. CLG replies within 28 days.
4. Under **Take a break**, pause your family's tutoring with no time limit: cancel any booked sessions first, then choose **Take a break**. Your tutor matches end and nothing is charged. Choose **Come back** whenever you are ready, and CLG will help you find a tutor and times again.
5. Under **Delete your information**, download a copy first, then tick your login and/or a child's records and choose **Send my request to CLG**. CLG checks it first, and any other parent or carer of the child is told and can choose **I do not agree**. Once approved, you have 14 days to choose **Cancel this request**. Sessions you paid for in advance and not yet held are refunded; credits are not. CLG keeps only what the law requires, such as invoices and child safety records.
6. If something is due to be deleted because it has not been used, CLG emails you 30 days and 7 days before. Choose **Keep my account** in the email, or on **Your privacy**, to keep it.
7. Under **Emails from CLG**, choose whether you get CLG news and offers (off unless you turn it on).
8. Under **Quoting what you write**, choose whether CLG may use short quotes from what you write in its advertising, without your name or anything that could identify you or your child (off unless you turn it on).

### Turn on two-step login (recommended)
Two-step login adds a second check when you sign in: after your password, you enter a 6-digit code from an app on your phone. Someone who learns your password still cannot get into your account or your children's information. It is optional for families, and we recommend it.
1. Put an authenticator app on your phone, such as Microsoft Authenticator or Google Authenticator.
2. Choose **Your privacy** at the top of any page, then **Turn on two-step login** under **Two-step login**.
3. Choose **Set up two-step login**, scan the code with your app, enter the 6-digit code it shows, and choose **Turn on two-step login**.
4. From then on, after your password the app asks for the newest 6-digit code from your app.
5. To stop using it, choose **Turn off two-step login** on your **Your privacy** page.

Tip: If you lose your phone, contact CLG. We will check it is you, then turn two-step login off so you can sign in and set it up again.

Tip: When you choose a new password, the app signs your account out on every other phone and computer, and your private calendar link stops working. Make a new calendar link from **Weekly calendar** if you use one.

### Learn with CLG yourself
At the bottom of your dashboard, choose **Add a student profile**. You keep the same login and get a Student tab. You need to be 16 or over.
`, // End of the guide's text.
}; // End of the parent guide.
