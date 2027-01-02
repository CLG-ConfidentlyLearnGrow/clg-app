// Summary: the app guides for CLG's admin staff, one for each admin level:
// Owner (everything), Operations (day-to-day running), Support (families
// and bookings) and Finance (invoices and pay). Each guide only covers what
// that level can see and do, so nobody is shown steps for screens they
// can't open. Shared parts (such as Sessions or your own pay) are written
// once below and put into each guide that needs them.
//
// The text is the guide itself, in the simple layout read by parseGuide in
// ./index.ts ("##" a part, "###" a task, "1." a step, "-" a bullet point,
// "Tip:" a tip; **stars** mark the exact names of buttons and menu items).
// Update this text whenever an admin feature changes.
//
import type { AdminLevel } from "@/lib/auth"; // The admin level type (for type checking only).
import type { GuideSource } from "./index"; // The shape of a guide's words (for type checking only).

// (Text inside the backticks below is guide text, not code, so its lines
// don't carry code comments.)

// Signing in with two-step login, and getting around (every admin level).
const START = `
## Getting started

### Join CLG from your invitation
1. Open the invitation email from CLG. The link works once, for 7 days, and only for your email.
2. Enter your first and last name and choose a password.
3. Set up two-step login (below).

### Set up and use two-step login
All admins need two-step login, because the app holds children's information.
1. Install an authenticator app on your phone (for example Microsoft Authenticator or Google Authenticator).
2. After you sign in the first time, choose **Set up two-step login**.
3. Scan the code with your authenticator app, enter the 6-digit code, and choose **Turn on two-step login**.
4. Each time you sign in, enter the 6-digit code from your authenticator app.

### Get around the admin dashboard
- Choose the **Admin** tab at the top. If you also tutor or have a **Family** profile, the other tabs take you to those dashboards.
- **Home** and the **Admin** tab open your **Overview** (first in the side menu). See **See what needs you on the Overview** below.
- The side menu shows only what your admin level can use. A number next to an item means something is waiting there. A menu item with smaller items under it (for example **Sessions**) has an arrow at the end of its row. Click the arrow to open or close those smaller items from any page, without leaving the page you are on. When they are folded away, the number beside the menu item adds up all of theirs.
- **Home**, **Child safety** (in red), **Help chat**, **Feedback**, **Your privacy** and **Report app issue** are at the top of every page. On a phone, **Child safety** stays in the top bar and the rest are under the **Menu** button (top right), along with your name and **Sign out**.
- When you open something from a list (a report, an application, a training module, a handbook page, a material, a student's progress, or a student in Matching on a phone), a **Back** button at the top (and at the bottom of long pages) takes you back to the list.
- **App guide** in the side menu opens this guide. If you help families and tutors, their guides are listed under **Other guides you can open** at the bottom, so you can talk them through the app.

### Look around the example Family, Student and Tutor profiles
The owner, Operations admins and the Deputy Child Safety Officer have extra tabs at the top marked **(example)**: **Family (example)** and **Student (example)** for all of them, and **Tutor (example)** for Operations admins and the Deputy Child Safety Officer. With your own **Admin** tab, that is all four kinds of profile. They show what families, students and tutors see, filled with a made-up family (Mia and Leo Example). Use them to talk someone through their profile, or to check the wording.
1. Choose an **(example)** tab at the top.
2. Use its side menu and links as a family, student or tutor would. Every page is made up: nobody in it is a real person.
3. Buttons do not save anything. Choosing one only shows **Example only: nothing was saved**. To test anything that saves (booking, ticking a step, paying), use a test profile instead.

Tip: The Deputy Child Safety Officer is whoever is chosen under **Child safety**, **Who receives concerns**. If that changes, the example tabs move to the new deputy.

### See what needs you on the Overview
Your admin dashboard opens on **Overview**. It only shows what your admin level can open:
- Quick-look boxes. Owner, Operations and Support see **Sessions today**, **Next 7 days** and **Waiting for a tutor**. Owner, Operations and Finance see **Families on hold** and **Invoices to approve** (Finance also sees **Pay to approve**). Owner and Operations see **Checks to renew**. Tap a box to open that page.
- **Needs your attention**: one line for each side-menu item with something waiting (for example children to check, check-ins to follow up, help chats waiting for CLG, or new reports). Child safety concerns and flagged words show first, in red, for the Child Safety Officer and Deputy. When nothing is waiting, it says **All caught up**.
- **Tutor checks to renew** (Owner and Operations): tutors whose checks have expired or expire within 60 days, soonest first, with a link to **Tutors and checks**.

### Get a refresher on the page you are on
Every page has a **Show me how** button next to its heading. Choose it to see the App guide steps for that page, without leaving it. From there you can also choose **Open the whole App guide**, or **Take the app tour again**.

### Take the app tour again
The first time you open the admin dashboard, a short **app tour** shows the parts your admin level uses and why each one matters. To take it again, choose **Show me how** next to any page heading, then **Take the app tour again**. You can also open **App guide** in the side menu and choose **Take the tour again** at the top. If you stopped part-way, the button says **Carry on the tour** and starts where you left off.

Tip: If you help families and tutors, the App guide for parents, students or tutors has **See their tour**, so you know what they were shown.

### Get pop-up notifications on your phone or computer
Pop-ups tell you straight away about help chat messages, session notices and (if you are the Child Safety Officer or deputy) child safety concerns sent to you, even when the app is closed or you have been signed out. They never show names or details. If you turn on your own quiet hours (**Sessions**, **Notices**, **Your quiet hours**), pop-ups wait until they end, but a concern marked as immediate danger still pops up straight away.
1. The first time you sign in on a phone or computer, a **Turn on notifications** box asks you. Choose **Turn on notifications**, then **Allow** when your phone or browser asks. If you chose **Not now**, and you have **Sessions**, choose **Notices** there and use the **Pop-up notifications** card.
2. When your browser asks, choose **Allow**.
3. Choose **Send me a test** to check it works.

Tip: If a family or tutor says pop-ups are not arriving: on an iPhone or iPad CLG must be added to the home screen first; if they said no before, they need to allow CLG in their phone or browser notification settings.
`;

// Sessions, as seen by front-desk admins (Owner, Operations, Support).
const SESSIONS = `
## Sessions and bookings

Open **Sessions** in the side menu. Its sections include **Overview**, **Bookings**, **Book a session**, **How long to book**, **Away dates**, **Requests**, **Blocks**, **Notices**, **Book again** and **Waitlist**. Times are Adelaide time.

### Tick off notices
1. In **Sessions**, choose **Notices**.
2. Under a notice, choose **Mark as seen** once you have read it, or **Mark as done** once you have dealt with it (for example, confirmed a library). Done notices move to the **Done** list at the bottom.
3. Ticked by mistake? Open **Done** and choose **Not done yet: put it back**. **Mark all as read** marks every notice as seen at once.

Tip: A notice about something that already has its own number in the side menu (a new tutoring enquiry or family profile, a library to confirm, award rates to load, a probation review, a suggested learning or a meeting request) still shows in **Notices**, but does not add to the **Sessions** number, so the same job is not counted twice.

### Book a session for a family
1. In **Sessions**, choose **Book a session**.
2. Choose who it is for, the subject, how long (1 hr minimum, in half-hour steps) and the first week. Narrow the days and times if you like.
3. Choose **Find times**. **Available times** shows only tutors who suit: checks in date for the student's state, teach the subject at the student's level, free then, and under their weekly hours. Libraries are offered when they are within the tutor's travel distance for that time and the family's travel distance (or you ticked them). **At home** times are offered when the learner's address is within a tutor's distance, the tutor ticked learners' homes for that time, and the session is 2 hr or longer.
4. Choose a time. If you did not pick the suggested one, say why (it helps improve the suggestions).
5. Add a note for the tutor and family if needed, and choose **Send to tutor and family**. They each have 3 days to approve, with a reminder after 2 days. It is confirmed once both say yes. If not, the offer closes for now: the tutor and family are told, you get a notice saying who did not answer, and the student is back in **Matching**.

Tip: A student needs their details, preferred times and **How long to book** filled in before times can be offered. The family's address and travel distance are under **Session places** (from **Matching**). Libraries need a map point to be matched by distance; libraries loaded from OpenStreetMap have one.

### Book a home or school session (special circumstances)
Home and school sessions are only arranged by CLG. Home sessions are booked for at least 2 hr at a time, because the tutor travels there.
1. Check with the family and the tutor first. For a home session, confirm the address and that the tutor can travel there. For a school session, confirm the room, the school's sign-in rules and who the tutor reports to.
2. In **Matching**, choose the student, then **Offer this tutor** (or use the recommended offer).
3. In **Time and place**, choose **Another time or place…**, then the day, start time and length, and choose **At the student's home** or **At the student's school** as the **Place**. For home, only 2 hr or longer can be chosen.
4. Put the address and any arrangements in **Note for the tutor and family**, give the reason, and choose **Send to tutor and family**. The app still checks the tutor's weekly maximum and other bookings.
5. For a single extra session, use **Sessions**, **Requests**, and choose **At home** or **At school** under **Where** (home sessions are 2 to 4 hr).

Tip: **Times to check** does not list home or school sessions for a missing location, because there is no place to check against. A missing sign-on or a different finish time is still listed.

### See session moves
Tutors move sessions with the family: the tutor chooses **Move** and offers new times within 7 days, and the family picks one. Families do not move sessions: asking for another time gives up the booked time, so they cancel and pick up to three of the tutor's free times (Carla, 27 Dec 2026). Moves need more than 24 hr notice, and each session can be moved once. Offers stay open 48 hr (or until 24 hr before the session), with reminders every 6 hr; if nobody answers, the session stays where it is. CLG staff cannot move a session for someone (cancel it with make-up times instead). **Session moves** on the **Overview** lists every move in the last 30 days, with who asked and where it is up to.

### Cancel a session for someone
1. In **Sessions**, choose **Overview**, find the session and choose **Cancel**.
2. Choose a reason and who asked (the family, the tutor or CLG).
3. Offer up to three other times within 7 days after the session. When CLG offers the times, one side picks and the other confirms before it is booked. For a family or CLG cancel, times must be in the tutor's availability and be accepted by 2 hr before the session, or it becomes a late cancellation. Under 2 hr before, it cannot be moved: the family pays in full and the tutor is paid in full for set work.
4. Choose **Cancel this session**.

### Stop a booking
1. In **Sessions**, choose **Bookings**, find the booking and choose **Stop booking**.
2. Add a reason and who asked, then choose **Stop booking and cancel future sessions**.

### Change the tutor on booked sessions
1. In **Sessions**, choose **Bookings**, then **Change tutor on booked sessions**.
2. Search for the student or tutor and choose **Choose** next to the booking.
3. Choose the date to change from, and a new day and start time if they change too. Choose **Update the list**.
4. Choose the new tutor and the reason (only matching admins see it), then send.
5. The new tutor and the family both confirm before anything moves. **Waiting for confirmation** shows where each change is up to.

Tip: If a change is still waiting 24 hr before a session in it, the app cancels that session as a CLG cancel (the family gets full credit, and the tutor gets no pay for it). You get a **Session cancelled: change still waiting** notice. The new tutor and the family are asked to confirm the change, offer other times, or keep it cancelled. If everyone confirms while the session is still more than 2 hr away, it comes back with the new tutor. Times a family offers show under **Requests**. The 24 hr can be changed if needed (ask whoever looks after the app).

Tip: If a session in the change is less than 2 hr away when the change is sent, it stays booked. If someone then records a no-show, it is not saved as a no-show (tutor contract clause 3.4). The session is closed as cancelled by CLG, the family gets full credit, and the tutor gets no no-show pay. You get a **Session to rebook: change not approved in time** notice: follow up and rebook it.

### Help with requests for extra or one-off sessions
1. In **Sessions**, choose **Requests**. Families' requests are listed oldest first.
2. Times the family picked from the tutor's free times show under the note, each with online or in person and the length. Families see only the tutor's free times (from the tutor's hours, away dates, booked sessions, public holidays and weekly maximum), never why a tutor is busy. Travel between home sessions is not checked, so check it before offering an in-person time.
3. To offer a time, choose the tutor, date, start, length and place, add a note for the family, and choose **Offer this time**. The family approves it.
4. If it cannot be arranged, choose **Could not arrange it** and say why.

### Follow up a new significant date from a family
When a parent or student adds a test, exam or assignment due date on a student's roadmap, you get a notice: **New significant date from a family**. Check the student's tutor knows about it, and whether an extra session before that day would help. Dates added by tutors or admins do not send a notice.

### Follow up a block
When a family blocks a tutor, or a tutor blocks a student, it shows in **Sessions**, **Blocks**. The other person is not told. Contact the person who made the block, then record what happened and choose **Save follow-up**.

### Look after the waitlist
1. In **Sessions**, choose **Waitlist**. Everyone waiting is listed, oldest first, with how many times would now suit.
2. Check in with each family every week. **Check in due** shows on a place when 7 days have passed since the last check-in (or since they joined), and the **Waitlist** tab shows how many are due. After you contact the family, choose **Checked in** to start the next 7 days.
3. Booking that subject takes the student off the waitlist.

### Add away dates for a student or tutor
In **Sessions**, choose **Away dates**, choose who will be away and the dates, and choose **Save away dates**. A student's booked sessions on those days are cancelled. A tutor's are not: see below.

### Sort out sessions when a tutor is away
A tutor's away dates do not cancel sessions on their own. A tutor chooses full time off, or time off while still tutoring online (in their usual online times, or in different times they enter). Two hours after a tutor adds away dates, you get a **Tutor away** notice listing the booked sessions on those days that need sorting out, and a number shows on **Away dates**. Online sessions in the tutor's online times stay booked and are not listed. If the tutor is still tutoring online, each family with an in-person session at a time the tutor can do online is asked first whether they would like it online with the same tutor. Those sessions are not listed while the family decides. You get a notice with each answer: moved online, or cancelled with full credit (with any different time the family asked for under **Requests**). A family that does not answer by 24 hr before the session has it cancelled with full credit, and you are told so you can follow up.
1. In **Sessions**, choose **Away dates**. **Sessions during tutor away dates** lists each one, with the tutor's online times (if they are still tutoring online) and any times the tutor can offer instead. The **Away dates** list shows each tutor's entry as **Full time off** or **Still tutoring online**.
2. Contact the family and offer another time or another tutor, or, if the tutor is still tutoring online, an online session in their online times. Changing the session to another time or tutor takes it off the list.
3. If nothing suits, choose **Cancel session**. The family gets full credit and is told, with the tutor's other times and how to ask for another time or tutor.

### Book again answers
About 3 weeks before each student's book-till date (or the booking's last date, if that comes first), families are asked whether they want to keep going. They choose a new book-till date and answer the school holiday and public holiday questions again. If they choose the same again, the tutor is asked to confirm. See their answers in **Sessions**, **Book again**, and arrange any changes they asked for.
`;

// Tutoring enquiries from the public form, and families: setting up, linking parents, logins (front-desk admins).
const FAMILIES = `
## Tutoring enquiries

People who are interested in tutoring fill in the short public form **app.clgtutoring.com/interest** (the **Register tutoring interest** button on the CLG home page). They do not need an account. It replaces the old Typeform enquiry form. Adverts can add **?from=** and a short tag to the link (for example **app.clgtutoring.com/interest?from=facebook**), and the enquiry then shows where they came from. The other two public links are **app.clgtutoring.com/signup** (create a profile) and **app.clgtutoring.com/jobs** (apply for a job).

### Follow up a new enquiry
1. Open **Tutoring enquiries** in the side menu. A number shows how many are new. The owner and Operations admins also get a **New tutoring enquiry** notice.
2. Choose **Open** to see the contact details, each learner's first name, year level, subjects and educational goal, what they are interested in, and how they heard about CLG (with the name of anyone who referred them). Tap the email or phone number to get in touch.
3. After you contact them, set the status to **Contacted** and choose **Save status**.
4. Under **Learner notes**, add anything worth keeping, such as goals they mentioned or what works for the learner. Choose **Admins only**, or **Tutors and admins** so the learner's tutor sees it once they are matched, then choose **Add note**. Families do not see these notes in the app.
5. When the family creates their profile with the same email and confirms it, the enquiry connects to it by itself. The status changes to **Has a profile**, followed by where each learner is up to in Matching (for example **Needs a tutor**, **Waitlist** or **Matched, sessions running**). Each learner connects to the child with the same first name, and their notes move onto that child's progress page, so nothing is written twice.
6. If they decide not to go ahead, or stop replying, set it to **Closed**.

### Connect an enquiry to a profile by hand
If the family used a different email for their profile, or already had a profile before they sent the form, open the enquiry and type their profile's email under **Their profile**, then choose **Connect profile**. If a learner did not connect (for example the child's name is spelled differently), choose the right child in the list for that learner and choose **Save**. If the app connected the wrong profile, choose **Disconnect profile**: the notes go back onto the enquiry and the app will not connect it again by itself.

### Follow up a new profile made without an enquiry
When a family or learner creates a profile without sending the interest form first, they show in the same **Tutoring enquiries** list as **Profile, no form**, and the owner and Operations admins get a **New family profile** notice. Open it to see their email, phone and learners, contact them, then set the status to **Contacted** and choose **Save status**. You can add learner notes there too. Every new family or learner also gets a **Welcome to CLG Tutoring** email 5 minutes after they confirm their email.

Tip: Only email CLG news and offers to people whose enquiry says **News and offers: Yes**. Enquiries are deleted 12 months after they were last saved. Learner notes that moved onto a profile stay with the learner's record.

## Families

Open **Families** in the side menu.

### Set up a family for them
Use this during a phone call, or when a family would rather CLG fills it in.
1. In **Families**, open **Set up a family**.
2. Choose who the account is for (a family, or a student with their own login), then enter their full name and email, and the child's details. Add one child at a time, using the same parent email for each child.
3. Choose **Set up and add child** (or **Set up student**).
4. The family gets an email link to choose a password, and sees **Please finish (name)'s details** for anything still missing.

### Link another parent or guardian
1. In **Families**, open **Link another parent or guardian**.
2. Choose the student, and enter the parent's email, their full name (if they are new to CLG) and their relationship to the student.
3. Save. Both parents see the same profile.

Tip: **Parents of each student** shows who can see each student. Use **Remove this link** to undo a link made by mistake.

### Sort out possible double-ups
**Possible double-ups** lists students with the same name and date of birth, usually because a second parent added a child CLG already has. The parent's link waits until you decide.
1. Check with the family if you are not sure.
2. Choose **Same child: merge**, **Same child: keep the newer one**, or **Different children**.

### Change a student's details (Owner and Operations)
Use this when checking a new family, or when a family asks CLG to correct something.
1. In **Families**, open **Change a student's details**.
2. Choose the student and choose **Open**. (From **Matching**, **Fill in** next to a missing year level or school opens this for that student.)
3. Correct the year level, school, subjects and levels, goals, other information or learning needs, and choose **Save changes**.

Tip: Preferred days and times, places and study dates are on the **Schedule** page, under the student's places.

### Approve places in the Student Success Program (Owner and Operations)
Families ask about the program from their dashboard (a tick box under each child). Places are limited. The $500 deposit secures a place, and the program only switches on once everything is paid.
1. In **Families**, open **Student Success Program**. The title shows how many places are used and left. It lists **Requests waiting**, places **Waiting for the deposit** (with the time the place is forfeited if it is not paid), places with the **Deposit paid, paying the rest**, and students **In the program**.
2. Choose a student's name. This opens **Change a student's details** at the **Student Success Program** part.
3. To offer a place, enter the **Program total** in dollars (the deposit is included in it), choose the **Payment plan** (**Pay in full**, **Monthly** or **Weekly**) and the **Finish payment date**, then fill in the sessions planned, **Book sessions until**, whether sessions go ahead in school holidays and on public holidays, and any note for CLG (these are optional). Choose **Approve the place and make the program invoices**. The family must have billing set up (a bill payer) first. You can also approve a student who has not asked in the app, for example after a phone call.
4. The app makes the invoices straight away and shows you a summary. Payment 1 is the $500 deposit. The rest is one payment on the finish date (Pay in full), or equal payments one month or one week apart until the finish date, each with a plan fee ($10 monthly, $5 weekly). The place now counts as used, and the family gets a notice and an email.
5. To say no, add a reason for the family (optional) and choose **Decline the request**.

How payments work:
- Every payment is taken automatically from the family's saved card or bank account on its due date (the family can also choose **Pay now** in **Billing**).
- The deposit must be paid within 72 hours. At 48 hours the person who pays is reminded that the place will be forfeited. If it is still not paid at 72 hours, the place is forfeited, the invoices are cancelled, and you get a notice.
- Once the deposit is paid, the place is secured and the family is told.
- The person who pays is reminded 24 hours before each later payment.
- If a payment is missed, they are warned straight away and again 2 days before the place is forfeited. The place is forfeited the set number of days after the missed due date (7 to start) unless it is paid or a payment agreement is recorded.
- For a family paying weekly: if sessions are credited because the weekly invoice was not paid, two weeks in a row, the place is forfeited (unless a payment agreement is recorded).
- When a place is forfeited, the unpaid program invoices are cancelled, the student goes back to **Requests waiting** (with the reason shown), the family is told, and you get a notice saying the place is open, why, and which family it was for.
- Once every program invoice is paid, the student is in the program and the family is told.

Being in the program gives the student a study plan, includes each term review at no charge (the tutor's draft is made straight away and the family is told it is included), shows a **Student Success Program** label in **Matching**, and puts them at the top of the Matching queue and of **Fill a tutor's times**. The book-until date is also saved as the student's **How long to book**, so it must be within a year.

- **Change the details** of a place: change them and choose **Save program details**.
- **Payment agreement** (place still being paid for): if the family agrees a payment plan with CLG, enter the date it runs until and what was agreed, then choose **Save payment agreement**. The place is not forfeited before that date. Leave the date empty to end it.
- **Withdraw the place** (deposit not paid yet): give a reason for the family. The place is freed and the program invoices are cancelled. If they are already in Xero, void them there too. If the deposit invoice is cancelled in Xero, the place is freed and the request goes back to **Requests waiting**.
- **Remove from the program** (deposit paid): the place is freed, unpaid program invoices are cancelled (void them in Xero too), the program study plan ends today, term reviews are offered as usual again, and booked sessions stay booked. Any refund follows CLG's terms and is done in **Billing**.
- **Places and missed payments**: at the bottom of the card, set the number of places and the days after a missed payment before the place is forfeited (7 to start), then choose **Save places**. The deposit and plan fee amounts are the **Student Success Program deposit**, **Monthly payment plan fee** and **Weekly payment plan fee** prices in **Billing**, **Prices and settings** (Owner and Finance).

Unpaid program invoices never put the family's sessions on hold. A missed program payment leads to forfeiting the place instead.

### Give a student their own login
1. In **Families**, open **Give a student their own login** (students 16 and over).
2. Choose the student and enter their own email, then send. They keep their details, history and tutor, and their parent can still see everything.

### Send a new login link
If a family's or student's link ran out before they used it, open **Send a new login link**, enter their email and send.

### See which families are paused
**Families paused for an overdue bill** lists families whose sessions are on hold until they pay. Do not discuss the bill with the tutor: tutors are only told sessions are on hold.

While a family is on hold, the people who pay get a notice 48 hr before each session. If the payment is not made, or the pause lifted with a payment plan, by 24 hr before the session (or within 2 hr of the notice, if the hold started later), the app cancels that session with no charge and tells the family and tutor (the tutor is not told why). The tutor gets no pay for it, because they had more than 2 hr notice. You get a **Session cancelled for no payment** notice: set up a meeting between Carla and the person who pays, to talk about whether anything needs to change, how to support them, and how to stop it happening again.
`;

// Matching students with tutors (front-desk admins).
const MATCHING = `
## Matching

Open **Matching** in the side menu.

### Find a tutor for a student
1. In **Matching**, choose a tab along the top: **Needs a tutor**, **Waiting for tutor**, **Waiting for family**, **Waitlist**, **Assigned, no time** or **Active**. Each tab shows how many are in it. Search or filter by year level and state if needed. Students in the Student Success Program are at the top, with a violet **Student Success Program** label, because they have paid for the program in full. Everyone else follows, longest waiting first.
2. **Waitlist** means no suitable tutor is available yet. It is not the first weeks with a new tutor (those students are in **Active**).
3. Choose a student. An amber dot beside a name means a detail is missing.
4. **Ready to offer** (or **details missing**) at the top lists year level, school, session places and how long to book. For anything missing, choose **Fill in**, or choose **Ask the family**. The family gets an app notice and an email with a link to fill it in, and a pointer to the help chat if they have questions. You can ask once a day for each detail, and the list shows when you last asked.
5. A summary line shows the year, school, working level, places and preferred times. Choose **More details** for goal, learning needs, tutor preferences, siblings and past tutors.
6. **Recommended offer** shows the best fit tutor with the offer ready: teaches the subject at the student's working level, then a sibling's tutor, then spare hours, then a place and time that suit. Pay rates are not shown. A tutor is never offered for their own child or anyone in their own family.
7. Check the time and place, and send it to the tutor and family to approve. To choose someone else, open **Other tutors who suit** and choose **Offer this tutor**.
8. Choose **Next student** to keep going.

### Fill a tutor's free times
1. In **Matching**, choose **Fill a tutor's times** at the top.
2. Choose the tutor and choose **Show students**. The line under it shows how many hours a week they already have booked, and their weekly maximum if one is set.
3. The list shows every student still waiting for a tutor (**Needs a tutor** or **Waitlist**) who fits one of that tutor's free times: Student Success Program students first, then longest waiting first. Each row shows the subject, how long they have waited, how many times suit and the best time and place. **Teaches a sibling** and **Over their weekly maximum** are shown when they apply.
4. Choose **Make an offer** to open the student in Matching and send the offer as usual.

The same rules apply as when you start from the student: the tutor teaches the subject at the student's level, their checks are current, neither has blocked the other, and a time suits both. A student with no year level yet is not listed, so fill it in first.

### Set when a student started waiting
If a student was on CLG's waitlist before they were added to the app, open them in **Needs a tutor** or **Waitlist**, open **Waiting since**, choose the day they first asked, and choose **Save date**. Leave it empty and save to go back to the day they were added.

### Reports
Choose **Reports** at the top of Matching to see:
- **Response times**: the average time families and each tutor take to answer an offer, and how many offers ran out with no answer (last 180 days).
- **Gaps**: subjects and levels students are waiting for where no tutor with current checks teaches them. It shows who to recruit next.
- **Why suggestions were changed** (Owner and Operations admins).

### See the travel map
1. In the side menu, choose **Travel map** (Owner and Operations admins).
2. The map shows CLG's approved libraries (charcoal dots), each tutor's travel areas (solid bronze circles) and each family's travel area (dashed green circles). Circles are straight-line distances.
3. Click a circle to see who it is, the distance, and (for tutors) the weekly times that use it. Street addresses are not shown on the map.
4. Use the tick boxes to show or hide libraries, tutor areas or family areas. Choose one tutor in the **Tutor** list to zoom to their areas.

### See the list of libraries
1. In **Sessions**, choose **Libraries** (Owner and Operations admins).
2. Type a name, suburb or address in the search box and choose **Search**. Choose **Clear search** to see them all again.
3. Use the buttons at the top of the list: **Active (ready for sessions)** shows libraries that are shown, confirmed and have opening hours, so sessions can be offered there. **★ Asked for, to confirm** shows libraries a tutor, family or student has asked for that are not confirmed yet (they also have a ★ in the list). **To confirm or add hours** shows libraries still needing a look. **Hidden** shows libraries you have hidden. **All** shows every library. Each button shows how many are in it.
4. To make a library active, add its opening hours under **Add opening hours**, then confirm it.

### Libraries on public holidays
Every library is set as closed on public holidays, so no session is held at a library on one. A weekly booking simply has no session that week, and the family can ask for a one-off at another time.
1. If a library does open on public holidays, choose **Set as open on public holidays** under it in **Sessions**, **Libraries**.
2. To change it back, choose **Set as closed on public holidays**.
`;

// What every admin has for themselves: training, handbook, staff directory, pay.
const YOUR_OWN = `
## Your own training, handbook and pay

### Do your training
1. In the side menu, choose **Training**. **To do now** lists your compulsory and due modules.
2. Open a module, read the lessons, then do the quiz (100% needed, unlimited tries). To stop part way, choose **Done, save my place** under a lesson or **Save my answers and finish later** in the quiz. Compulsory and assigned modules are paid for the time you really spend on them. The page shows **Time recorded so far**, which pauses when you leave the page or do nothing for 5 minutes. When you finish, **Check your time** lets you change the minutes with a reason, once, by the end of that day. Other training is only paid if it was approved first.
3. Download your certificate when you finish.

### Use the handbook
Choose **Handbooks** in the side menu, and search for a word. **Something has happened** is pinned at the top in red.

### Keep and share learnings
1. Choose **Learnings** in the side menu. Under **My learnings**, write a **Short title** and **What was learned**, then choose **Save learning**. Only you see it until you open it and choose **Suggest for the team**.
2. Owner and Operations: a number next to **Learnings** shows suggestions waiting. Under **Suggested for the team**, change the words so they work for everyone and choose **Add to team learnings**, or write a note and choose **Decline for now**. The person is told either way.
3. Owner and Operations: under **Team learnings**, open **Change or remove** to update one, or choose **Add a team learning** to add one directly.

### Find a colleague
Choose **Staff directory** (from Admin or Billing) to search staff by name, email, job title or subject.

### Sign your own contract
When CLG sends you a contract, a card on your dashboard and **My contract** in the side menu take you to it. Read it, tick both boxes, type your full name and choose **Sign and accept**. Then open each document listed, tick that you have read it, type your name and acknowledge it. When a policy gets a new version, **My contract** shows a number: open your contract, read the new version and tick it again.

### Tell CLG about work outside CLG
Tell CLG about any educational support or administrative role you do outside CLG, paid or unpaid, before you start, and again if it changes or ends. In **My contract**, under **Work outside CLG**, open **Tell CLG about a role outside CLG**, fill it in and choose **Tell CLG**. To change it or say it has ended, open **Change or end this**. Only you and CLG's owner see these.

### Send your end-of-day update
Each day you do admin work for CLG, send a short update in dot points.
1. In the side menu, choose **End-of-day updates**.
2. Check the day, then write one dot point per line under **What I did**, **What went well** and **What did not go well** (include anything you need help with).
3. Choose **Send update**. To correct it, choose the same day again, change it and choose **Send corrected update** (up to 7 days later).

Tip: If you logged office hours on a day but did not send an update, the menu shows a number and the page lists the day. Choose the day to write it.

### Read end-of-day updates (Owner)
In **End-of-day updates**, **Updates from admin staff** shows the last 30 days, newest first. New ones are counted on the menu. Choose **Mark these as read** once you have read them. A corrected update shows as new again.

### Log your office hours
1. In the side menu, choose **My Pay**.
2. Under **Log hours**, choose **What kind of work?** (**Office admin** for office work), then the day and hours. Write **What you did** and **What you finished or achieved**. Log each pay week by the day after it ends.
3. **Last 8 weeks** shows your hours and pay.

### Check your decision steps
1. In the side menu, choose **Decision steps**. **My decision steps** has one line for each kind of problem: your step, your goal, and when it last moved. Open **What each step means** for the five steps.
2. At Step 4, open **Record a decision** under **My decisions log**. Write **The problem**, the **Options you considered** (at least three) and **The one you chose, and why**, then choose **Record decision**.
3. Owner and Operations: under **Open a record**, choose a person (Operations see tutors only). Write a note under **Notes on this record** and choose **Add note**. They can read notes on their own record.
4. Owner: on someone's record, open **Move this step** under a line, choose the **New step**, add a short note and choose **Save step**. They get an app notice. **Kinds of problem** (at the bottom) changes the lines and their starting steps.
`;

// Child safety: raising a concern (everyone) and handling one (officer and deputy).
const SAFETY = `
## Child safety

### Raise a concern
1. If a child is in danger now, call 000.
2. Choose **Child safety** (in red, top of every page). Report to the child protection line for the child's state, then tell CLG with the form.
3. In the form, answer **Is this about someone who works for CLG?** (Yes or No). If Yes, type a name in the search box and tick each person it is about (up to five).
4. Under **Which child is it about?**, type a name to search and choose the child. If they are not listed, choose **Someone not listed**, then give their name and state.
5. Concerns are confidential. If a concern is about someone at CLG, they never see it.
6. **Policies and the law** on that page opens the CLG Child Safe Policy and the CLG Staff Code of Conduct as PDFs.

### If you are the Child Safety Officer or deputy
The **Child safety** button shows a number when something is waiting for you.
1. Choose **Child safety**, then **Open concerns sent to you**.
2. For each concern, read it, add follow-up notes with **Add note**, and set where it is up to.
3. If it names a tutor, you can take quiet steps while it is looked into: **Stop new students** (they keep their current students), or end a match so the child is marked **Urgent: needs a new tutor**. Lift a step later with a reason.
4. If needed, choose **Pass it on** or **Share it**, with a reason.
5. Choose **Flagged words** to review writing the app has flagged. A match is only a prompt to look: read it in context, choose what you decided, add a note, and choose **Save decision**. Nobody is told about a flag.

Tip: Keep concerns confidential. Do not copy details into emails, Teams or other parts of the app.
`;

// Help: feedback and app issues (every admin level).
const HELP = `
## Help

### Answer help chats (the help desk)
Families, students, tutors and staff ask CLG questions in the **Help chat**. Owner, Operations and Support admins answer general chats. Owner, Operations and Finance admins answer **Billing and payments** and **My Pay (CLG staff)** chats.
1. Choose **Help chats** in the side menu. The number shows chats waiting for CLG.
2. **Waiting for CLG** lists the longest waiting first. Open a chat by its title.
3. Write your reply and choose **Send**. It is sent as CLG, and they get an email saying there is a reply (never the message itself; if they have turned on quiet hours, the email waits until their quiet hours end).
4. The first admin to reply looks after the chat. To hand it over, choose someone under **Looked after by** and choose **Save**. You can also mark it **Closed** there.

### Start a chat with a family or person
1. In **Help chats**, choose **Start a chat with a family or person**.
2. To ask a family, choose the student and **Choose**. Tick who should be in the chat: parents start ticked; the student (if they have their own login) and their tutors do not. Only tick the people who should see it.
3. Owner and Operations admins can instead pick a tutor or staff member.
4. Choose the topic, write a short title and message, and choose **Start the chat**.

### Keep a chat past 2 years (Owner and Operations)
Chats are deleted 2 years after their last message. Chats with writing flagged by the child safety check (not closed as "No concern") are kept by themselves.
1. Open the chat. Under **For CLG**, find **Keep this chat past 2 years?**.
2. Choose **Testimonial**, **Practice scenario for staff training** or **Tracking a concern**, and choose **Save**.
3. A testimonial is only allowed when everyone who wrote in the chat is 18 or over and has turned on **Quoting what you write** on their Your privacy page. Never show a name or anything that could identify them or their child.

Tip: Billing details should only go to the person who pays. Messages are checked for child safety words like other writing in the app.

### Book a meeting with Carla
1. Choose **Meet with Carla** in the side menu.
2. Fill in **About**, **Context** and **Goal**, so Carla can prepare. Choose **How urgent?**, **How long?** and **How to meet?**. If you are not sure whether it is urgent, choose urgent.
3. Suggest 2 or 3 times you can do (Adelaide time) and choose **Send to Carla**. Carla replies within 1 business day, and straight away when it is urgent.
4. Carla confirms one of your times, offers a different time (choose **Accept this time** or cancel), or answers without a meeting. You get an app notice each time. A quick question may be better in Help chat.

### Answer meeting requests (Owner)
1. Choose **Meeting requests** in the side menu. The number shows requests waiting, and urgent ones are listed first.
2. Under **Choose a time**, pick one of their times and choose **Confirm or offer this time**. To offer another time, choose **A different time**, type it, and they are asked to accept it.
3. When a short answer is enough, open **Answer without a meeting, or cancel** and write your answer.
4. **Coming up** lists confirmed meetings. Choose **Mark as held** afterwards, or open **Change the time or cancel**.

### Give feedback or report an app issue
- **Feedback** (top of the page, or under **Menu** on a phone): praise, ideas or worries.
- **Report app issue**: something in the app is not working. Add a screenshot if you can.

### When a family loses their two-step login app (Owner)
Families and students can turn on two-step login from their **Your privacy** page. If they lose their phone, they cannot sign in until it is turned off.
1. Check it is really them: call them on the phone number CLG already holds (never a number given in the request) and ask something only they would know.
2. In Supabase, open **Authentication**, then **Users**, find their email, and remove their authenticator app under **Multi-Factor Authentication**.
3. Tell them they can now sign in with their password and set two-step login up again from **Your privacy**.

Tip: Never turn two-step login off because of an email or chat message alone. Someone trying to get into the account may send one.

### Your privacy and name
Choose **Your privacy** to download your information or ask CLG about it. Tap your name under **Signed in as** to change it (on a phone, tap **Menu** at the top right first).
`;

// Staff employment contracts: sending, following and the Xero invite (Owner,
// Operations and Finance; split out 18 Nov 2026 so the Finance guide has it too).
const CONTRACTS = `
## Employment contracts

Open **Contracts** in the side menu. Staff read and sign their contract in the app, then acknowledge the Fair Work Information Statement, the Casual Employment Information Statement (casual staff only), the Child Safe Policy and the Staff Code of Conduct.

### Send a contract
1. Under **Send a contract**, choose the **Contract**, the **Staff member** and the **Employment type**.
2. Fill in each box under **Details to fill in** (for example the start date, award levels and rates). Their name, email, employment type and the date fill in by themselves. Leave an optional box empty to show "Not applicable".
3. Choose **Send contract**. They are emailed a link, and a card on their dashboard asks them to sign.
4. If a mistake is spotted before they sign, open the contract and use **Withdraw this contract**, then send a corrected one. Sending a new contract to the same person also replaces one still waiting.

### Follow a contract
1. **Waiting on staff** lists contracts not yet signed or not yet finished. Choose **Open** to see where it is up to.
2. The contract page shows the exact wording sent, when and how they signed, each document they acknowledged (and which version), and any pay sent to Xero since (accepting pay is also acceptance of the contract).
3. **New policy versions still to read** (at the top of **Contracts**) lists staff who have not yet read and ticked the newest version of a policy. Choose **Open contract** to check, and remind them if needed.

### Send the Xero self-setup invite
Once a contract is signed, the **Xero** column says **To do**, and the number next to **Contracts** counts these.
1. Open the contract and follow the steps under **Xero self-setup**: in Xero, choose Payroll, then Employees, then New employee, then **Invite to self-onboard**, using the name and email shown.
2. Choose **I have sent the Xero invite**.
3. When they finish the Xero form, approve it in Xero, then match them to Xero under **Billing**, **Staff pay**.

### Check work outside CLG (Owner)
Staff tell CLG about roles outside CLG on **My contract** (contract clause 6.7). You get a notice each time one is added, changed or ended.
1. In **Contracts**, open **Work outside CLG**. Reports not yet seen are at the top.
2. Read the role, add a private note if you want (for example any conflict to watch), and choose **Mark as seen**. A change from the staff member puts it back to **Not yet seen**.

Only the owner sees these reports.
`;

// Running CLG day to day: tutors, progress, curriculum, staff, records (Owner and Operations).
const RUNNING = `
## Tutors and checks

Open **Tutors and checks** in the side menu.

### Confirm a tutor's check
1. **Checks to confirm** lists checks tutors have sent, each with a copy of the certificate.
2. Open the copy and check it against the official record (for a Working with Children Check, the state's online check).
3. Choose **Confirm**. A tutor is only matched, and only sees sessions, while their checks are confirmed and in date.

### Record a check yourself
Under **Record a check**, choose the tutor and check, enter the number, dates and state, and save.

### See tutors' states, subjects and work state
**States each tutor is cleared for**, **What each tutor teaches** and **Tutor work state** show each tutor's details. Tutors add their own subjects in their dashboard. A tutor's work state sets their time zone, quiet hours, public holidays and penalty rates. It does not add a check: tutors need only the checks and training of the states and territories where their students live.

### When a tutor finishes with CLG
Use **Tutor finished with CLG** to end their matches. Then move their students to a new tutor with **Change tutor on booked sessions** in Sessions.

## Job applications

People apply for tutoring, admin work, or both on the public page **app.clgtutoring.com/apply**. The short job link **app.clgtutoring.com/jobs** (the **Apply for a job** button on the home page, and the link to use in job adverts) opens the same page. Applicants tick **Tutoring**, **Admin**, or both, answer the shared questions once, and then each chosen role's own questions. Open **Job applications** in the side menu. A number shows how many are new, and the **Role** column shows what each person applied for.

### Review an application
1. Choose **Open** next to an application to see every answer, the referees and the CV. Tutoring answers and admin answers each have their own heading.
2. Set the status to **Shortlisted** if you would like to interview them, and choose **Save screening record**.
3. With the interview invitation, send them the Child Safe Policy and Code of Conduct to read first.
4. In the interview, ask every question on the **Interview score sheet**, in order. Give each answer a score from 1 to 4 and a short note, then choose **Save scores**. Questions marked **Child safety** matter most: a score of 1 on any of them means the person cannot be approved. Tutors also teach a 10-minute sample lesson, which is scored on the sheet.
5. Phone or video call each referee using **Referee questions** (choose **Show**). Record each **Referee checked on** date and what was said, then choose **Save screening record**.
6. **Working with children checks** lists each state's check they said they have or are applying for (each state's check has its own name, for example the Queensland blue card). Tutors and admin staff both need one for each state whose children they work with or can see the records of. Verify each one they hold with that state's screening unit and record **Working with children check verified on**.

People who live outside Australia choose **Outside Australia** and give their country, and may apply before they have a working with children check. They still need the right to work in Australia to be approved, and a verified check before they work with students. In South Australia, someone overseas can only apply for the check once they name an Australian employer, so only tell them to name CLG once you have decided to offer them a role.

Tip: Set the status to **Withdrawn** if they pull out or stop replying. It is deleted 12 months later.

### Approve an application
1. Record the interview date, the scores and both referee checks first. **Approve and send invite** will not work without them, or if any child safety question scored 1.
2. For an admin application, choose the **Admin level** (Operations, Support or Finance). Only the owner can invite an admin.
3. Choose **Approve and send invite**. They get the usual invite link for each role they applied for (works once, for 7 days).
4. If the email cannot be sent, the link is shown for you to pass on. Choose **Send invite again** for a fresh link.
5. Once they join, confirm their checks under **Checks to confirm** as usual before they work with students.

### Decline an application
1. Under **Decline**, choose a reason (only admins see it) and add a note if useful.
2. Leave **Email them a polite "not this time"** ticked to let them know, then choose **Decline**.

Declined applications are deleted 12 months after the decision.

${CONTRACTS}## Progress

Open **Progress** in the side menu.

### Check term reviews before families see them
1. In the side menu, choose **Check queue**. It lists every term review and end-of-year report tutors have sent, oldest first, with how long each has waited. The number on the tab shows how many are waiting. A yearly review (which the family chooses instead of a Term 4 review) is called an **End-of-year report**.
2. Check each one: is it written to the family, honest about progress, and clear about next term?
3. Approve it, or send it back with what needs changing. Approving it pays the tutor 1 hour at their tutor rate.
4. Tutors cannot send a term review until they have finished the term review training modules.
5. **Sent back, waiting for the tutor** lists reviews you sent back, with what you asked them to change.

### Keep notes on track
- **Notes overdue** lists sessions still without a note after its due time: before the next session with that student, or 24 hr after the session, whichever is first. The tutor was already reminded before the due time, so follow up with the tutor. Families are promised the note within 48 hr.
- **Plan for the next session missing**: you get this notice when a summary is in but its plan is still missing 12 hr after the session, the student came, and a next session with that tutor is booked. The tutor was reminded earlier. No plan is needed when there is no next session.
- **Students to check** lists students with no goals, or whose skills have not moved for a while.
- **Recent notes to spot-check**: is the next step specific, and the tip for home a small habit?
- **How progress tracking is going** shows the measures for any dates you choose.
- Each tutor sends a session summary and a plan for the next session together, in the 15 paid minutes after the session. For a no-show, the app writes the summary itself (shown as **No-show** under **Recent sessions**), moves the last plan on to the student's next session with that tutor, and pays no summary time. If you correct a no-show to **Done**, the no-show summary is removed and the tutor is asked for a real one. To read a plan, open the student's progress page: **Plan for the next session** shows the newest one with its materials, and older plans sit under **Recent sessions**. You can correct a plan or remove a session file at any time; tutors can for 7 days.
- **Learner notes**: on the student's progress page, owner, Operations and Support admins see every note about the learner, including notes from their enquiry, and choose **Admins only** or **Tutors and admins** for new ones. The learner's current tutors see and add only **Tutors and admins** notes. Families do not see them in the app.
- **Yearly study plan**: on the student's progress page, the tutor (or you) writes the plan for the year, term by term, linking roadmap goals and assessments. Every save is kept as a dated version and the family is told. It is part of the study plans add-on, and tutors need the study plan training first.

### Record a family's term review answer
If a family tells you directly whether they want a term review, record it under **Paid term review offers**. At the end of the year the family can choose a **Term 4 review** or a **yearly review** (an end-of-year report, at the **Yearly review** price under **Billing**, **Prices**). Choose the one they asked for.

## Curriculum

Open **Curriculum** in the side menu.

### Load and confirm a curriculum
1. Under **Upload a curriculum**, load the file (or the Australian Curriculum subjects you need) and press **Load**.
2. It arrives as a draft. Open it under **Curricula to check and confirm**, check how many skills it has for each year, then confirm it.

### Set a student's curriculum
Under **Set a student's curriculum**, choose the student and the confirmed curriculum they follow. Tutors then choose skills from it for goals. **Who follows which curriculum**, under the form, lists every student's curricula.

## Staff, leaving and records

### Add staff
1. Open **Staff and accounts** in the side menu.
2. Under **Add staff**, enter the person's email and role, and send. The link works once, for 7 days, only for that email.
3. **Invitations not used yet** shows who has not joined and the role they were invited as (for admins, with their level, for example Finance admin). Choose **Cancel** to withdraw an invitation, or add them again for a new link.

### Unlock an account
If someone is locked out after too many wrong tries, enter their email under **Unlock an account**. They can sign in straight away.

### Record someone leaving
1. Open **Leaving** in the side menu.
2. Under **Record someone leaving**, choose who left, the day, the main reason, and whether they left happy.
3. For families who leave happy, ask for a testimonial or Google review.

### Privacy requests and breaches
1. Open **Privacy and records**, then **Open privacy requests and the breach register**.
2. Reply to each request by its due date (28 days). Acknowledge complaints straight away. You can extend once, before the due date, if a request is complex.
3. Record every suspected data breach under **Record a suspected breach** as soon as you know, even small ones.

### Deletion requests (owner)
Families and learners ask on their **Your privacy** page; every request comes to the owner. They show under **Deletion requests** at the top of **Privacy requests**.
1. Read who is to be deleted, their words, and any objection from another parent or carer. Talk with the family if needed.
2. Under **What would you like to do?**, choose **Approve (starts the 14 days)** or **Refuse** (write the reason, which the person sees). The person can cancel during the 14 days; then the information is deleted overnight.
3. If the 14 days would end after the **Must be finished by** date, choose **Delete now**, tick the box and save.
4. After the deletion, refund the **Prepaid sessions to refund** amount (check each invoice: credit is not refunded), then choose **Refund done**.
Invoices, payments, contracts, pay records and child safety records are never deleted. Other admins can see the list but only the owner decides.

### Families taking a break
A family can choose **Take a break** on their **Your privacy** page once no sessions are booked. Their tutor matches end and their waiting list places close, and you get a notice. While on a break they cannot be matched or booked. When they choose **Come back**, you get a notice to help them find a tutor again.

### Records due for deletion
**Privacy and records** lists records that have reached the end of their keeping period. To keep one longer (for example during a complaint), add a hold with a reason. **Holds** lists what is being kept; choose **Release** when it is no longer needed.

Families, learners and unused logins are emailed 30 days and 7 days before their records are deleted, with a **Keep my account** button. Nothing is deleted until a warning went out at least 6 days before.

## Other admin tools

### Check-ins after a new match
After a new match, the tutor, the parents and the learner (if they have their own login) are each asked how it is going 1 week, 2 weeks and 6 weeks after the first session.
1. Open **Check-ins** in the side menu. A number shows how many answers need follow-up.
2. **Needs follow-up** lists answers rated 1 or 2, answers that say it is not a good fit, endings rated 1 or 2, and anyone who asked CLG to make contact.
3. Contact the person, then choose **Has this been followed up?**, add a private note and choose **Save**.
4. **Matches being checked in** shows each check-in that has opened, how many people answered, and the average rating.

When a match ends (for example a change of tutor, or the bookings finish), the same people are asked how the sessions went and how well the ending was handled. An ending rated 1 or 2 is flagged in **Needs follow-up** too.

### Tutor lateness
A late start is recorded when a tutor signs on more than 5 minutes after the booked start, or sends a **Running late?** notice from their Sessions page (the family gets a notice and an email, and you get an app notice with the reason).
1. Open **Tutor lateness** in the side menu (Owner and Operations). A number shows how many are waiting for review.
2. **Waiting for review** lists each late start, how late the tutor signed on, and whether they gave notice before the start.
3. Talk with the tutor if needed, write a private note, then choose **Mark reviewed**. Tutors see their own late starts, but not your notes.
4. **Late starts in the last 90 days, by tutor** shows who is often late, so you can follow up early.

### Staff probation
Probation is always 3 months for tutors and admin staff, however many sessions or hours they work in that time. The app sets up a probation for each new tutor and admin staff member from the start date on their pay details.
1. Open **Staff probation** in the side menu (Owner only). A number shows how many are due for review. You also get an app notice on the day someone becomes due.
2. **Due for review** lists each person, why they are due and their sessions or hours so far. Talk with them, then choose **Passed**, **Extend probation** (with a new review date) or **Ended (not continuing)**, add a private note and choose **Save review**. An extended probation reminds you again on the new date.
3. **On probation** shows everyone else still on probation, with their sessions or hours so far and due date. Choose **Change the start date** if a start date is wrong.
4. To add someone the app did not set up (for example, with no start date on their pay details), open **Set up a probation**.

### App feedback
**Feedback** in the side menu shows what people are saying, grouped by area. Set where each item is up to and add private notes.

### What is new pop-ups
1. Open **What is new**, start a new update with a short title, and add each change (added, updated or removed), ticking the dashboards it applies to.
2. Publish now, or choose a day to start showing it. People see only changes for their own dashboards, once.

### Announcements to families
Use this for service news every family needs, such as a policy change, term dates or a closure. It is not for advertising.
1. Open **Announcements** in the side menu (Owner and Operations).
2. Under **Write a new announcement**, write a **Heading** (it is also the email subject) and the **Message**. Do not start with "Hi" or a name: each email adds "Hi" and the person's first name for you (for example "Hi Courtney,").
3. Choose who it is for: **All family contacts** (every parent, bill payer and extra payer) or **Bill payers only**. A student's own login never receives announcements, unless that student pays for themselves.
4. Tick **Email**, **App notice**, or both, then choose **Save draft and preview**.
5. Check the preview: how many people and families, the email as it will look, and **See everyone it will go to**. To fix anything, open **Change the wording or who it goes to**.
6. Choose **Email a test to me** and check the email in your own inbox. Families are not sent anything.
7. Tick **I have checked the preview, the wording and who it goes to**, then choose **Send to** (the number of people). Sending cannot be undone. If a family joined or left since the preview, the app asks you to check the preview again.
8. Emails go out within 5 minutes, except to anyone who has turned on quiet hours: theirs go when their quiet hours end. The app notice shows on each person's **Overview** until they choose **Mark as read**, with a pop-up if they turned pop-ups on.
9. Under **Sent**, each announcement shows how many emails have gone and how many people have marked it as read.
Tip: Only families with an account in the app receive announcements. Download the list (below) to check who is missing.

### Download the family contact list
1. Open **Announcements**. Under **Family contact list**, choose **Download all family contacts** or **Download bill payers only**.
2. The file opens in Excel, with each person's family, first name, full name, email, contact type and number of learners.
3. Each download is recorded, because the file holds personal information. Keep it private, do not share it outside CLG, and delete it when you no longer need it.

### Teams links
**Teams links** shows online sessions for the next 4 weeks and their meeting links. Choose **Make links now** if one is missing.

### Materials library
1. Open **Materials library**, then **Add materials** to upload one file or many. They are saved as drafts.
2. Open each one, tag its curriculum skills, and publish it. Tutors only see published materials for subjects and year levels they teach.
3. **Who opened what** shows recent use.

### Training setup
1. Open **Training setup**. Under **Modules**, add a module, then its lessons and quiz questions, and publish it. Saving keeps you on the module. **Back to all modules** (top and bottom of the page) returns to the list. Safety modules (ticked **Needed before new students**) never count towards the training hours each quarter. The app sets this itself.
   - **Guide time (minutes)** is about how long a module takes. Staff see it as "About 10 min", and it counts towards the training hours each quarter for CLG certified. It is not what is paid: compulsory and assigned modules are paid for the time each person really spends, which the app records. Under it, the module shows the time worked out from its lessons, quiz and practice task (reading at 140 words a minute, 1 minute for each question, 15 minutes for a task, 5 minutes for each video, PDF or link, rounded up to the next 5 minutes). When you change a module's lessons, check the guide time still matches, and change it if a video is longer than 5 minutes.
2. To give someone a module, open it and use **Assign to someone** (who, a due date and why). It goes on their To do list, they are told, and it is paid for the time they really spend when they finish. **Must be done in order** makes a module wait for the ones above it with the same tick (the safety modules 1 to 8). **Needed before a job** marks modules needed before drafting work, a term review, or study plan work (the paid study plan add-on).
3. To add a screenshot to a quiz question, open the question and use **Screenshot or picture** (PNG, JPEG or WebP), with a short description of what it shows. To add a practice task, write it in **Practice task checked by CLG** on the module. Tasks people send in appear under **Practice tasks** (with a count). Approve each one, or choose **Send back** with what to change. You cannot check your own.
4. **Progress** shows everyone's compulsory modules. The **Ready for** column shows which tutors are ready for drafting, term reviews and study plans (check it before giving someone a drafting job). If a tutor is given a term review before they have done its modules, the modules are assigned to them and you are told. The same happens when a tutor teaches a student whose family pays for study plans: the study plan module is assigned to them, due before their next session with that student. While study plans are free for everyone, nothing is assigned.
4a. **New casual tutors** do not need their compulsory modules until their first student is confirmed. When you book their first session, the app books a 2-hour training block in their available times that day, before the session (straight before it when their times allow), and tells them. 30 minutes of it is their paid first-session preparation, and the rest is for the safety modules. If 2 hours do not fit their available times, the block is the 2 hours straight before the session and you are told, so you can check with them or move the session. The block is busy time: it is left out of free times, and no session can be booked or moved into it. The safety modules are due in the block. If any are not finished 30 minutes before the first session, you are told straight away, so you can decide whether the session goes ahead (the app does not cancel it). The block moves or is removed when that session moves, is cancelled, or goes to another tutor.
4b. **Leeway for the first session**: if a new tutor's safety modules are not finished, their first session still goes ahead. From 24 hours before each later session, the app cancels it as a CLG cancellation (full credit to the family) until the modules are done, and you are told.
4c. **Only for tutors of children**: modules with this tick (the child safety modules 1 to 3) are optional for a tutor whose students are all adults (18 or over). Such a tutor cannot be matched with a student under 18 until they finish them. Admin staff always do them.
5. **Handbooks** is where you write the tutor handbook pages.
6. **Set work** lists tutors with less than 2 hr of set work ready (training modules still to do, plus open set work). When a student does not come, or a family cancels with under 2 hours' notice, the tutor is paid for the session and works on set work, so keep at least 2 hr ready for every tutor. The same tutors show on your **Overview**. Use **Set work for a tutor** (the tutor, what it is, the minutes it takes, any details and an optional due date), or assign a training module. Tutors mark set work done with a note. **Set work still to do** lists what is open, with **Cancel** for work no longer needed.
`;

// Billing for every level that can open it (Owner, Operations, Finance).
const BILLING = `
## Billing

Open **Billing** in the side menu. Its sections are **Family billing**, **Invoices**, **Staff pay**, **Prices and settings**, and **Stripe and Xero**.

### Set a family's plan or bill payer
1. In **Family billing**, find the family.
2. Choose how often they pay and the bill payer, then choose **Save plan**.
3. If two people share invoices, choose who also pays and their share, then **Save split** (Owner and Finance).

Tip: A family must choose how often they pay before they can ask for a booking or approve a time you offer. If they are stuck, you can set the plan here. The person who pays can change the plan later in their Billing page: once they have an invoice, the change is booked and starts from their next invoice, and you get a notice. A booked change shows next to the family's plan. Saving the plan here sets it straight away and clears the booked change.

Tip: Only the bill payer and any extra payers see a family's billing (plan, invoices and credit). Other parents and students do not, but they are still told when sessions are on hold. Until a bill payer is set, the first parent to choose the plan or agree to the terms becomes the bill payer, so set it here if someone else should pay.

### Add credit (Owner and Finance)
In **Family billing**, find the family, enter the amount and reason, and choose **Add credit**. Credit comes off their next invoice.

### Waive a late cancellation (Owner)
1. In **Family billing**, open **Late-cancel waivers**. It lists family cancels and no-shows from the last 60 days and the next 14. Operations admins can see the list, but only the owner waives.
2. Each row shows the notice the family gave, counted from the real time they saved the cancel (even late at night). Find the session, write briefly why (no health details), and choose **Waive**. The family gets a full credit for it.
3. Each learner gets one waiver a calendar year. After that, see proof and an explanation first, then tick **Proof seen**. Do not keep a copy of the proof. Tutors never see waivers.

### Paused families
**Paused families** lists families on hold for an overdue invoice. Sessions start again as soon as they pay. Only the owner (or admins, if the owner allows it in Settings) can choose **Lift the pause** without payment, with a new due date or an agreed payment plan.

### Run billing and check invoices (Owner and Finance)
1. In **Invoices**, choose **Run billing now** to make this period's invoices. Drafts go to Xero on their send date.
2. Check each invoice in the list. To cancel one, open **Cancel…**, give a reason, and choose **Cancel invoice**.
3. For something unusual, use **Build an invoice by hand**.
`;

// Staff pay, for the levels that change it (Owner and Finance).
const PAY = `
## Staff pay

Open **Billing**, then **Staff pay**.

### Approve logged hours
1. **Hours waiting for approval** lists work outside sessions logged by staff (with the kind of work, what they did and what they finished or achieved). It also lists hours the app adds by itself, with no report from anyone: paid training modules a person has finished (shown as **Training**), and guaranteed hours top-ups. Each entry starts with the person's name. A training entry is for the time the person really spent: its note says whether that is the recorded time, a time they changed (with their reason), or the guide time (when nothing was recorded). It appears after the day they finish ends, so they can check the time first (Training setup, **Extra days to check training time**, can allow more days). Casual staff can only do training on a day they are booked to work (a lesson or admin work), so no day is just a short training session that would need topping up to 2 hours. An entry starting **Please check:** had its time changed by the person, or is more than twice the guide time: look at it closely before approving.
2. Choose **Approve**, or **Decline** with a reason. Approved hours are paid in the next send to Xero. **Work during a no-show or late cancel** is already paid with the session, so approving it only marks the work checked.
3. **Work outside sessions (last 8 weeks)** lists everything each person logged and what they achieved. Open a person to check their entries.

### Send a pay period to Xero
1. Open the pay period (use **Earlier** and **Later** to move between periods).
2. Check the lines, then choose **Send to Xero Payroll**. If something changed, choose **Work out pay again** first.
3. Each term review you approve adds a **Term review** line: 1 hour at the tutor's rate (2 hours for a yearly review, the end-of-year report), on the day you approved it. A tutor needs a tutor rate entered for it to be added.

### Record admin hours for someone
Under **Record admin hours**, choose the person, day, hours and what it was for, then **Record hours**.

### Xero self-setup for new staff
Open **Contracts**. Once a contract is signed, open it and follow **Xero self-setup** to send Xero's **Invite to self-onboard**, then choose **I have sent the Xero invite**.

### Pay rates and the Xero to-do list
- **Pay rates**: each person's employment type, agreed hours, **Start date with CLG**, **School tutoring award level** (tutors), and an hourly rate for each role. Choose **Save pay details**.
- **Start date and Level 2**: under the Miscellaneous Award, a tutor is Level 1 for their first 3 months, then Level 2. The app works this out from **Start date with CLG**. At 3 months it raises their school rate if it is below the Level 2 minimum, tells the owner and Finance admins, and adds a **Xero to-do** to change their classification. Choose Level 3 or 4 only when a tutor has the qualifications for it. **Start dates needed** lists tutors with no start date yet.
- **Penalty rate top-ups**: when a tutor's own rate is below the award rate for school tutoring on a weekday before 7am or after 7pm, a Saturday, a Sunday or a public holiday, **Work out pay** adds a **Penalty rate top-up** line with the difference. Its note shows the minutes and award rate. Public holiday rates apply only on a public holiday in the state the tutor is based in (their work state; SA if not set), whatever the learner's state. Top-ups are not sent to Xero as hours: **Send to Xero Payroll** adds a **Xero to-do** with the amount to add to that pay run.
- **Casual 2 hr daily minimum**: casual staff must do and record at least 2 hours of paid work on each day they teach a lesson or do admin work (contract clause 2.3). Lessons, admin, session summary time, first-session preparation, training, term reviews and logged work all count. Each morning, for a day with less than 2 hours recorded, the tutor gets a notice asking them to log the other work they did, and the owner and Finance admins get a staff alert. Each day is warned about once. **Work out pay** always adds a top-up line for whatever is still missing, as the awards require.
- **Xero to-do**: changes to make in Xero so Xero pays the same as the app, including penalty rate top-ups to add to a pay run. Choose **Done in Xero** once Xero matches.
- **Award rates**: upload next year's award minimum rates before 1 July. From 1 June each year, until they are uploaded, the owner and Finance admins get an app notice every 14 days, Billing shows a to-do number, and **New award pay rates are due** shows at the top of Staff pay. Each line of the file has work, employment, level (1 to 4), hourly rate and award name; **Download this year's rates** gives a file to change. Once uploaded, the app raises any rate below the new minimum for each person's level on the start date and adds a **Xero to-do** line for each change.
`;

// The guide for each admin level, built from the parts above.
export const ADMIN_GUIDES: Record<AdminLevel, GuideSource> = { // level -> guide:
  owner: { // The owner's guide:
    title: "App guide for the owner", // its title,
    who: "For the owner, and anyone using emergency owner access. You can do everything in the app.", // who it's for,
    text: START + FAMILIES + MATCHING + SESSIONS + RUNNING + BILLING + PAY + `
## Owner only

### Change an admin's level
1. Open **Staff and accounts**. **Staff and levels** lists every staff member.
2. Choose a new level for an admin: Operations (day-to-day), Support (families and bookings) or Finance (invoices and pay). Nobody can change the owner's own access.

### Invite an admin
Under **Add staff**, choose the admin role and level. Only the owner can invite admins.

### Change prices, family hourly rates and billing settings
- **Billing**, **Prices and settings**: change each price. New invoices use these. The **Monthly payment plan fee** ($10 to start) and **Weekly payment plan fee** ($5 to start) are added once to each monthly or weekly invoice, whether the family pays by card or bank debit. Per term and all upfront invoices have no fee.
- **Settings**: choose whether new invoices go to Xero as drafts, who can lift a pause without payment, **Plan fees start from** (only invoices whose first session is on or after that date get the plan fee, so check the family terms mention the fee first), and **First-session preparation pay starts from** and **First-session preparation minutes** (30 minutes paid for a tutor's first session with a student and their first together each year, from 1 January 2027 to start; leave the date empty to switch it off).
- Per term invoices are due on the Wednesday before term starts. Families paying by hand get a reminder on the Monday and the Wednesday, and everyone still unpaid gets a follow-up on the Friday. The family goes on hold only if it is still unpaid when term starts.
- **Booking deposits from** and **Booking deposit weeks** (in **Settings**): switched off until you set a date. Leave it empty until the family terms include the booking deposit. Once on, a new student on a weekly, monthly or per term plan whose first booking is confirmed on or after that date gets a deposit invoice for 2 weeks of their sessions, due within 3 days (or the day before their first session). It is charged like any invoice, and an overdue deposit puts the family on hold. Once paid, CLG holds it. When 2 weeks or less of their sessions are left, it becomes credit and pays for those last sessions. If the family stops their booking with less than 2 weeks' notice, CLG keeps it. If CLG or the tutor ends the sessions, it all comes back as credit. Students already with CLG before the start date, and Student Success Program students (who have their own $500 deposit), never pay it. The person who pays is told at each step, and the owner and Finance admins get a notice when a deposit is kept, or when its credit has no unbilled sessions left to use it on (refund it, or keep it for their next invoice). The **Booking deposits** card lists them.
- **Add-ons shop from** (in **Settings**): switched off until you set a date. Leave it empty until the family terms include add-ons. Once on, the people who pay for a family can buy add-ons in **Billing**, **Add-ons**, even with no tutoring. The prices are the **Add-on** lines in **Prices** (each with its own GST setting). One-off add-ons (drafting feedback, termly and yearly reviews, subject selection support, holiday packs, practice exams) are invoiced straight away. Once paid (except drafting feedback, which goes straight onto the student's drafting hours), the owner and operations admins get an **Add-on to deliver** notice: arrange it, then choose **Mark delivered** on the **Add-on orders** card in **Billing**, **Invoices**. Ongoing add-ons (materials access per subject, weekly question sheets, things to do at home) are paid weekly, per term or yearly, separately from tutoring. Access is added to the student once paid and runs to the end of the paid period. A new invoice is made 7 days before the period ends (2 days for weekly) and the person who pays is told. If it is not paid within 14 days, the add-on ends and the invoice is cancelled. Families can cancel at any time: it stops at the end of the period already paid for. Per term uses the school term dates, so keep next year's terms entered. Study plans are not sold while they are free for everyone.
- **Drafting hours** (in **Billing**, **Invoices**): the drafting feedback time each student has this year. Student Success Program students get Year 12 20 hr, Year 11 15 hr, Year 10 10 hr and Years 7 to 9 5 hr while their place is secured or enrolled. Drafting bought in the add-ons shop is added once paid (no delivery needed). The owner or a Finance admin can choose **Add drafting hours** (for example as goodwill). Tutors record feedback on **My Pay** as they give it: it comes off the student's time and goes on their hours for you to approve (it shows as **Other work CLG set**, "Drafting feedback for ..."). Declining it gives the time back. Tutors must finish the drafting training modules first, and cannot record more time than the student has left.
- **Stripe and Xero**: connect CLG's Stripe and Xero accounts.

### Change the quotes
The **Quote of the day** at the top of every Overview goes through the list one a day, before any repeat. The quote of the month shows on the loading screen under Confidently Learn and Grow.
1. Choose **Quotes** in the side menu. **Today** shows what everyone sees today.
2. Under **Quote of the month**, choose a quote for this month or next and choose **Save**. If you do not choose one, the month uses the next quote in the list.
3. Under **All quotes**, choose **Add a quote**, or open a quote to change it, untick **In use**, or choose **Remove quote**. Write short forms out in full.

### Change a family's hourly rate (Owner and Finance)
1. In **Family billing**, find the family and go to **Family hourly rate**.
2. Choose the price (school or tertiary tutoring), enter their hourly rate, and choose the first session date it **Applies to sessions from** (today to start). Leave the rate empty to go back to the price list.
3. Choose **Save hourly rate**. The message says how many invoices changed.

What happens to invoices:
- Unpaid invoices with sessions from that date are re-priced straight away.
- If one was already sent, the people who pay get a notice with the new and old totals, the invoice shows **Amended** in **Invoices**, and the next billing run updates it in Xero and emails the amended invoice to the family from Xero. If it says **Xero update waiting** for more than a day, update the invoice in Xero by hand (Xero does not allow changes once a payment or credit is applied there).
- Paid invoices never change. A lower rate gives the family credit for the difference, which comes off their next invoice. A higher rate only applies to invoices not yet paid.
- A higher rate cannot start before today, because sessions already given were agreed at the old rate. Under the family terms, give families notice before a higher rate starts.

### Payment reminders
Every person who pays gets a reminder 24 hours before each payment: the day before their saved card or bank account is charged, or the day before an invoice they pay themselves is due. It comes as an app notice, a pop-up notification (if they turned them on) and an email. A saved card or bank account is only charged once its reminder is a day old, so an invoice approved on its charge day is charged the next day.
### Reports
Open **Reports**. The **Right now** card at the top shows students with sessions in the next 4 weeks, Student Success places left, each tutor's booked hours a week against their most hours, and overdue payments (owner only). The app makes a report each month, each quarter and each financial year, with matching waits, enquiries, how full each tutor's week is, **Sessions** (sessions moved and who asked, no-shows and late cancels per student, and summaries written within 24 hours per tutor), why people left, and money and profit per hour. Use **Report for your dates** for any dates, and **Settings** for super and running costs. Operations admins can open every report too, but never see the money part, the spreadsheet download, **Report for your dates** or **Settings**.

### Set quarterly and yearly goals
1. Open **Reports**, then **Goals**.
2. Under **Set a goal**, choose the period (this or next quarter, or this or next financial year), the figure (for example students matched within 2 weeks, or the average wait), and the target. Add a note if it helps.
3. Choose **Save goal**. Saving a goal for a figure that already has one in that period changes it. Use **Remove** to take a goal away.
4. Each month, **Goals** shows each goal with the figure so far, what is expected by now, and **On track** or **Behind**. Quarterly and yearly reports show whether each goal was **Met**. Goals never use money, so Operations admins see them too.

### Records, roles and deleting
In **Privacy and records**:
- **How long records are kept**: change a keeping period.
- **Remove a role or delete an account**: when someone's role changes, or to clear test accounts. Type their full name to confirm.
- **Delete a student on request**: when a child without a login asks CLG directly (families and learners use **Deletion requests** instead). Type the student's full name to confirm. Billing and child safety records are kept as the law requires.

### Contract templates
1. Open **Contracts**, then **Contract templates and document links**.
2. To update a contract, open the version **In use** and paste the new wording: in the contract's Claude Doc, choose Export, then Markdown, then paste everything into **Wording**. Put gaps in square brackets, for example [Start date]. **Gaps found** shows which fill in by themselves and which an admin types.
3. Choose **Save as a new draft version**, check the **Preview**, then tick the box and choose **Publish this version**. Contracts already sent keep their own wording.
4. Under **Documents staff acknowledge**, each document shows **Link set** when it has a link, and **Open link** lets you check it opens the right document. Change the name or **Link (Australia)**, add any **Links for other countries** (one per line, for example NZ then the link), then choose **Save name and links**.
5. The Child Safe Policy and the Staff Code of Conduct are kept in the app, so contracts show them as buttons that open a page in the app. Paste each one's wording into **Wording** (from its Claude Doc: Export, then Markdown), choose **Save wording**, and tick **Approved** once the wording is final. Until then, staff see a draft label on the page. Each document page has an **Open as PDF** button, and the Child safety page opens both as PDFs. The PDF is made from the saved wording each time, so it always matches the page.
6. When a document changes in a way staff need to know about, save it as a new version. For a document kept in the app, tick **This is a new version** (it must also be approved) and add **What changed**, then choose **Save wording**. For a document kept elsewhere (such as a Fair Work statement), tick the box and choose **Ask staff to read the new version**. Every staff member whose contract includes it is asked to read and tick it again, and each tick is kept. Leave the box unticked for small fixes such as spelling.

### Staff leaving CLG
In the **Staff directory**, open the person and use the "left CLG" panel. Their matches end and their records are kept for 7 years. Then follow the checklist shown (final pay, Microsoft 365, materials, Working with Children Check link).

### App issues
Open **App issues** to check each report, reply to the person, set its priority, and use **Send to the developer** to turn an approved report into a fix. Under **Who checks app issues**, add admins who should also check them.

### Child safety contacts and watch words
On the **Child safety** page, **Who receives concerns** sets the Child Safety Officer and deputy. On **Flagged words**, add or remove the words the app watches for.

### Emergency owner access
If an Operations admin asks for emergency owner access, you are emailed at once with their reason. Cancel it if it is not needed. Otherwise it starts 24 hr later, lasts 7 days and ends by itself. Everything is logged.

### Quiet hours and summary time
- **Sessions**, **Notices**: everyone sets their own quiet hours under **Your quiet hours**. Owner and operations admins also see **Default quiet hours (all of CLG)**: whether quiet hours start on or off for people who have not chosen (off now) and the suggested times (10pm to 5am now, up to 12 hours long). Quiet hours only hold back pop-ups and emails. Requests and notices still arrive in the app straight away, every time to answer starts when they arrive, and a cancel counts from its real time for family credit and tutor late-cancel pay. Security alerts to the owner and urgent child safety alerts are never held.
- **Sessions**, **Book a session**: **Time to write session summaries** sets the paid minutes after each session. It does not block bookings: a tutor can be booked straight after a session and write the summary later, by its due time.
` + SAFETY + YOUR_OWN + HELP, // its parts,
  }, // End of the owner's guide.
  operations: { // The operations guide:
    title: "App guide for Operations admins", // its title,
    who: "For Operations admins, who run CLG day to day: families, matching, bookings, tutors and progress, and who can see billing.", // who it's for,
    text: START + FAMILIES + MATCHING + SESSIONS + RUNNING + BILLING + `
### What you can change in Billing
You can see **Billing** so you can help families and tutors: prices, each family's plan, invoices, credit and split payments. You can set a family's plan and bill payer. Only the owner or a Finance admin builds, approves or cancels invoices, adds credit, or changes split payments, and only the owner waives a late cancellation. Pass those requests to Carla.

### Staff pay (view only)
You can see **Staff pay** under Billing, but only the owner and Finance admins change pay or approve hours.

## Reports and goals

### Open a report
Open **Reports**. The **Right now** card at the top shows students with sessions in the next 4 weeks, Student Success places left, and each tutor's booked hours a week against their most hours. The app makes a report each month, each quarter and each financial year, with matching waits, enquiries, how full each tutor's week is, **Sessions** (sessions moved and who asked, no-shows and late cancels per student, and summaries written within 24 hours per tutor) and why people left. Choose **Open** on a report to see it. Money (income, wages and profit) is only shown to the owner, so it is not in the reports you see.

### Check how the goals are going
1. Open **Reports**, then **Goals**. The owner sets goals for each quarter and financial year.
2. Each goal shows the figure so far, what is expected by now, and **On track** or **Behind**. Figures that add up over time, such as students matched, are compared with the share of the goal expected by now.
3. Use this at the monthly check-in with the owner to talk about why each goal is on track or behind. Quarterly and yearly reports show whether each goal was **Met**.

## Emergency owner access

### Ask for emergency owner access
Use this only if the owner cannot be reached and something only the owner can do is urgent.
1. Open **Staff and accounts**, then **Emergency owner access**.
2. Write why you need owner access (required), and send. The owner is emailed at once with your reason.
3. Access starts 24 hr later unless the owner cancels or approves it sooner, lasts 7 days, then ends by itself. You are emailed when it starts and ends.
4. While it runs, use the **owner guide** for owner tasks. Withdraw your request any time with **Withdraw my request**.
` + SAFETY + YOUR_OWN + HELP, // its parts,
  }, // End of the operations guide.
  support: { // The support guide:
    title: "App guide for Support admins", // its title,
    who: "For Support admins, who help families with setting up, logins and bookings.", // who it's for,
    text: START + `
Tip: As a Support admin you see **Tutoring enquiries**, **Families**, **Matching** and **Sessions**. Progress notes, tutor checks and money details are kept to other levels. If a family asks about those, pass it to an Operations admin.
` + FAMILIES + MATCHING + SESSIONS + SAFETY + YOUR_OWN + HELP, // its parts,
  }, // End of the support guide.
  finance: { // The finance guide:
    title: "App guide for Finance admins", // its title,
    who: "For Finance admins, who look after invoices, payments, credits and staff pay.", // who it's for,
    text: START + `
Tip: As a Finance admin you work in **Billing** and **Contracts**. You see names on invoices, but not student records, sessions, notes or tutor checks.
` + BILLING + PAY + CONTRACTS + SAFETY + YOUR_OWN + HELP, // its parts,
  }, // End of the finance guide.
}; // End of the admin guides.
