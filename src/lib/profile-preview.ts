// Summary: the made-up example information for the owner's preview of the
// Family and Student dashboards (Carla, 27 Dec 2026: "I don't have any
// children and I am not classed as a family ... BUT I still want
// visibility of these types of profiles even though I don't have them").
//
// Nothing here is in the database. The example family, children, tutors,
// sessions and invoices live only in this file and are shown only on the
// preview page, so they can never count as real people in lists, billing,
// matching, reports or emails, and no real family's details are shown.
// Session times are worked out from "now" each time, so the preview always
// shows a believable coming week.
//
import type { AttentionLine, OverviewSession } from "@/lib/home-overview"; // The shapes of an attention line and a session (for type checking only).
import type { Step } from "@/app/students/[id]/progress/roadmap"; // The shape of a roadmap step (for type checking only).
import type { ParentOverviewData, StudentOverviewData, TutorRow } from "@/app/home/family-overview"; // The shapes the Overviews show (for type checking only).
import { addDays, localToday, LOCAL_TIME_ZONE } from "@/lib/scheduling"; // Date helpers: add days to a date, today's date in Adelaide, and Adelaide's time zone.

// The example children's ids. They are plain words, not database ids, so
// they can never match a real record.
const MIA = "example-mia"; // The older example child (who also has her own login, for the Student preview).
const LEO = "example-leo"; // The younger example child.

// One example session, starting a number of days and hours from now.
function exampleSession(id: string, studentId: string, studentName: string, subject: string, tutorName: string, delivery: string, daysAhead: number, hour: number): OverviewSession { // Takes the session's details, which day ahead and the hour it starts.
  const day = addDays(localToday(), daysAhead); // The day it is on.
  const clock = `${String(hour).padStart(2, "0")}:00:00`; // The start time, for example "16:00:00".
  const summer = new Date(`${day}T${clock}+10:30`); // That time in Adelaide summer time,
  const hourThere = Number(summer.toLocaleString("en-AU", { hour: "numeric", hour12: false, timeZone: LOCAL_TIME_ZONE })); // and the hour it really is in Adelaide then.
  const start = hourThere === hour ? summer : new Date(`${day}T${clock}+09:30`); // Summer time if that is right, otherwise winter time.
  const end = new Date(start.getTime() + 60 * 60 * 1000); // Each example session is one hour long.
  return { id, status: "scheduled", student_id: studentId, student_name: studentName, tutor_id: "example-tutor", tutor_name: tutorName, subject, delivery, library_name: null, starts_at: start.toISOString(), ends_at: end.toISOString() }; // The session.
} // End of exampleSession.

// The example family's coming week: Mia twice, Leo once.
function exampleWeek(): OverviewSession[] { // No inputs: it is worked out from today.
  return [ // The sessions, soonest first:
    exampleSession("example-1", MIA, "Mia Example", "Mathematical Methods", "Alex Sample", "home", 1, 16), // Mia, tomorrow at 4pm, at home,
    exampleSession("example-2", LEO, "Leo Example", "English", "Sam Sample", "online", 2, 17), // Leo, in two days at 5pm, online,
    exampleSession("example-3", MIA, "Mia Example", "Chemistry", "Alex Sample", "home", 4, 16), // and Mia again in four days at 4pm.
  ]; // End of the sessions.
} // End of exampleWeek.

// The example tutor matches, in the same shape the database gives.
const TUTORS: TutorRow[] = [ // Each match:
  { student_id: MIA, subject: "Mathematical Methods", tutor: { account: { full_name: "Alex Sample" } } }, // Mia's maths tutor,
  { student_id: MIA, subject: "Chemistry", tutor: { account: { full_name: "Alex Sample" } } }, // Mia's chemistry tutor,
  { student_id: LEO, subject: "English", tutor: { account: { full_name: "Sam Sample" } } }, // and Leo's English tutor.
]; // End of the matches.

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
    kids: [ // the two children:
      { id: LEO, full_name: "Leo Example", year_level: "Year 7" }, // Leo, Year 7,
      { id: MIA, full_name: "Mia Example", year_level: "Year 11" }, // and Mia, Year 11.
    ], // End of the children.
    tutors: TUTORS, // their tutors,
    checked: [MIA], // CLG has checked Mia's details; Leo's are still being checked.
  }; // End of the information.
} // End of exampleParentOverview.

// The example invoice due dates for the Billing card: one due in a week.
export function exampleDueDates(): string[] { // No inputs: it is worked out from today.
  return [addDays(localToday(), 7)]; // One invoice, due in 7 days.
} // End of exampleDueDates.

// The example Student Overview: Mia, aged 16 with her own login, with two
// steps due this week.
export function exampleStudentOverview(): Omit<StudentOverviewData, "billing"> { // No inputs. The Billing card is added by the page (none: her parent pays).
  const today = localToday(); // Today's date in Adelaide.
  const steps: Step[] = [ // Her steps this week:
    { id: "example-step-1", target_id: null, title: "Finish the practice questions on derivatives", due_on: addDays(today, 2), source: "next_step", done_at: null, created_by: null }, // one from the last session note,
    { id: "example-step-2", target_id: null, title: "Read the chemistry summary sheet before your next session", due_on: addDays(today, 4), source: "plan", done_at: null, created_by: null }, // and one planned.
  ]; // End of the steps.
  return { // The information:
    onHold: false, // sessions are going ahead,
    studentId: MIA, // Mia's example record,
    next: exampleWeek().filter((s) => s.student_id === MIA), // only her own sessions (never her brother's),
    steps, // her steps,
    today, // today,
    updates: 1, // one new update from her tutor,
    attention: [], // nothing overdue, so "All caught up",
    tutors: TUTORS.filter((t) => t.student_id === MIA), // and only her own tutors.
  }; // End of the information.
} // End of exampleStudentOverview.

// Each dashboard's side menu, in words, with what each item is for. It
// follows the real menus in src/lib/dashboard-menu.ts (update both together).
export const PREVIEW_MENUS: Record<"parent" | "student", { label: string; what: string }[]> = { // dashboard -> its menu items:
  parent: [ // The Family menu:
    { label: "Overview", what: "The page shown here: a quick look at what needs the family." }, // Overview,
    { label: "Your children", what: "Each child's details, school, year level and learning needs." }, // Your children,
    { label: "Mia's learning, Leo's learning", what: "One item for each child: their goals, steps and progress." }, // one learning item per child,
    { label: "Sessions", what: "Bookings, session times to approve, cancellations and away dates." }, // Sessions,
    { label: "Weekly calendar", what: "The family's week at a glance, and a private calendar link." }, // Weekly calendar,
    { label: "Add a child", what: "Add another child to the family." }, // Add a child,
    { label: "Billing", what: "Only for the person or people who pay: plan, invoices and automatic payment." }, // Billing (payers only),
    { label: "App guide", what: "Step-by-step help for families." }, // and the App guide.
  ], // End of the Family menu.
  student: [ // The Student menu:
    { label: "Overview", what: "The page shown here: a quick look at what needs the student." }, // Overview,
    { label: "Your learning", what: "Their own goals, steps and progress (never a brother's or sister's)." }, // Your learning,
    { label: "Sessions", what: "Their own bookings, session times to approve and away dates." }, // Sessions,
    { label: "Weekly calendar", what: "Their week at a glance, and a private calendar link." }, // Weekly calendar,
    { label: "Billing", what: "Only for an adult learner who pays for themselves." }, // Billing (payers only),
    { label: "App guide", what: "Step-by-step help for students." }, // and the App guide.
  ], // End of the Student menu.
}; // End of PREVIEW_MENUS.
