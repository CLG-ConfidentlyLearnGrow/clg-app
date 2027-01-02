// Summary: the pages of the example Family, Student and Tutor profiles
// (Carla, 30 Dec 2026). Each Overview uses the same showing part as the real
// Overview; the other pages show the same cards and wording as the real
// pages, filled with the made-up information in src/lib/example-profiles.ts.
// Nothing here reads or writes the database, and the buttons are plain
// buttons that save nothing (the page wrapper says "Example only: nothing
// was saved" when one is pressed).
//
import type { ReactNode } from "react"; // The type for "anything that can be shown" (for type checking only).
import { Card, Field, Table, TextLink } from "@/components/ui"; // Shared page parts: a card, a text box, a table and a text link.
import { AppGuideView } from "@/components/app-guide-view"; // Shows a whole App guide.
import { getGuide } from "@/lib/app-guides"; // Reads an App guide.
import { checkName } from "@/lib/checks"; // A check's name in words.
import { addDays, dayLabel, localDate, localToday, placeLabel, sessionWhen, shortDate } from "@/lib/scheduling"; // Date helpers and words for times and places.
import { BillingSummary, ParentOverviewView, StudentOverviewView } from "@/app/home/family-overview"; // The family Overviews' showing parts.
import { TutorOverviewView } from "@/app/home/tutor-overview"; // The tutor Overview's showing part.
import { StepRow } from "@/app/students/[id]/progress/roadmap"; // One roadmap step row (shown without its tick box here).
import { EXAMPLE_AVAILABILITY, EXAMPLE_CHILDREN, EXAMPLE_GOALS, EXAMPLE_SUMMARIES, EXAMPLE_TEACHING, exampleChecks, exampleDueDates, exampleInvoices, exampleParentOverview, examplePayLines, exampleSteps, exampleStudentOverview, exampleTutorOverview, exampleTutorsOf, exampleWeek, MIA } from "@/lib/example-profiles"; // The made-up example information.

// A button that looks like the app's buttons but does nothing by itself:
// the page wrapper catches the tap and says nothing was saved.
function ExampleButton({ children }: { children: ReactNode }) { // Takes the button's words.
  return <button type="button" className="rounded-full bg-teal-700 px-5 py-2.5 text-sm font-medium text-white shadow-sm hover:bg-teal-900">{children}</button>; // A teal, rounded button.
} // End of ExampleButton.

// The words for each check standing (as on the real tutor pages).
const STANDING: Record<string, string> = { expired: "Expired", expiring_soon: "Renew soon", missing: "Missing", current: "Current" }; // standing -> words.

// ----- Family (role id "parent") -----

// The example Family Overview: the real Overview's showing part, as a parent who pays.
export function ParentHome() { // No inputs.
  return <ParentOverviewView data={{ ...exampleParentOverview(), billing: <BillingSummary dueDates={exampleDueDates()} setUp={0} /> }} />; // The example family, with Billing.
} // End of ParentHome.

// The example "Your children" page: each child's details.
export function ParentChildren() { // No inputs.
  return ( // Shows:
    <Card title="Your children" description="Each child's details. CLG checks new details before matching a tutor.">{/* a card: */}
      <ul className="divide-y divide-zinc-100 text-sm">{/* a list: */}
        {EXAMPLE_CHILDREN.map((c) => ( // for each child:
          <li key={c.id} className="space-y-1 py-4 first:pt-0 last:pb-0">{/* a row: */}
            <p className="flex flex-wrap items-baseline justify-between gap-2"><span className="font-medium">{c.full_name} · {c.year_level}</span><TextLink href={`/example/parent/learning?child=${c.id}`}>{c.first}&apos;s learning</TextLink></p>{/* the name, year level and a link to their example learning page (made-up ids never go to the real pages), */}
            <p className="text-zinc-600">School: {c.school}</p>{/* their school, */}
            <p className="text-zinc-600">Subjects: {c.subjects.join(", ")}</p>{/* their subjects, */}
            <p className="text-zinc-600">Learning needs: {c.needs}</p>{/* their learning needs, */}
            <p className="pt-2"><ExampleButton>Change {c.first}&apos;s details</ExampleButton></p>{/* and a button to change them. */}
          </li> // End of the row.
        ))}{/* End of the children. */}
      </ul>{/* End of the list. */}
    </Card> // End of the card.
  ); // End of what is shown.
} // End of ParentChildren.

// The example "(name)'s learning" page for one child (Mia if none chosen).
export function ParentLearning({ child }: { child: string }) { // Takes the child's id.
  const kid = EXAMPLE_CHILDREN.find((c) => c.id === child) ?? EXAMPLE_CHILDREN[0]; // The child (Mia if the id is not an example child).
  return <Learning studentId={kid.id} name={kid.first} family />; // Their learning, as their family sees it.
} // End of ParentLearning.

// The example "Add a child" page: the form, which saves nothing.
export function ParentAdd() { // No inputs.
  return ( // Shows:
    <Card title="Add a child" description="Add another child to your family. CLG checks the details before matching a tutor.">{/* a card: */}
      <div className="grid gap-4 sm:grid-cols-2">{/* the boxes, two across on wider screens: */}
        <Field label="Child's first name" placeholder="For example Ava" />{/* first name, */}
        <Field label="Child's last name" placeholder="For example Example" />{/* last name, */}
        <Field label="Year level" placeholder="For example Year 5" />{/* year level, */}
        <Field label="School" placeholder="For example Example Primary School" />{/* and school. */}
      </div>{/* End of the boxes. */}
      <p className="mt-4"><ExampleButton>Add child</ExampleButton></p>{/* The add button. */}
    </Card> // End of the card.
  ); // End of what is shown.
} // End of ParentAdd.

// The example Family Billing page: the plan, terms, invoices and payment.
export function ParentBilling() { // No inputs.
  return ( // Shows:
    <>{/* (a group) */}
      <Card title="Billing" description="Only the person or people who pay for the family see this page.">{/* the plan: */}
        <ul className="space-y-1.5 text-sm">{/* a short list: */}
          <li>Payment plan: <span className="font-medium">Per term</span> (due the Wednesday before term starts)</li>{/* the plan, */}
          <li>Automatic payment: <span className="font-medium">Card ending 4242</span></li>{/* the saved card (a well-known test number), */}
          <li>Payment terms: <span className="font-medium">Agreed</span></li>{/* the terms, */}
        </ul>{/* End of the list. */}
        <p className="mt-4"><ExampleButton>Change payment plan</ExampleButton></p>{/* A button to change the plan. */}
      </Card>{/* End of the plan card. */}
      <Card title="Invoices">{/* the invoices: */}
        <Table headings={["Invoice", "Issued", "Due", "Total", "Status"]}>{/* a table: */}
          {exampleInvoices().map((i) => ( // for each invoice:
            <tr key={i.number}><td>{i.number}</td><td>{shortDate(i.issued)}</td><td>{shortDate(i.due)}</td><td>{i.total}</td><td>{i.status}</td></tr> // a row.
          ))}{/* End of the invoices. */}
        </Table>{/* End of the table. */}
        <p className="mt-4"><ExampleButton>Pay now</ExampleButton></p>{/* A pay button. */}
      </Card>{/* End of the invoices card. */}
    </> // End of the group.
  ); // End of what is shown.
} // End of ParentBilling.

// ----- Student -----

// The example Student Overview: the real Overview's showing part, for Mia.
export function StudentHome() { // No inputs.
  return <StudentOverviewView canTick={false} data={{ ...exampleStudentOverview(), billing: null }} />; // Mia, whose parent pays (so no Billing).
} // End of StudentHome.

// The example "Your learning" page: Mia's own learning only.
export function StudentLearning() { // No inputs.
  return <Learning studentId={MIA} name="Your" family={false} />; // Mia's learning, as she sees it.
} // End of StudentLearning.

// ----- Shared by Family and Student -----

// One child's learning: goals, steps and the last session summary.
// "family" says whether a parent (true) or the student (false) is looking.
function Learning({ studentId, name, family }: { studentId: string; name: string; family: boolean }) { // Takes the child, the name for the headings, and who is looking.
  const today = localToday(); // Today's date in Adelaide.
  const steps = studentId === MIA ? exampleSteps() : []; // Steps this week (only Mia has some).
  const heading = family ? `${name}'s` : "Your"; // "Mia's" for a parent, "Your" for the student.
  return ( // Shows:
    <>{/* (a group) */}
      <Card title={`${heading} goals`} description="Each goal moves through Beginning, Developing, Secure and Extending.">{/* the goals: */}
        <ul className="divide-y divide-zinc-100 text-sm">{/* a list: */}
          {(EXAMPLE_GOALS[studentId] ?? []).map((g) => <li key={g.goal} className="flex flex-wrap justify-between gap-2 py-2 first:pt-0 last:pb-0"><span>{g.goal}</span><span className="font-medium">{g.level}</span></li>)}{/* each goal and where it is up to. */}
        </ul>{/* End of the list. */}
      </Card>{/* End of the goals card. */}
      <Card title={`${heading} steps this week`} description="Small steps between sessions help remember more.">{/* the steps: */}
        {steps.length ? <ul className="space-y-1.5">{steps.map((s) => <StepRow key={s.id} step={s} studentId={studentId} today={today} canPlan={false} canRemove={false} />)}</ul> : <p className="text-sm text-zinc-600">No steps due this week.</p>}{/* each step (no tick box in an example), or none. */}
      </Card>{/* End of the steps card. */}
      <Card title="Last session summary" description={`From ${family ? `${name}'s` : "your"} tutor after the session.`}>{/* the last summary: */}
        {(EXAMPLE_SUMMARIES[studentId] ?? []).map((s) => ( // for each summary:
          <div key={s.subject} className="text-sm">{/* a block: */}
            <p className="font-medium">{s.subject} · {shortDate(addDays(localToday(), -s.daysAgo))}</p>{/* the subject and date, */}
            <ul className="mt-1 list-disc pl-5 text-zinc-700">{s.points.map((p) => <li key={p}>{p}</li>)}</ul>{/* what they did, */}
            <p className="mt-2">For next week: {s.next}</p>{/* and the thing to do before next week. */}
          </div> // End of the block.
        ))}{/* End of the summaries. */}
        <p className="mt-4 text-sm">Tutors: {exampleTutorsOf(studentId).map((t) => `${t.subject} with ${t.tutor?.account?.full_name}`).join(", ")}</p>{/* Their tutors. */}
      </Card>{/* End of the summary card. */}
    </> // End of the group.
  ); // End of what is shown.
} // End of Learning.

// The example Sessions page. "role" picks whose sessions and names show.
export function Sessions({ role }: { role: "parent" | "student" | "tutor" }) { // Takes the example dashboard.
  const week = role === "tutor" ? exampleWeek("You") : role === "student" ? exampleWeek().filter((s) => s.student_id === MIA) : exampleWeek(); // The sessions this dashboard sees.
  const offer = week[0]; // The session with a new time waiting for an answer (Family and Tutor only).
  return ( // Shows:
    <>{/* (a group) */}
      {role !== "student" && offer && ( // A time to answer, for a family or tutor:
        <Card title="Answer a request to move a session" description="Answer before the time runs out, or the session stays as it was.">{/* a card: */}
          <p className="text-sm">{offer.student_name}, {offer.subject}: move from {sessionWhen(offer.starts_at)} to {sessionWhen(addHour(offer.starts_at))}?</p>{/* the request, */}
          <p className="mt-4 flex flex-wrap gap-2"><ExampleButton>Yes, move it</ExampleButton><ExampleButton>No, keep it</ExampleButton></p>{/* and the two answers. */}
        </Card> // End of the card.
      )}{/* End of the time to answer. */}
      <Card title="Upcoming sessions">{/* the coming sessions: */}
        <Table headings={["When", "Who", "Subject", "Where"]}>{/* a table: */}
          {week.map((s) => <tr key={s.id}><td>{sessionWhen(s.starts_at)}</td><td>{role === "tutor" ? s.student_name : role === "student" ? s.tutor_name : `${s.student_name} with ${s.tutor_name}`}</td><td>{s.subject}</td><td>{placeLabel(s.delivery, s.library_name)}</td></tr>)}{/* each session. */}
        </Table>{/* End of the table. */}
        <p className="mt-4"><ExampleButton>Cancel a session</ExampleButton></p>{/* A cancel button. */}
      </Card>{/* End of the sessions card. */}
      <Card title="Away dates" description="Dates you are away cancel the sessions on them.">{/* away dates: */}
        <p className="text-sm text-zinc-600">No away dates.</p>{/* none, */}
        <p className="mt-4"><ExampleButton>Add away dates</ExampleButton></p>{/* and a button to add some. */}
      </Card>{/* End of the away card. */}
    </> // End of the group.
  ); // End of what is shown.
} // End of Sessions.

// An hour after a moment (for the example "move a session" request).
function addHour(iso: string): string { // Takes the moment.
  return new Date(new Date(iso).getTime() + 60 * 60 * 1000).toISOString(); // One hour later.
} // End of addHour.

// The example weekly calendar: the next 7 days, each with its sessions.
export function Calendar({ role }: { role: "parent" | "student" | "tutor" }) { // Takes the example dashboard.
  const week = role === "tutor" ? exampleWeek("You") : role === "student" ? exampleWeek().filter((s) => s.student_id === MIA) : exampleWeek(); // The sessions this dashboard sees.
  const today = localToday(); // Today's date in Adelaide.
  const days = Array.from({ length: 7 }, (_, i) => addDays(today, i)); // Today and the 6 days after.
  return ( // Shows:
    <Card title="Your week" description="Sessions for the next 7 days. The private calendar link adds them to your phone's calendar.">{/* a card: */}
      <ul className="divide-y divide-zinc-100 text-sm">{/* a list of days: */}
        {days.map((d) => { // for each day:
          const onDay = week.filter((s) => localDate(s.starts_at) === d); // its sessions,
          return <li key={d} className="flex flex-wrap gap-x-4 py-2 first:pt-0 last:pb-0"><span className="w-28 font-medium">{dayLabel(d)}</span><span className="text-zinc-700">{onDay.length ? onDay.map((s) => `${sessionWhen(s.starts_at).split(", ")[1]} ${s.student_name.split(" ")[0]}, ${s.subject}`).join("; ") : "No sessions"}</span></li>; // the day and its sessions.
        })}{/* End of the days. */}
      </ul>{/* End of the list. */}
      <p className="mt-4"><ExampleButton>Copy my calendar link</ExampleButton></p>{/* The calendar link button. */}
    </Card> // End of the card.
  ); // End of what is shown.
} // End of Calendar.

// The App guide for an example dashboard (the real guide's words).
export function Guide({ role }: { role: "parent" | "student" | "tutor" }) { // Takes the example dashboard.
  return <AppGuideView guide={getGuide(role)} query="" />; // The whole guide for that dashboard.
} // End of Guide.

// ----- Tutor -----

// The example Tutor Overview: the real Overview's showing part.
export function TutorHome() { // No inputs.
  return <TutorOverviewView data={exampleTutorOverview()} />; // The example tutor's week.
} // End of TutorHome.

// The example "Your students" page: only need-to-know details.
export function TutorStudents() { // No inputs.
  return ( // Shows:
    <Card title="Your students" description="Only the students you are matched with, and only what you need to know to teach them.">{/* a card: */}
      <ul className="divide-y divide-zinc-100 text-sm">{/* a list: */}
        {EXAMPLE_CHILDREN.map((c) => ( // for each student:
          <li key={c.id} className="space-y-1 py-4 first:pt-0 last:pb-0">{/* a row: */}
            <p className="font-medium">{c.full_name} · {c.year_level}</p>{/* the name and year level, */}
            <p className="text-zinc-600">Subjects with you: {c.subjects.join(", ")}</p>{/* what you teach them, */}
            <p className="text-zinc-600">Learning needs: {c.needs}</p>{/* their learning needs, */}
            <p className="flex flex-wrap gap-2 pt-2"><ExampleButton>Write session summary</ExampleButton><ExampleButton>Add a step</ExampleButton></p>{/* and the main buttons. */}
          </li> // End of the row.
        ))}{/* End of the students. */}
      </ul>{/* End of the list. */}
    </Card> // End of the card.
  ); // End of what is shown.
} // End of TutorStudents.

// The example "What you teach" page.
export function TutorTeaching() { // No inputs.
  return ( // Shows:
    <Card title="What you teach" description="CLG matches you with students by subject and year level.">{/* a card: */}
      <Table headings={["Subject", "Year levels"]}>{/* a table: */}
        {EXAMPLE_TEACHING.map((t) => <tr key={t.subject}><td>{t.subject}</td><td>{t.years}</td></tr>)}{/* each subject. */}
      </Table>{/* End of the table. */}
      <p className="mt-4"><ExampleButton>Add a subject</ExampleButton></p>{/* A button to add one. */}
    </Card> // End of the card.
  ); // End of what is shown.
} // End of TutorTeaching.

// The example "Child safety checks" page.
export function TutorChecks() { // No inputs.
  return ( // Shows:
    <Card title="Where you stand" description="You cannot be matched with students in a state until your checks for it are current.">{/* a card: */}
      <Table headings={["Check", "Expires", "Standing"]}>{/* a table: */}
        {exampleChecks().map((c) => <tr key={c.kind}><td>{checkName(c.kind)}</td><td>{c.expires_on ? shortDate(c.expires_on) : ""}</td><td>{STANDING[c.status] ?? c.status}</td></tr>)}{/* each check. */}
      </Table>{/* End of the table. */}
      <p className="mt-4"><ExampleButton>Add or renew a check</ExampleButton></p>{/* A button to add or renew one. */}
    </Card> // End of the card.
  ); // End of what is shown.
} // End of TutorChecks.

// The example "Hours and availability" page.
export function TutorHours() { // No inputs.
  return ( // Shows:
    <Card title="Your hours and availability" description="The times CLG can book you each week, and where.">{/* a card: */}
      <Table headings={["Day", "Time", "Where"]}>{/* a table: */}
        {EXAMPLE_AVAILABILITY.map((a) => <tr key={a.day}><td>{a.day}</td><td>{a.time}</td><td>{a.where}</td></tr>)}{/* each time. */}
      </Table>{/* End of the table. */}
      <p className="mt-4"><ExampleButton>Change availability</ExampleButton></p>{/* A button to change it. */}
    </Card> // End of the card.
  ); // End of what is shown.
} // End of TutorHours.

// The example "My Pay" page: last week's pay lines.
export function TutorPay() { // No inputs.
  return ( // Shows:
    <Card title="My Pay" description="Your hours from sessions and other work, for CLG to approve and pay weekly.">{/* a card: */}
      <Table headings={["Date", "What", "Hours"]}>{/* a table: */}
        {examplePayLines().map((l) => <tr key={l.date}><td>{shortDate(l.date)}</td><td>{l.what}</td><td>{l.hours}</td></tr>)}{/* each line. */}
      </Table>{/* End of the table. */}
      <p className="mt-4"><ExampleButton>Log other work</ExampleButton></p>{/* A button to log other work. */}
    </Card> // End of the card.
  ); // End of what is shown.
} // End of TutorPay.
