// Summary: the "My Pay" page for tutors and staff: rates, logged hours and recent pay lines.
//
import { redirect } from "next/navigation"; // Sends the person to another page.
import { withdrawMyHours } from "@/app/actions/pay"; // The server action that takes back logged hours.
import { LogHoursForm } from "@/app/admin/billing/pay-forms"; // The form for logging hours.
import { DraftingForm } from "./drafting-form"; // The form for recording drafting feedback (Carla, 9 Dec 2026).
import { Button, Card, Empty, Table } from "@/components/ui"; // The button, card, "nothing yet" note and table.
import { DashboardFrame } from "@/components/dashboard-frame"; // The dashboard tabs and side menu around the page.
import { needsTwoStep, requireViewer } from "@/lib/auth"; // Checks two-step login, and makes sure someone is signed in.
import { dollars, plainDate } from "@/lib/billing/money"; // Money as dollars, and dates in words.
import { adelaideToday } from "@/lib/billing/run"; // Today's date in Adelaide.
import { workCategoryLabel } from "@/lib/billing/work-categories"; // The words for each kind of work outside sessions.
import { sessionWhen } from "@/lib/scheduling"; // Shows a session's day and time in words.
import { createClient } from "@/lib/supabase/server"; // Connects to the database as the signed-in person.

const KIND_LABELS: Record<string, string> = { // Each kind of pay line's words:
  session: "Session", // a session,
  late_cancel: "Late cancel", // a late cancellation,
  min_topup: "2 hr minimum top-up", // the 2 hr minimum top-up,
  admin: "Office admin", // office admin,
  tutoring_work: "Tutoring work", // tutoring work outside sessions,
  guaranteed: "Guaranteed hours top-up", // the guaranteed hours top-up.
  summary: "Session summary and planning", // 5 min summary plus 10 min planning the next session.
  penalty: "Penalty rate top-up (evenings, early mornings, weekends or public holidays)", // extra pay under the award (Carla, 18 Nov 2026).
  training: "Training", // compulsory or assigned training, for the time really spent.
  term_review: "Term review", // writing a term review CLG approved, 1 hour at the tutor rate.
  first_prep: "First-session preparation", // 30 minutes before a tutor's first session with a student, and the first each year (Carla, 3 Dec 2026).
}; // End of the list.

const hours = (m: number) => `${Math.round((m / 60) * 100) / 100} hr`; // Minutes written as hours, e.g. "1.5 hr".

// A tutor's or staff member's own pay: rates and the last 8 weeks of pay
// lines, as worked out from their sign on and sign off times.
export default async function MyPayPage({ searchParams }: PageProps<"/pay">) { // Reads the address's settings ("as" says which dashboard it was opened from).
  const viewer = await requireViewer(); // Makes sure someone is signed in, and gets who they are.
  if (!viewer.roles.includes("tutor") && !viewer.roles.includes("admin")) redirect("/dashboard"); // Not a tutor or admin: goes to the dashboard.
  if (needsTwoStep(viewer)) redirect("/mfa"); // Two-step login not set up: sends them to set it up.
  // My Pay is a tab on both the tutor and admin menus. Show it inside the
  // dashboard it was opened from (tutor first when not said).
  const { as } = await searchParams; // Which dashboard it was opened from, if said.
  const role = as === "admin" && viewer.roles.includes("admin") ? "admin" : viewer.roles.includes("tutor") ? "tutor" : "admin"; // The dashboard to show it in.
  const supabase = await createClient(); // Connects to the database.
  const today = adelaideToday(); // Today's date.
  const since = new Date(Date.parse(`${today}T00:00:00Z`) - 56 * 86400000).toISOString().slice(0, 10); // The date 8 weeks ago.
  const [pay, lines, settings, logs, due, noShows] = await Promise.all([ // Reads six things at once:
    supabase.from("billing_staff_pay").select("employment, school_rate_cents, tertiary_rate_cents, admin_rate_cents, guaranteed_weekly_minutes").eq("account_id", viewer.id).maybeSingle(), // their pay settings and rates,
    supabase // their pay lines:
      .from("billing_pay_lines") // (from the pay lines table)
      .select("id, work_date, kind, work_kind, minutes, rate_cents, amount_cents, note, status") // with their details,
      .eq("account_id", viewer.id) // for this person,
      .gte("work_date", since) // from the last 8 weeks,
      .order("work_date", { ascending: false }), // newest first;
    supabase.rpc("billing_casual_min_on"), // whether the casual 2 hr minimum applies;
    supabase // their logged hours:
      .from("billing_hour_logs") // (from the hour logs table)
      .select("id, work_date, minutes, note, status, review_note, work_type, source, work_category, achieved") // with their details, the kind of work and what was achieved,
      .eq("account_id", viewer.id) // for this person,
      .gte("work_date", since) // from the last 8 weeks,
      .order("work_date", { ascending: false }), // newest first;
    supabase.rpc("billing_hours_due_by", { p_day: today }), // when this week's hours are due,
    supabase.rpc("my_no_show_sessions"), // and their no-show and late-cancel sessions not yet logged (Carla, 18 Nov 2026).
  ]); // End of the reads.
  const noShowSessions = ((noShows.data ?? []) as { id: string; starts_at: string; student_first_name: string; subject: string; status: string }[]).map((n) => ({ // The sessions to choose from:
    id: n.id, // the session's id,
    label: `${sessionWhen(n.starts_at)}, ${n.student_first_name}, ${n.subject} (${n.status === "no_show" ? "no-show" : "late cancel"})`, // and its words, e.g. "Mon 17 Nov, 4:00pm, Cara, Maths (no-show)".
  })); // End of the sessions.
  const dueBy = (due.data as string | null) ?? null; // When this week's hours are due (if known).
  const logRows = logs.data ?? []; // The logged hours.
  const rows = lines.data ?? []; // The pay lines.
  const p = pay.data; // The pay settings.
  // Tutors log tutoring work; only admin staff can log office admin.
  const canTutor = viewer.roles.includes("tutor") && (p?.school_rate_cents != null || p?.tertiary_rate_cents != null); // True if they can log tutoring work (a tutor with a tutoring rate).
  const canAdmin = viewer.roles.includes("admin") && p?.admin_rate_cents != null; // True if they can log office admin (an admin with an admin rate).

  // Drafting feedback (Carla, 9 Dec 2026): the tutor's current students who
  // have drafting time this year, with the time left, read only for tutors.
  const draftingStudents: { id: string; name: string; left: number }[] = []; // The students to choose from.
  if (canTutor) { // Only for a tutor who can log tutoring work:
    const { data: mine } = await supabase // reads their students:
      .from("tutor_assignments") // (from the tutor assignments table)
      .select("student_id, starts_on, ends_on, student:students(full_name)") // with the dates and the student's name,
      .eq("tutor_id", viewer.id); // for this tutor.
    const current = ((mine ?? []) as unknown as { student_id: string; starts_on: string | null; ends_on: string | null; student: { full_name: string } | null }[]) // Their assignments,
      .filter((a) => (!a.starts_on || a.starts_on <= today) && (!a.ends_on || a.ends_on >= today)); // only the current ones.
    const ids = [...new Set(current.map((a) => a.student_id))]; // Each student once.
    await Promise.all( // Reads each student's balance at once:
      ids.map(async (id) => { // for each student:
        const { data } = await supabase.rpc("drafting_balance", { p_student: id }); // asks the database for the balance,
        const b = ((data ?? []) as { program_minutes: number; extra_minutes: number; left_minutes: number }[])[0]; // (one row, or none)
        if (b && b.program_minutes + b.extra_minutes > 0) { // If they have drafting time this year:
          draftingStudents.push({ id, name: current.find((a) => a.student_id === id)?.student?.full_name ?? "Student", left: Math.max(0, b.left_minutes) }); // keeps them with the time left.
        } // End of that check.
      }), // (end of each student)
    ); // (end of the reads)
    draftingStudents.sort((a, b) => a.name.localeCompare(b.name)); // By name.
  } // End of the drafting part.

  return ( // Shows:
    <DashboardFrame role={role} roles={viewer.roles} current="pay">{/* the dashboard tabs and menu, with My Pay open: */}
      <p className="text-sm text-zinc-600">Your pay from sessions and admin hours. CLG checks it in Xero before each pay run.</p>{/* a short explanation, */}
      <Card title="Your rates">{/* a card titled "Your rates": */}
        {p ? ( // if rates are set:
          <ul className="space-y-1 text-sm">{/* a list: */}
            <li>Employment: {p.employment.replace("_", "-")}</li>{/* employment type, */}
            {p.school_rate_cents != null && <li>School tutoring: {dollars(p.school_rate_cents)}/hr</li>}{/* the school tutoring rate, if set, */}
            {p.tertiary_rate_cents != null && <li>Tertiary and other tutoring: {dollars(p.tertiary_rate_cents)}/hr</li>}{/* the tertiary rate, if set, */}
            {p.admin_rate_cents != null && <li>Admin: {dollars(p.admin_rate_cents)}/hr</li>}{/* the admin rate, if set, */}
            {p.guaranteed_weekly_minutes != null && p.employment !== "casual" && ( // agreed weekly hours, for non-casual staff:
              <li>Agreed hours: {hours(p.guaranteed_weekly_minutes)} a week. If you work less in a pay period, CLG tops it up.</li> // with the top-up note.
            )}{/* End of agreed hours. */}
            {p.employment === "casual" && settings.data === true && <li>As a casual, you are paid at least 2 hr for each day you work.</li>}{/* The casual 2 hr minimum, if it applies. */}
          </ul> // End of the list.
        ) : ( // Otherwise:
          <Empty>CLG has not entered your pay rates yet.</Empty> // says rates aren't entered yet.
        )}{/* End of the choice. */}
      </Card>{/* End of the card. */}
      {(canTutor || canAdmin) && ( // If they can log hours:
        <Card title="Log hours" description={`Work outside sessions, with what you did and what you finished or achieved. Please log each pay week's hours by the day after the pay week ends${dueBy ? ` (this week's are due by ${plainDate(dueBy)})` : ""}. CLG approves them, then they are paid with your tutoring in the next pay run.`}>{/* a card titled "Log hours", with when they're due: */}
          <LogHoursForm today={today} canTutor={canTutor} canAdmin={canAdmin} noShowSessions={noShowSessions} />{/* the form for logging hours, with their no-show sessions to choose from, */}
          {logRows.length > 0 && ( // if they've logged any:
            <div className="mt-6">{/* a block: */}
              <Table headings={["Day", "What", "Hours", ""]}>{/* a table with these headings: */}
                {logRows.map((h) => ( // for each log:
                  <tr key={h.id}>{/* a row: */}
                    <td>{plainDate(h.work_date)}</td>{/* the day, */}
                    <td>{/* a cell: */}
                      {h.source === "guaranteed" ? "Guaranteed hours top-up" : h.source === "training" ? "Training" : (workCategoryLabel(h.work_category) ?? (h.work_type === "tutoring" ? "Tutoring work" : "Office admin"))}: {h.note}{/* the kind of work and the description, */}
                      {h.achieved && <span className="block text-zinc-600">Achieved: {h.achieved}</span>}{/* what they achieved (if written), */}
                      {h.status === "declined" && h.review_note ? ` (declined: ${h.review_note})` : ""}{/* and the reason if declined. */}
                    </td>{/* End of the cell. */}
                    <td>{hours(h.minutes)}</td>{/* The hours, */}
                    <td>{/* a cell: */}
                      {h.status === "submitted" && h.source !== "staff" ? ( // a top-up or training added by the app, waiting:
                        "Waiting for approval" // "Waiting for approval",
                      ) : h.status === "submitted" ? ( // other hours waiting:
                        <form action={withdrawMyHours} className="flex items-center gap-2">{/* a form that takes them back: */}
                          <input type="hidden" name="id" value={h.id} />{/* which log (hidden), */}
                          <span>Waiting for approval</span>{/* "Waiting for approval", */}
                          <Button type="submit">Take back</Button>{/* and a "Take back" button. */}
                        </form> // End of the form.
                      ) : h.status === "approved" ? ( // Approved:
                        h.work_category === "no_show_time" ? "Checked (paid with the session)" : "Approved" // "Checked" for no-show time (already paid), otherwise "Approved",
                      ) : ( // otherwise:
                        "Declined" // "Declined".
                      )}{/* End of the choice. */}
                    </td>{/* End of the cell. */}
                  </tr> // End of the row.
                ))}{/* End of the logs loop. */}
              </Table>{/* End of the table. */}
            </div> // End of the block.
          )}{/* End of the logs. */}
        </Card> // End of the card.
      )}{/* End of the hours part. */}
      {draftingStudents.length > 0 && ( // If they teach students with drafting time:
        <Card title="Drafting feedback" description="Record drafting feedback as you give it. It comes off the student's drafting time for the year and is added to your hours above for CLG to approve. If a student has no time left, their family can buy more in Billing.">{/* a card: */}
          <DraftingForm today={today} students={draftingStudents} />{/* the form. */}
        </Card> // End of the card.
      )}{/* End of the drafting part. */}
      <Card title="Last 8 weeks" description="If a time looks wrong, record the right end time on the session, or contact CLG.">{/* A card of the last 8 weeks' pay: */}
        {rows.length === 0 ? ( // if there's nothing:
          <Empty>No pay yet.</Empty> // says so.
        ) : ( // Otherwise:
          <Table headings={["Day", "What", "Hours", "Pay", ""]}>{/* a table with these headings: */}
            {rows.map((l) => ( // for each pay line:
              <tr key={l.id}>{/* a row: */}
                <td>{plainDate(l.work_date)}</td>{/* the day, */}
                <td>{/* a cell: */}
                  {KIND_LABELS[l.kind] ?? l.kind}{/* the kind of pay, */}
                  {l.note ? `: ${l.note}` : ""}{/* and the note, if any. */}
                </td>{/* End of the cell. */}
                <td>{l.kind === "penalty" ? "(in session)" : hours(l.minutes)}</td>{/* The hours (a penalty top-up has none of its own: the session line counts them), */}
                <td>{dollars(l.amount_cents)}</td>{/* the pay, */}
                <td>{l.status === "sent" ? "Sent to payroll" : "Waiting"}</td>{/* and whether it's gone to payroll. */}
              </tr> // End of the row.
            ))}{/* End of the loop. */}
          </Table> // End of the table.
        )}{/* End of the choice. */}
      </Card>{/* End of the card. */}
    </DashboardFrame> // End of the dashboard frame.
  ); // End of what's shown.
} // End of MyPayPage.
