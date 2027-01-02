// Summary: the parts a person can tick in "Download your information", and
// the easy-to-read page that goes in the download (Carla, 28 Dec 2026).
//
// The database decides which tables belong to each part and which rows the
// person may see (see my_chosen_data_export). This file only gives each
// part its words, and turns the result into a page anyone can read or print.
import { tightTime } from "@/lib/adelaide-day"; // Writes times as "3:01am" (no space), like the rest of the app.

// The parts, in the order they are shown. The ids match the database.
export const EXPORT_PARTS = [ // Each part: its id, its name, and a short hint.
  { id: "profile", label: "Profile and account details", hint: "Your account, learner profiles, subjects, birth dates and agreements." }, // profile,
  { id: "sessions", label: "Sessions and bookings", hint: "Session times, bookings, changes and tutor matches." }, // sessions,
  { id: "summaries", label: "Session summaries and term reviews", hint: "What each session covered, plans for the next one, and term reviews." }, // summaries,
  { id: "own_uploads", label: "Work and reports you uploaded", hint: "School reports, marked work and samples uploaded by your family, with the files." }, // the family's uploads,
  { id: "tutor_uploads", label: "Documents tutors uploaded", hint: "Marked work, samples and session files your tutor added, with the files." }, // tutors' uploads,
  { id: "feedback", label: "Feedback you gave", hint: "Feedback forms, check-in answers and reflections you wrote." }, // feedback given,
  { id: "study_plan", label: "Study plan and goals", hint: "Year plans, goals, roadmaps and skill levels." }, // the study plan,
  { id: "messages", label: "Messages with CLG", hint: "Your help chats with the CLG team." }, // messages,
  { id: "billing", label: "Bills and payments", hint: "Invoices, payments and credits. Only the person who pays sees these." }, // billing,
  { id: "other", label: "Everything else", hint: "Anything else the app holds about you that you can see, such as notifications sent." }, // everything else.
] as const; // (fixed list)

export type ExportPartId = (typeof EXPORT_PARTS)[number]["id"]; // One of the part ids.
export const EXPORT_PART_IDS: string[] = EXPORT_PARTS.map((p) => p.id); // Just the ids, for checking what the browser sends.

// The parts that come with files, the folder each goes in, and where the files are kept.
export const FILE_SOURCES = [ // Each: the part, the table, the file store, and the folder in the download.
  { part: "own_uploads", table: "learning_evidence", bucket: "learning-evidence", folder: "Work and reports you uploaded" }, // the family's uploads,
  { part: "tutor_uploads", table: "learning_evidence", bucket: "learning-evidence", folder: "Documents tutors uploaded" }, // tutors' uploads,
  { part: "tutor_uploads", table: "session_note_files", bucket: "session-files", folder: "Documents tutors uploaded" }, // tutors' session files.
] as const; // (fixed list)

// The download as the database hands it back.
export type ExportRow = Record<string, unknown>; // One record: column name to value.
export type ChosenExport = { // The whole download:
  about: string; // what it is,
  made_at: string; // when it was made,
  account_id: string; // whose it is,
  parts_chosen: string[]; // the parts chosen,
  parts: Record<string, Record<string, ExportRow[]>>; // the information, by part then table,
  not_included: string[]; // and tables left out.
}; // End of the shape.

// Plain names for the tables people are most likely to see. Any other
// table gets its own name with the underscores turned into spaces.
const TABLE_LABELS: Record<string, string> = { // Table name to plain name:
  accounts: "Your account", // account,
  account_private: "Contact details", // contact details,
  parent_profiles: "Family profile", // family profile,
  families: "Family", // family,
  students: "Learners", // learners,
  student_birth_dates: "Birth dates", // birth dates,
  parent_student_links: "Who looks after each learner", // links,
  student_subjects: "Subjects", // subjects,
  student_places: "Where and when sessions can happen", // places,
  student_frameworks: "Curriculum followed", // curriculum,
  family_notes: "Notes from the family", // family notes,
  consent_records: "Agreements", // agreements,
  notice_settings: "Notification choices", // notification choices,
  privacy_requests: "Privacy requests", // privacy requests,
  sessions: "Sessions", // sessions,
  bookings: "Bookings", // bookings,
  session_notes: "Session summaries", // summaries,
  session_plans: "Plans for the next session", // next-session plans,
  student_reflections: "Learner reflections", // reflections,
  term_reviews: "Term reviews", // term reviews,
  learning_evidence: "Work and reports", // uploads,
  session_note_files: "Session files", // session files,
  feedback: "Feedback forms", // feedback,
  match_check_ins: "Check-in answers", // check-ins,
  year_plans: "Year plans", // year plans,
  year_plan_terms: "Focus for each term", // term focus,
  learning_goals: "Learning goals", // goals,
  roadmap_targets: "Roadmap targets", // roadmap targets,
  roadmap_steps: "Roadmap steps", // roadmap steps,
  help_chats: "Help chats", // help chats,
  help_messages: "Help chat messages", // messages,
  billing_invoices: "Invoices", // invoices,
  billing_invoice_lines: "Invoice lines", // invoice lines,
  billing_payments: "Payments", // payments,
  billing_credits: "Credits", // credits.
}; // End of the table names.

// Plain names for a few columns whose own names are unclear.
const COLUMN_LABELS: Record<string, string> = { // Column name to plain name:
  went_well: "What went well", // summaries,
  next_step: "Next step", // summaries,
  home_tip: "Tip for home", // summaries,
  no_show: "Recorded no-show", // summaries the app wrote for a no-show (Carla, 30 Dec 2026),
  what_was_hard: "What was hard", // reflections,
  what_i_will_try: "What I will try", // reflections,
  full_name: "Name", // names,
  starts_at: "Starts", // session start,
  ends_at: "Ends", // session end,
  body: "Message", // messages,
  file_type: "File type", // files.
}; // End of the column names.

// Turns a name like "session_notes" into "Session notes".
function humanise(name: string): string {
  const words = name.replace(/_/g, " ").trim(); // Underscores become spaces.
  return words.charAt(0).toUpperCase() + words.slice(1); // Capital first letter.
} // End of humanise.

// The plain name of a table.
export function tableLabel(table: string): string {
  return TABLE_LABELS[table] ?? humanise(table); // Its plain name, or its own name tidied up.
} // End of tableLabel.

// Keeps text safe to put in a web page (so names cannot break the page).
function escapeHtml(text: string): string {
  return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;"); // Swaps the four special characters.
} // End of escapeHtml.

// Whether a value is an internal id (these mean nothing to a person, so the
// easy-to-read page leaves them out; the data file keeps them).
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i; // The shape of an id.

// Writes one value the way a person reads it, Adelaide time for dates.
function plainValue(value: unknown): string {
  if (typeof value === "boolean") return value ? "Yes" : "No"; // True or false: Yes or No.
  if (typeof value === "number") return String(value); // A number as it is.
  if (typeof value === "string") { // Text:
    if (/^\d{4}-\d{2}-\d{2}$/.test(value)) { // a bare date:
      return new Date(`${value}T12:00:00+10:30`).toLocaleDateString("en-AU", { timeZone: "Australia/Adelaide", day: "numeric", month: "long", year: "numeric" }); // as "3 November 2026".
    } // (end of that)
    if (/^\d{4}-\d{2}-\d{2}T/.test(value)) { // a date and time:
      return tightTime(new Date(value).toLocaleString("en-AU", { timeZone: "Australia/Adelaide", day: "numeric", month: "long", year: "numeric", hour: "numeric", minute: "2-digit" })); // as "3 November 2026, 4:30pm".
    } // (end of that)
    return value; // Any other text as it is.
  } // (end of text)
  return JSON.stringify(value); // Lists and groups as written data.
} // End of plainValue.

// Makes the easy-to-read page that goes in the download.
// names: learner id to name. files: record id to its file's path in the download.
// missing: files that could not be added.
export function exportPage(data: ChosenExport, personName: string, names: Map<string, string>, files: Map<string, string>, missing: string[]): string {
  const parts: string[] = []; // The page's sections, built up below.
  for (const part of EXPORT_PARTS) { // For each part, in order:
    const tables = data.parts[part.id]; // its tables.
    if (!data.parts_chosen.includes(part.id)) continue; // Not chosen: leaves it out.
    const body: string[] = []; // The part's contents.
    for (const [table, rows] of Object.entries(tables ?? {})) { // For each table in it:
      body.push(`<h3>${escapeHtml(tableLabel(table))} (${rows.length})</h3>`); // a heading with how many records,
      for (const row of rows) { // and for each record:
        const lines: string[] = []; // its lines.
        for (const [column, value] of Object.entries(row)) { // For each value:
          if (value === null || value === "" || column === "file_path") continue; // Leaves out blanks and storage paths.
          if (column === "student_id" && typeof value === "string") { // The learner it is about:
            lines.push(`<dt>Learner</dt><dd>${escapeHtml(names.get(value) ?? "A learner")}</dd>`); // shown by name.
            continue; // (done with this value)
          } // (end of that)
          if (typeof value === "string" && UUID.test(value)) continue; // Leaves out other internal ids.
          lines.push(`<dt>${escapeHtml(COLUMN_LABELS[column] ?? humanise(column))}</dt><dd>${escapeHtml(plainValue(value))}</dd>`); // A line: plain name and plain value.
        } // (end of the values)
        const file = typeof row.id === "string" ? files.get(row.id) : undefined; // The record's file in the download (if any).
        if (file) lines.push(`<dt>File</dt><dd>In this download: ${escapeHtml(file)}</dd>`); // Says where to find it.
        body.push(`<dl>${lines.join("")}</dl>`); // Adds the record.
      } // (end of the records)
    } // (end of the tables)
    if (body.length === 0) body.push("<p class=\"none\">Nothing held for this part.</p>"); // Nothing found: says so.
    parts.push(`<section><h2>${escapeHtml(part.label)}</h2>${body.join("")}</section>`); // Adds the part's section.
  } // (end of the parts)

  const made = plainValue(data.made_at); // When it was made, in words.
  const missingNote = missing.length > 0 // If some files could not be added:
    ? `<p class="warn">These files could not be added: ${escapeHtml(missing.join(", "))}. Please download again, or send CLG a privacy request from Your privacy.</p>` // a note saying which, and what to do,
    : ""; // otherwise nothing.

  return `<!DOCTYPE html>
<html lang="en-AU">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Your CLG information</title>
<style>
body { font-family: Poppins, Arial, sans-serif; color: #414042; background: #ffffff; max-width: 860px; margin: 2rem auto; padding: 0 1rem; line-height: 1.5; }
h1 { color: #a8815b; }
h2 { border-bottom: 2px solid #a8815b; padding-bottom: .25rem; margin-top: 2.5rem; }
h3 { margin: 1.5rem 0 .5rem; font-size: 1rem; }
dl { display: grid; grid-template-columns: 12rem 1fr; gap: .25rem 1rem; background: #ede8e4; border-radius: .75rem; padding: .75rem 1rem; margin: 0 0 .75rem; break-inside: avoid; }
dt { font-weight: 600; }
dd { margin: 0; white-space: pre-wrap; overflow-wrap: anywhere; }
.none, .small { color: #6b6b6b; }
.warn { background: #fdecea; border-radius: .75rem; padding: .75rem 1rem; }
</style>
</head>
<body>
<h1>Your CLG information</h1>
<p>Made for ${escapeHtml(personName)} on ${escapeHtml(made)} (Adelaide time).</p>
<p>This page shows the parts you chose, in plain words. The file <strong>your-information.json</strong> in the same download holds the same information as data, which another service can read. Any documents are in the <strong>files</strong> folder.</p>
<p class="small">To print this page or save it as a PDF, open it in a web browser and choose Print. Keep it somewhere safe: it holds personal details.</p>
${missingNote}
${parts.join("\n")}
<p class="small">${escapeHtml(data.about)}</p>
</body>
</html>
`; // Hands back the whole page.
} // End of exportPage.
