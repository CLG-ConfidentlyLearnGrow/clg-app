// Summary: the made-up example information for the example Family, Student
// and Tutor profiles (Carla, 27 Dec 2026: "I still want visibility of these
// types of profiles even though I don't have them"; 30 Dec 2026: "Please
// make a mock family and student profile on my account. And please do the
// same for Emma's (also include a mock tutor account on Emma's as well)").
//
// Nothing here is in the database. The example family, children, tutors,
// sessions, invoices and pay live only in this file and are shown only on
// the example pages (src/app/example), so they can never count as real
// people in lists, matching, billing, Stripe, Xero, pay, reports, menu
// numbers, emails, pop-ups or child safety flags, and no real family's
// details are shown. Session times are worked out from "now" each time, so
// the example always shows a believable coming week.
//
import type { AttentionLine, OverviewSession } from "@/lib/home-overview"; // The shapes of an attention line and a session (for type checking only).
import type { Step } from "@/app/students/[id]/progress/roadmap"; // The shape of a roadmap step (for type checking only).
import type { ParentOverviewData, StudentOverviewData, TutorRow } from "@/app/home/family-overview"; // The shapes the family Overviews show (for type checking only).
import type { CheckStatus, TutorOverviewData } from "@/app/home/tutor-overview"; // The shapes the tutor Overview shows (for type checking only).
import { addDays, localToday, LOCAL_TIME_ZONE } from "@/lib/scheduling"; // Date helpers: add days to a date, today's date in Adelaide, and Adelaide's time zone.

// The example children's ids. They are plain words, not database ids, so
// they can never match a real record.
export const MIA = "example-mia"; // The older example child (who also has her own login, for the Student example).
export const LEO = "example-leo"; // The younger example child.

// The example children, with the details a family enters.
export const EXAMPLE_CHILDREN = [ // Each child:
  { id: MIA, first: "Mia", full_name: "Mia Example", year_level: "Year 11", school: "Example Secondary College", needs: "Gets anxious before tests; likes worked examples first.", subjects: ["Mathematical Methods", "Chemistry"] }, // Mia, Year 11,
  { id: LEO, first: "Leo", full_name: "Leo Example", year_level: "Year 7", school: "Example Primary School", needs: "None given.", subjects: ["English"] }, // and Leo, Year 7.
] as const; // End of the children.

// The date of the nth weekday (Monday to Friday) after today, so the
// example never shows a weekend session.
function weekdayAhead(n: number): string { // Takes which weekday ahead (1 is the next one).
  let day = localToday(); // Starts from today in Adelaide.
  for (let found = 0; found < n; ) { // Until the nth weekday is found:
    day = addDays(day, 1); // moves to the next day,
    const weekday = new Date(`${day}T00:00:00Z`).getUTCDay(); // which day of the week it is (0 Sunday, 6 Saturday),
    if (weekday !== 0 && weekday !== 6) found += 1; // and counts it if it is Monday to Friday.
  } // End of the search.
  return day; // The date found.
} // End of weekdayAhead.

// One example session, on the nth weekday ahead at an hour of the day in
// Adelaide.
function exampleSession(id: string, studentId: string, studentName: string, subject: string, tutorName: string, delivery: string, daysAhead: number, hour: number): OverviewSession { // Takes the session's details, which weekday ahead and the hour it starts.
  const day = weekdayAhead(daysAhead); // The day it is on.
  const clock = `${String(hour).padStart(2, "0")}:00:00`; // The start time, for example "16:00:00".
  const summer = new Date(`${day}T${clock}+10:30`); // That time in Adelaide summer time,
  const hourThere = Number(summer.toLocaleString("en-AU", { hour: "numeric", hour12: false, timeZone: LOCAL_TIME_ZONE })); // and the hour it really is in Adelaide then.
  const start = hourThere === hour ? summer : new Date(`${day}T${clock}+09:30`); // Summer time if that is right, otherwise winter time.
  const end = new Date(start.getTime() + 60 * 60 * 1000); // Each example session is one hour long.
  return { id, status: "scheduled", student_id: studentId, student_name: studentName, tutor_id: "example-tutor", tutor_name: tutorName, subject, delivery, library_name: null, starts_at: start.toISOString(), ends_at: end.toISOString() }; // The session.
} // End of exampleSession.

// The example family's coming week: Mia twice, Leo once. "tutorName" is
// who teaches them ("you" in the Tutor example, where the viewer is the tutor).
export function exampleWeek(tutorName?: string): OverviewSession[] { // Takes the tutor's name to show, if not the usual ones.
  return [ // The sessions, soonest first:
    exampleSession("example-1", MIA, "Mia Example", "Mathematical Methods", tutorName ?? "Alex Sample", "home", 1, 16), // Mia, on the next weekday at 4pm, at home,
    exampleSession("example-2", LEO, "Leo Example", "English", tutorName ?? "Sam Sample", "online", 2, 17), // Leo, the weekday after at 5pm, online,
    exampleSession("example-3", MIA, "Mia Example", "Chemistry", tutorName ?? "Alex Sample", "home", 4, 16), // and Mia again on the fourth weekday at 4pm.
  ]; // End of the sessions.
} // End of exampleWeek.

// The example tutor matches, in the same shape the database gives.
const TUTORS: TutorRow[] = [ // Each match:
  { student_id: MIA, subject: "Mathematical Methods", tutor: { account: { full_name: "Alex Sample" } } }, // Mia's maths tutor,
  { student_id: MIA, subject: "Chemistry", tutor: { account: { full_name: "Alex Sample" } } }, // Mia's chemistry tutor,
  { student_id: LEO, subject: "English", tutor: { account: { full_name: "Sam Sample" } } }, // and Leo's English tutor.
]; // End of the matches.

// The tutors matched with one example child.
export function exampleTutorsOf(studentId: string): TutorRow[] { // Takes the child's id.
  return TUTORS.filter((t) => t.student_id === studentId); // Only that child's tutors.
} // End of exampleTutorsOf.

// The example Family Overview: a parent who pays, with two children, one
// session time to approve and one child's details still being checked.
export function exampleParentOverview(): Omit<ParentOverviewData, "billing"> { // No inputs. The Billing card is added by the page.
  return { // The information:
    onHold: false, // sessions are going ahead,
    next: exampleWeek(), // the coming week,
    timesToApprove: 1, // one session time waiting for their yes,
    updates: 2, // two new updates from tutors,
    attention: [ // what needs them now (the same words the real Overview uses):
      { id: "sessions", count: 1, label: "Sessions", detail: "Session times to answer, notices to read, or bookings to check.", href: "/schedule?as=parent" }, // a session time to answer,
      { id: "children", count: 1, label: "Your children", detail: "Children's details to finish.", href: "/dashboard/parent?section=children" }, // details to finish,
    ] satisfies AttentionLine[], // (checked against the real line shape)
    kids: EXAMPLE_CHILDREN.map((c) => ({ id: c.id, full_name: c.full_name, year_level: c.year_level })), // the two children,
    tutors: TUTORS, // their tutors,
    checked: [MIA], // CLG has checked Mia's details; Leo's are still being checked.
  }; // End of the information.
} // End of exampleParentOverview.

// The example invoice due dates for the Billing card: one due in a week.
export function exampleDueDates(): string[] { // No inputs: it is worked out from today.
  return [addDays(localToday(), 7)]; // One invoice, due in 7 days.
} // End of exampleDueDates.

// The example roadmap steps for Mia this week.
export function exampleSteps(): Step[] { // No inputs: it is worked out from today.
  const today = localToday(); // Today's date in Adelaide.
  return [ // Her steps this week:
    { id: "example-step-1", target_id: null, title: "Finish the practice questions on derivatives", due_on: addDays(today, 2), source: "next_step", done_at: null, created_by: null }, // one from the last session note,
    { id: "example-step-2", target_id: null, title: "Read the chemistry summary sheet before your next session", due_on: addDays(today, 4), source: "plan", done_at: null, created_by: null }, // and one planned.
  ]; // End of the steps.
} // End of exampleSteps.

// The example Student Overview: Mia, aged 16 with her own login, with two
// steps due this week.
export function exampleStudentOverview(): Omit<StudentOverviewData, "billing"> { // No inputs. The Billing card is added by the page (none: her parent pays).
  return { // The information:
    onHold: false, // sessions are going ahead,
    studentId: MIA, // Mia's example record,
    next: exampleWeek().filter((s) => s.student_id === MIA), // only her own sessions (never her brother's),
    steps: exampleSteps(), // her steps,
    today: localToday(), // today,
    updates: 1, // one new update from her tutor,
    attention: [], // nothing overdue, so "All caught up",
    tutors: exampleTutorsOf(MIA), // and only her own tutors.
  }; // End of the information.
} // End of exampleStudentOverview.

// The example goals for each child, on CLG's 4-step scale.
export const EXAMPLE_GOALS: Record<string, { goal: string; level: string }[]> = { // child id -> goals:
  [MIA]: [ // Mia's goals:
    { goal: "Differentiate polynomial and exponential functions", level: "Developing" }, // a maths goal,
    { goal: "Balance chemical equations without prompts", level: "Secure" }, // and a chemistry goal.
  ], // End of Mia's goals.
  [LEO]: [ // Leo's goals:
    { goal: "Write a clear topic sentence for each paragraph", level: "Beginning" }, // an English goal.
  ], // End of Leo's goals.
}; // End of EXAMPLE_GOALS.

// The example session summaries for each child (what the tutor wrote).
export const EXAMPLE_SUMMARIES: Record<string, { subject: string; daysAgo: number; points: string[]; next: string }[]> = { // child id -> summaries:
  [MIA]: [ // Mia's last summary:
    { subject: "Mathematical Methods", daysAgo: 6, points: ["Revised the chain rule", "Worked through four exam-style questions", "Was more confident by the end"], next: "Finish the practice questions on derivatives" }, // her maths session,
  ], // End of Mia's summaries.
  [LEO]: [ // Leo's last summary:
    { subject: "English", daysAgo: 5, points: ["Planned a persuasive piece", "Wrote two paragraphs with clear topic sentences"], next: "Read one newspaper opinion piece and underline its main argument" }, // his English session.
  ], // End of Leo's summaries.
}; // End of EXAMPLE_SUMMARIES.

// The example invoices for the Family Billing page.
export function exampleInvoices(): { number: string; issued: string; due: string; total: string; status: string }[] { // No inputs: dates are worked out from today.
  const today = localToday(); // Today's date in Adelaide.
  return [ // The invoices, newest first:
    { number: "EX-0003", issued: addDays(today, -3), due: addDays(today, 7), total: "$570.00", status: "To pay" }, // one to pay,
    { number: "EX-0002", issued: addDays(today, -31), due: addDays(today, -21), total: "$570.00", status: "Paid" }, // and two already paid.
    { number: "EX-0001", issued: addDays(today, -59), due: addDays(today, -49), total: "$475.00", status: "Paid" }, // (the first one)
  ]; // End of the invoices.
} // End of exampleInvoices.

// The example Tutor Overview: the viewer tutors Mia and Leo, with one check
// due to renew and plans for two of the coming sessions.
export function exampleTutorOverview(): TutorOverviewData { // No inputs.
  const next = exampleWeek("You"); // The coming week, taught by the viewer.
  return { // The information:
    next, // their coming sessions,
    studentCount: 2, // two students,
    checks: exampleChecks(), // their checks,
    attention: [ // what needs them now (the same words the real Overview uses):
      { id: "students", count: 1, label: "Your students", detail: "Session notes, term reviews or family uploads to look at.", href: "/dashboard/tutor?section=students" }, // a session note to write,
      { id: "checks", count: 1, label: "Child safety checks", detail: "Child safety checks missing, expired or due to renew.", href: "/dashboard/tutor?section=checks" }, // and a check to renew.
    ] satisfies AttentionLine[], // (checked against the real line shape)
    focusBySession: new Map([[next[0].id, "Chain rule exam questions"], [next[1].id, "Persuasive writing: paragraph structure"]]), // plans for the first two sessions.
  }; // End of the information.
} // End of exampleTutorOverview.

// The example tutor's child safety checks: SA screening current, one
// training course due to renew.
export function exampleChecks(): CheckStatus[] { // No inputs: dates are worked out from today.
  const today = localToday(); // Today's date in Adelaide.
  return [ // The checks:
    { kind: "wwcc_sa", expires_on: addDays(today, 900), status: "current" }, // SA Working With Children Check, current,
    { kind: "rrhan_ec_fundamentals", expires_on: addDays(today, 40), status: "expiring_soon" }, // RRHAN-EC Fundamentals, due to renew,
    { kind: "first_aid", expires_on: addDays(today, 500), status: "current" }, // and first aid, current.
  ]; // End of the checks.
} // End of exampleChecks.

// What the example tutor teaches, with year levels.
export const EXAMPLE_TEACHING = [ // Each subject:
  { subject: "Mathematical Methods", years: "Years 11 to 12" }, // Methods,
  { subject: "Chemistry", years: "Years 11 to 12" }, // Chemistry,
  { subject: "English", years: "Years 5 to 10" }, // and English.
] as const; // End of the subjects.

// The example tutor's weekly availability.
export const EXAMPLE_AVAILABILITY = [ // Each time:
  { day: "Monday", time: "3:30pm to 6:30pm", where: "At home or online" }, // Monday afternoons,
  { day: "Wednesday", time: "4:00pm to 7:00pm", where: "Online" }, // Wednesday afternoons,
  { day: "Thursday", time: "3:30pm to 6:30pm", where: "At home or online" }, // and Thursday afternoons.
] as const; // End of the times.

// The example tutor's pay lines for the last week.
export function examplePayLines(): { date: string; what: string; hours: string }[] { // No inputs: dates are worked out from today.
  const today = localToday(); // Today's date in Adelaide.
  return [ // The lines:
    { date: addDays(today, -6), what: "Mia Example, Mathematical Methods (with 15 min summary and planning)", hours: "1.25 hr" }, // Mia's session,
    { date: addDays(today, -5), what: "Leo Example, English (with 15 min summary and planning)", hours: "1.25 hr" }, // Leo's session,
    { date: addDays(today, -3), what: "Mia Example, Chemistry (with 15 min summary and planning)", hours: "1.25 hr" }, // and Mia's chemistry session.
  ]; // End of the lines.
} // End of examplePayLines.
