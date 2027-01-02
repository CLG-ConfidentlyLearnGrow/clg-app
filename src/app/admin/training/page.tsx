// Summary: the training admin page (owner and operations): the list of
// modules and a form to add one, everyone's progress and certification,
// the handbook pages, training settings, and set work for tutors (with a
// warning for tutors with less than 2 hr of set work ready).
//
import Link from "next/link"; // Links between pages.
import { DashboardFrame } from "@/components/dashboard-frame"; // The dashboard tabs and side menu around the page.
import { Card, Empty, Table, TextLink } from "@/components/ui"; // The card, "nothing yet" note, table and link style.
import { requireAdmin } from "@/lib/auth"; // Makes sure the person is a full admin.
import { plainDate } from "@/lib/billing/money"; // Dates in words.
import { adelaideToday } from "@/lib/billing/run"; // Today's date in Adelaide.
import { createClient } from "@/lib/supabase/server"; // Connects to the database as the signed-in person.
import { AUDIENCE_NAMES, CERT_NAMES, STAGE_NAMES, STATE_NAMES, STATE_STYLES, hrs, timeText, type Audience, type CertState, type Stage, type TrainingState } from "@/lib/training"; // Training words, colours and shapes.
import { HandbookForm, NewModuleForm, SettingsForm, TaskReviewForm } from "./forms"; // The admin forms.
import { AddSetWorkForm, CancelSetWorkButton } from "./set-work-forms"; // The set work forms.
import { TRAINING_SETUP_TABS } from "@/lib/menu-sub-tabs"; // This page's sub-tabs (shared with the side menu, Carla 20 Nov 2026).

// The page's sections.
const SECTIONS = TRAINING_SETUP_TABS; // This page's sub-tabs, from the shared list the side menu also uses (so the menu can show them from any page).

// One row of the progress table from the database.
type ProgressRow = { account_id: string; full_name: string; module_id: string; module_title: string; state: TrainingState; due_on: string | null; completed_on: string | null; expires_on: string | null }; // a person, a module, and where they're up to.
// A tutor with less than 2 hr of set work ready, from the database.
type ShortRow = { account_id: string; full_name: string; training_minutes: number; set_work_minutes: number; total_minutes: number }; // the tutor and their minutes ready.
// One piece of open set work.
type SetWorkRow = { id: string; account_id: string; title: string; details: string; minutes: number; due_on: string | null; set_at: string }; // what it is, who it is for, and when.
// One person's certification from the database.
type PersonRow = { account_id: string; full_name: string; is_tutor: boolean; is_admin: boolean; cert_state: CertState; certified_since: string | null; quarter_minutes: number; last_quarter_minutes: number; target_minutes: number; matching_held: boolean }; // a person and their certification.

// Shows the training admin page.
export default async function AdminTrainingPage({ searchParams }: PageProps<"/admin/training">) { // Reads the address's settings.
  const viewer = await requireAdmin(); // Only owner and operations admins.
  const params = await searchParams; // The address's settings.
  const section = SECTIONS.find((s) => s.id === params.section)?.id ?? "modules"; // The section asked for (modules by default).
  const supabase = await createClient(); // Connects to the database.
  const [mods, progress, people, pages, settings, attempts, readiness, tasks, shortRes, setWorkRes, questionRows] = await Promise.all([ // Reads eleven things at once:
    supabase.from("training_modules").select("id, title, audience, stage, required, holds_matching, minutes, status, position, version, training_lessons(count)").order("position").order("title"), // the modules (with lesson counts),
    supabase.rpc("training_progress"), // everyone's progress on compulsory modules,
    supabase.rpc("training_people"), // everyone's certification,
    supabase.from("handbook_pages").select("id, title, urgent, audience, status, position, updated_at").order("urgent", { ascending: false }).order("position").order("title"), // the handbook pages,
    supabase.from("training_settings").select("grace_days, quarter_minutes, video_max_mb, time_check_days").eq("id", true).maybeSingle(), // the settings,
    supabase.from("training_attempts").select("module_id, score, total").gte("created_at", new Date(Date.parse(`${adelaideToday()}T00:00:00Z`) - 90 * 86400000).toISOString()), // quiz tries in the last 90 days (86,400,000 ms is one day),
    supabase.rpc("training_job_readiness"), // each tutor's readiness for drafting, term reviews and study plans,
    supabase.from("training_task_submissions").select("id, account_id, module_id, answer, updated_at").eq("status", "submitted").order("updated_at"), // practice tasks waiting to be checked (oldest first),
    supabase.rpc("set_work_shortage"), // tutors with less than 2 hr of set work ready,
    supabase.from("tutor_set_work").select("id, account_id, title, details, minutes, due_on, set_at").eq("status", "set").order("set_at"), // open set work (oldest first),
    supabase.from("training_questions").select("module_id"), // and which module each quiz question is in (counted here: admins may not read the answer columns, so the database refuses a count of whole rows).
  ]); // End of the reads.
  const modules = (mods.data ?? []) as unknown as { id: string; title: string; audience: Audience; stage: Stage; required: boolean; holds_matching: boolean; minutes: number; status: string; position: number; version: number; training_lessons: { count: number }[] }[]; // The modules.
  const questionCount = new Map<string, number>(); // How many quiz questions each module has.
  for (const q of (questionRows.data ?? []) as { module_id: string }[]) questionCount.set(q.module_id, (questionCount.get(q.module_id) ?? 0) + 1); // Adds one for each question.
  const rows = (progress.data ?? []) as ProgressRow[]; // The progress rows.
  const persons = (people.data ?? []) as PersonRow[]; // The people.
  const overdue = rows.filter((r) => r.state === "overdue"); // Overdue rows.
  const ready = (readiness.data ?? []) as { account_id: string; job: string; missing: string[] }[]; // Who is ready for which job.
  const readyText = (pid: string) => { // A tutor's readiness in words:
    const jobs = ready.filter((r) => r.account_id === pid); // their rows,
    if (jobs.length === 0) return "-"; // not a tutor: nothing,
    const jobName: Record<string, string> = { drafting: "Drafting", term_review: "Term reviews", study_plan: "Study plans" }; // Each job's name in words.
    return jobs.map((r) => `${jobName[r.job] ?? r.job}: ${r.missing.length ? `not yet (${r.missing.join(", ")})` : "ready"}`).join(". "); // each job: ready, or what is missing.
  }; // End of readyText.
  const tries = (attempts.data ?? []) as { module_id: string; score: number; total: number }[]; // Quiz tries.
  const firstTryRate = (id: string) => { // How often a module's quiz is passed first time (roughly):
    const t = tries.filter((a) => a.module_id === id); // its tries,
    if (t.length === 0) return null; // none: nothing to show,
    return Math.round((t.filter((a) => a.score === a.total).length / t.length) * 100); // otherwise the share of tries with everything right.
  }; // End of firstTryRate.
  const s = settings.data ?? { grace_days: 28, quarter_minutes: 180, video_max_mb: 500, time_check_days: 0 }; // The settings (or the starting values).
  const short = (shortRes.data ?? []) as ShortRow[]; // Tutors short of set work.
  const openWork = (setWorkRes.data ?? []) as SetWorkRow[]; // Open set work.
  const tutors = persons.filter((p) => p.is_tutor).map((p) => ({ id: p.account_id, name: p.full_name })); // The tutors, for the "set work" form.
  const nameOf = (id: string) => persons.find((p) => p.account_id === id)?.full_name ?? "A tutor"; // A person's name from their id.
  const waitingTasks = (tasks.data ?? []) as { id: string; account_id: string; module_id: string; answer: string; updated_at: string }[]; // Practice tasks waiting to be checked.

  return ( // Shows:
    <DashboardFrame // the dashboard frame:
      role="admin" // the admin dashboard,
      roles={viewer.roles} // the person's roles,
      current="training-admin" // this page's tab open,
      sub={section} // on the open section,
      items={SECTIONS.map((x) => ({ ...x, href: `/admin/training?section=${x.id}`, count: x.id === "progress" ? overdue.length || undefined : x.id === "tasks" ? waitingTasks.length || undefined : x.id === "set-work" ? short.length || undefined : undefined }))} // with the sections under the tab (overdue, waiting tasks and tutors short of set work counted).
    >{/* (end of the frame's settings) */}
      {section === "modules" && ( // The modules section:
        <>{/* (a group:) */}
          <Card title="Training modules" description="Each module has lessons and a quiz (100% needed, unlimited tries). Drafts are only seen by admins. Retire a published module instead of deleting it, so its records stay.">{/* the list card: */}
            {modules.length === 0 ? <Empty>No modules yet. Add the first one below.</Empty> : ( // none: says so; otherwise:
              <Table headings={["Module", "For", "Time", "Lessons / questions", "Passed first try", "Status"]}>{/* a table: */}
                {modules.map((m) => { // each module:
                  const rate = firstTryRate(m.id); // its first-try pass rate,
                  return ( // a row:
                    <tr key={m.id}>{/* (the row) */}
                      <td><TextLink href={`/admin/training/${m.id}`}>{m.title}</TextLink><span className="block text-xs text-zinc-500">{STAGE_NAMES[m.stage]}{m.required ? " · Compulsory" : ""}{m.holds_matching ? " · Before new students" : ""}{m.version > 1 ? ` · Version ${m.version}` : ""}</span></td>{/* the name (linking to edit it) and its details, */}
                      <td>{AUDIENCE_NAMES[m.audience]}</td>{/* who it's for, */}
                      <td>{timeText(m.minutes)}</td>{/* its time, */}
                      <td>{m.training_lessons[0]?.count ?? 0} / {questionCount.get(m.id) ?? 0}</td>{/* how many lessons and questions, */}
                      <td>{rate === null ? "-" : `${rate}%`}</td>{/* how often the quiz is passed first time (low means a lesson may need rewriting), */}
                      <td className="capitalize">{m.status}</td>{/* and its status. */}
                    </tr> // End of the row.
                  ); // End of what's shown.
                })}{/* End of the modules. */}
              </Table> // End of the table.
            )}{/* End of the choice. */}
          </Card>{/* End of the list card. */}
          <Card title="Add a module" description="It starts as a draft. Add lessons and quiz questions, then publish it." collapsible defaultOpen={modules.length === 0}>{/* the add card: */}
            <NewModuleForm />{/* the form. */}
          </Card>{/* End of the add card. */}
        </> // End of the group.
      )}{/* End of the modules section. */}

      {section === "progress" && ( // The progress section:
        <>{/* (a group:) */}
          <Card title="Certification and holds" description={`CLG certified means all compulsory modules are done, plus ${hrs(s.quarter_minutes)} of training each quarter after that. "New matches held" means a safety module is overdue, so the tutor cannot take new students (their current students stay).`}>{/* the people card: */}
            {persons.length === 0 ? <Empty>No tutors or admin staff yet.</Empty> : ( // none: says so; otherwise:
              <Table headings={["Name", "Certification", "This quarter", "Last quarter", "New matches", "Ready for"]}>{/* a table: */}
                {persons.map((p) => ( // each person:
                  <tr key={p.account_id}>{/* a row: */}
                    <td>{p.full_name}<span className="block text-xs text-zinc-500">{[p.is_tutor && "Tutor", p.is_admin && "Admin"].filter(Boolean).join(", ")}</span></td>{/* their name and roles, */}
                    <td>{CERT_NAMES[p.cert_state]}{p.certified_since ? <span className="block text-xs text-zinc-500">since {plainDate(p.certified_since)}</span> : null}</td>{/* their certification, */}
                    <td>{hrs(p.quarter_minutes)} of {hrs(p.target_minutes)}</td>{/* this quarter's hours, */}
                    <td>{hrs(p.last_quarter_minutes)}</td>{/* last quarter's hours, */}
                    <td>{p.matching_held ? <span className="font-semibold text-red-800">Held</span> : p.is_tutor ? "OK" : "-"}</td>{/* whether new matches are held, */}
                    <td className="text-xs">{readyText(p.account_id)}</td>{/* and whether they are ready for drafting, term reviews and study plans. */}
                  </tr> // End of the row.
                ))}{/* End of the people. */}
              </Table> // End of the table.
            )}{/* End of the choice. */}
          </Card>{/* End of the people card. */}
          <Card title="Compulsory modules" description="Everyone's progress. Reminders go out automatically before things are due, and you are told about anything overdue.">{/* the progress card: */}
            {rows.length === 0 ? <Empty>No compulsory modules are published yet.</Empty> : ( // none: says so; otherwise:
              <Table headings={["Name", "Module", "Status", "Date"]}>{/* a table: */}
                {rows.map((r) => ( // each person and module:
                  <tr key={`${r.account_id}-${r.module_id}`}>{/* a row: */}
                    <td>{r.full_name}</td>{/* the person, */}
                    <td>{r.module_title}</td>{/* the module, */}
                    <td><span className={`rounded-full px-2 py-0.5 text-xs font-semibold ${STATE_STYLES[r.state]}`}>{STATE_NAMES[r.state]}</span></td>{/* where they're up to, */}
                    <td className="text-xs">{r.state === "done" || r.state === "renew_soon" ? `Done ${plainDate(r.completed_on)}${r.expires_on ? `, redo by ${plainDate(r.expires_on)}` : ""}` : r.due_on ? `Due ${plainDate(r.due_on)}` : "-"}</td>{/* and the relevant date. */}
                  </tr> // End of the row.
                ))}{/* End of the rows. */}
              </Table> // End of the table.
            )}{/* End of the choice. */}
          </Card>{/* End of the progress card. */}
        </> // End of the group.
      )}{/* End of the progress section. */}

      {section === "set-work" && ( // The set work section:
        <>{/* (a group:) */}
          <Card title="Tutors with less than 2 hr of set work" description="When a student does not come, or a family cancels with under 2 hours' notice, the tutor is paid for the session and works on set work instead: training modules still to do and any work set here. Keep at least 2 hr ready for every tutor, so nobody is paid to sit idle.">{/* the warning card: */}
            {short.length === 0 ? <Empty>Every active tutor has at least 2 hr of set work ready.</Empty> : ( // none: says so; otherwise:
              <Table headings={["Tutor", "Training to do", "Set work", "Total ready"]}>{/* a table: */}
                {short.map((r) => ( // each tutor:
                  <tr key={r.account_id}>{/* a row: */}
                    <td className="font-medium">{r.full_name}</td>{/* the tutor, */}
                    <td>{hrs(r.training_minutes)}</td>{/* their training still to do, */}
                    <td>{hrs(r.set_work_minutes)}</td>{/* their open set work, */}
                    <td className="font-semibold text-red-800">{hrs(r.total_minutes)}</td>{/* and the total, in red. */}
                  </tr> // End of the row.
                ))}{/* End of the tutors. */}
              </Table> // End of the table.
            )}{/* End of the choice. */}
          </Card>{/* End of the warning card. */}
          <Card title="Set work for a tutor" description="Tutoring admin work, such as making resources or tidying shared folders. The tutor sees it on their Training page and marks it done with a note. You can also assign a training module from Modules." collapsible defaultOpen={short.length > 0}>{/* the form card: */}
            <AddSetWorkForm tutors={tutors} tutorId={short[0]?.account_id} />{/* the form, starting on the shortest tutor. */}
          </Card>{/* End of the form card. */}
          <Card title="Set work still to do">{/* the open set work card: */}
            {openWork.length === 0 ? <Empty>No set work is open.</Empty> : ( // none: says so; otherwise:
              <Table headings={["Tutor", "Work", "Time", "Due", ""]}>{/* a table: */}
                {openWork.map((w) => ( // each piece:
                  <tr key={w.id}>{/* a row: */}
                    <td>{nameOf(w.account_id)}</td>{/* the tutor, */}
                    <td>{w.title}{w.details ? <span className="block text-xs text-zinc-500">{w.details}</span> : null}</td>{/* what it is, with details, */}
                    <td>{hrs(w.minutes)}</td>{/* how long, */}
                    <td>{w.due_on ? plainDate(w.due_on) : "-"}</td>{/* when it is due, */}
                    <td><CancelSetWorkButton id={w.id} /></td>{/* and a cancel button. */}
                  </tr> // End of the row.
                ))}{/* End of the set work. */}
              </Table> // End of the table.
            )}{/* End of the choice. */}
          </Card>{/* End of the open set work card. */}
        </> // End of the group.
      )}{/* End of the set work section. */}

      {section === "tasks" && ( // The practice tasks section:
        <Card title="Practice tasks to check" description="Written tasks from modules with a practice task (for example a mock session summary). Approve it, or send it back with what to change. The module is finished once the quiz is passed and the task is approved. You cannot check your own.">{/* the tasks card: */}
          {waitingTasks.length === 0 ? <Empty>Nothing waiting to be checked.</Empty> : ( // none: says so; otherwise:
            <div className="space-y-6">{/* the tasks, with space between: */}
              {waitingTasks.map((t) => ( // each task:
                <div key={t.id} className="space-y-3 rounded-xl border border-zinc-200 p-4">{/* a box: */}
                  <p className="text-sm font-medium">{persons.find((p) => p.account_id === t.account_id)?.full_name ?? "Someone"} · {modules.find((m) => m.id === t.module_id)?.title ?? "A module"}<span className="block text-xs font-normal text-zinc-500">Sent {plainDate(t.updated_at.slice(0, 10))}</span></p>{/* who, which module and when, */}
                  <p className="whitespace-pre-wrap rounded-lg bg-zinc-50 p-3 text-sm">{t.answer}</p>{/* what they wrote, */}
                  <TaskReviewForm submissionId={t.id} />{/* and the approve or send back form. */}
                </div> // End of the box.
              ))}{/* End of the tasks. */}
            </div> // End of the list.
          )}{/* End of the choice. */}
        </Card> // End of the card.
      )}{/* End of the practice tasks section. */}

      {section === "handbook" && ( // The handbook section:
        <>{/* (a group:) */}
          <Card title="Handbook pages" description="The go-to guide for tutors and staff. Pin the 'Something has happened' page so it shows at the top in red.">{/* the list card: */}
            {(pages.data ?? []).length === 0 ? <Empty>No pages yet.</Empty> : ( // none: says so; otherwise:
              <Table headings={["Page", "For", "Status", "Updated"]}>{/* a table: */}
                {(pages.data ?? []).map((p) => ( // each page:
                  <tr key={p.id}>{/* a row: */}
                    <td><Link href={`/admin/training/handbook/${p.id}`} className={`underline underline-offset-4 ${p.urgent ? "font-semibold text-red-800" : "text-teal-700"}`}>{p.title}</Link></td>{/* the heading (linking to edit it), */}
                    <td>{AUDIENCE_NAMES[p.audience as Audience]}</td>{/* who it's for, */}
                    <td className="capitalize">{p.status}</td>{/* its status, */}
                    <td className="text-xs">{plainDate(String(p.updated_at).slice(0, 10))}</td>{/* and when it was updated. */}
                  </tr> // End of the row.
                ))}{/* End of the pages. */}
              </Table> // End of the table.
            )}{/* End of the choice. */}
          </Card>{/* End of the list card. */}
          <Card title="Add a page" collapsible defaultOpen={(pages.data ?? []).length === 0}>{/* the add card: */}
            <HandbookForm />{/* the form. */}
          </Card>{/* End of the add card. */}
        </> // End of the group.
      )}{/* End of the handbook section. */}

      {section === "settings" && ( // The settings section:
        <Card title="Training settings">{/* the settings card: */}
          <SettingsForm graceDays={s.grace_days} quarterMinutes={s.quarter_minutes} videoMaxMb={s.video_max_mb} timeCheckDays={s.time_check_days} />{/* the form. */}
        </Card> // End of the card.
      )}{/* End of the settings section. */}
    </DashboardFrame> // End of the frame.
  ); // End of what's shown.
} // End of AdminTrainingPage.
