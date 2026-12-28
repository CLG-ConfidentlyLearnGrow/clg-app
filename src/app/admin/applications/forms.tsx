// Summary: the admin forms for one job application: the screening record
// (status, interview, referee checks, working with children check verified,
// notes), the interview score sheet, declining with a reason, and approving
// (which sends the invite for each role applied for).
//
"use client"; // Runs in the browser, so the forms can show their result straight away.

import { approveTutorApplication, declineTutorApplication, saveInterviewScores, saveTutorApplication } from "@/app/actions/tutor-applications"; // The server actions for applications.
import { ActionForm } from "@/components/action-form"; // The form that sends to a server action and shows its reply.
import { Field, Select, TextArea } from "@/components/ui"; // Form boxes and lists.
import { APPLY_ROLE_NAMES, DECLINE_REASONS, DECLINE_REASON_NAMES, SCORE_NAMES, interviewQuestionsFor, type ApplyRole } from "@/lib/tutor-applications"; // The reasons for declining, the score sheet questions and score words, and the role names.

// One saved interview score.
export type InterviewScore = { question_key: string; score: number; note: string }; // which question, its score, and the note.

// The parts of an application the screening form needs.
export type ScreeningRecord = {
  id: string; // the application's id,
  status: string; // where it's up to,
  interview_on: string | null; // interview date,
  interview_notes: string | null; // interview notes,
  referee_1_checked_on: string | null; // referee 1 checked,
  referee_2_checked_on: string | null; // referee 2 checked,
  referee_notes: string | null; // referee notes,
  wwcc_verified_on: string | null; // check verified,
  admin_notes: string | null; // other notes.
}; // End of the shape.

// The screening record form.
export function ScreeningForm({ app }: { app: ScreeningRecord }) {
  const decided = app.status === "approved" || app.status === "declined"; // Whether it has already been decided (the status cannot change then).
  return ( // Shows:
    <ActionForm action={saveTutorApplication} submitLabel="Save screening record">{/* a form that saves the record: */}
      <input type="hidden" name="id" value={app.id} />{/* the application's id, hidden, */}
      {decided ? ( // Already decided:
        <input type="hidden" name="status" value="shortlisted" /> // (the database keeps the decided status; this only fills the box)
      ) : ( // Still open:
        <Select label="Status" name="status" defaultValue={app.status === "new" ? "new" : app.status}>{/* the status list: */}
          <option value="new">New</option>{/* new, */}
          <option value="shortlisted">Shortlisted (interview and referee checks)</option>{/* shortlisted, */}
          <option value="withdrawn">Withdrawn (they pulled out or stopped replying)</option>{/* withdrawn. */}
        </Select> // End of the list.
      )}{/* End of the status. */}
      <div className="grid gap-4 sm:grid-cols-2">{/* two columns on wider screens: */}
        <Field label="Interview date" name="interview_on" type="date" defaultValue={app.interview_on ?? ""} />{/* interview date, */}
        <Field label="Working with children check verified on" name="wwcc_verified_on" type="date" defaultValue={app.wwcc_verified_on ?? ""} hint="Checked with the state's screening unit (in SA, the DHS Screening portal)." />{/* check verified, */}
      </div>{/* End of the columns. */}
      <TextArea label="Interview notes" name="interview_notes" rows={4} maxLength={4000} defaultValue={app.interview_notes ?? ""} hint="Anything not covered by the score sheet below." />{/* interview notes, */}
      <div className="grid gap-4 sm:grid-cols-2">{/* two columns on wider screens: */}
        <Field label="Referee 1 checked on" name="referee_1_checked_on" type="date" defaultValue={app.referee_1_checked_on ?? ""} />{/* referee 1, */}
        <Field label="Referee 2 checked on" name="referee_2_checked_on" type="date" defaultValue={app.referee_2_checked_on ?? ""} />{/* referee 2. */}
      </div>{/* End of the columns. */}
      <TextArea label="What the referees said" name="referee_notes" rows={4} maxLength={4000} defaultValue={app.referee_notes ?? ""} hint="Who you spoke to, when, and their answers, including the direct question about working with children." />{/* referee notes, */}
      <TextArea label="Other private notes" name="admin_notes" maxLength={4000} defaultValue={app.admin_notes ?? ""} />{/* other notes. */}
    </ActionForm> // End of the form.
  ); // End of what's shown.
} // End of ScreeningForm.

// The decline form: a reason, an optional note, and whether to email them.
export function DeclineForm({ id }: { id: string }) {
  return ( // Shows:
    <ActionForm action={declineTutorApplication} submitLabel="Decline">{/* a form that declines it: */}
      <input type="hidden" name="id" value={id} />{/* the application's id, hidden, */}
      <Select label="Reason (only admins see this)" name="reason" required defaultValue="">{/* the reason list: */}
        <option value="" disabled>Choose a reason</option>{/* a prompt, */}
        {DECLINE_REASONS.map((r) => <option key={r} value={r}>{DECLINE_REASON_NAMES[r]}</option>)}{/* and each reason. */}
      </Select>{/* End of the list. */}
      <TextArea label="Note (optional, private)" name="note" maxLength={1000} />{/* a note, */}
      <label className="flex items-start gap-2 text-sm">{/* the email choice: */}
        <input type="checkbox" name="send_email" defaultChecked className="mt-1" />{/* a tick box (ticked to start), */}
        <span>Email them a polite &ldquo;not this time&rdquo; (the reason is not included).</span>{/* and its words. */}
      </label>{/* End of the line. */}
    </ActionForm> // End of the form.
  ); // End of what's shown.
} // End of DeclineForm.

// The interview score sheet (Carla, 27 Dec 2026): the same questions, in the
// same order, for everyone applying for the same role, each scored 1 to 4
// with a note. A score of 1 on a child safety question (marked) means the
// person cannot be approved.
export function ScoreSheetForm({ id, roles, scores }: { id: string; roles: string[]; scores: InterviewScore[] }) {
  const saved = new Map(scores.map((x) => [x.question_key, x])); // The saved scores, by question.
  const questions = interviewQuestionsFor(roles); // The questions for the roles applied for.
  return ( // Shows:
    <ActionForm action={saveInterviewScores} submitLabel="Save scores">{/* a form that saves the scores: */}
      <input type="hidden" name="id" value={id} />{/* the application's id, hidden, */}
      <ol className="space-y-4">{/* the questions, numbered: */}
        {questions.map((q, i) => ( // each question:
          <li key={q.key} className="space-y-2 rounded-xl border border-zinc-200 p-3">{/* a bordered box: */}
            <p className="text-sm">{/* the question: */}
              <span className="font-semibold">{i + 1}. </span>{/* its number, */}
              {q.key.startsWith("cs_") && <span className="mr-1 rounded bg-amber-100 px-1.5 py-0.5 text-xs font-semibold text-amber-900">Child safety</span>}{/* a child safety mark, */}
              {q.for !== "shared" && <span className="mr-1 rounded bg-zinc-100 px-1.5 py-0.5 text-xs font-semibold text-zinc-700">{APPLY_ROLE_NAMES[q.for as ApplyRole]}</span>}{/* the role it is for, */}
              {q.text}{/* and its words. */}
            </p>{/* End of the question. */}
            <div className="grid gap-3 sm:grid-cols-[16rem_1fr]">{/* the score and note side by side on wider screens: */}
              <Select label="Score" name={`score_${q.key}`} defaultValue={String(saved.get(q.key)?.score ?? "")}>{/* the score: */}
                <option value="">Not scored yet</option>{/* not scored, */}
                {([4, 3, 2, 1] as const).map((n) => <option key={n} value={n}>{SCORE_NAMES[n]}</option>)}{/* or each score. */}
              </Select>{/* End of the score. */}
              <TextArea label="Note" name={`note_${q.key}`} rows={2} maxLength={1000} defaultValue={saved.get(q.key)?.note ?? ""} />{/* the note. */}
            </div>{/* End of the score and note. */}
          </li> // End of the box.
        ))}{/* End of the questions. */}
      </ol>{/* End of the list. */}
    </ActionForm> // End of the form.
  ); // End of what's shown.
} // End of ScoreSheetForm.

// The approve button (also used to send the invites again). For admin
// applications it asks which admin level to give.
// "levels" are the admin levels it can give, with their names (from the page,
// because the level names live in server-only code).
export function ApproveForm({ id, again, roles, levels }: { id: string; again: boolean; roles: string[]; levels: { value: string; label: string }[] }) {
  const admin = roles.includes("admin"); // Whether they applied for admin work.
  const named = roles.map((r) => APPLY_ROLE_NAMES[r as ApplyRole]?.toLowerCase() ?? r).join(" and "); // The roles in words, for example "tutoring and admin".
  return ( // Shows:
    <ActionForm action={approveTutorApplication} submitLabel={again ? "Send invite again" : "Approve and send invite"}>{/* a form that approves it: */}
      <input type="hidden" name="id" value={id} />{/* the application's id, hidden, */}
      {admin && ( // Admin applications: the level.
        <Select label="Admin level" name="admin_level" required defaultValue="">{/* the level list: */}
          <option value="" disabled>Choose a level</option>{/* a prompt, */}
          {levels.map((l) => <option key={l.value} value={l.value}>{l.label}</option>)}{/* each level. */}
        </Select> // End of the list.
      )}{/* End of the level. */}
      <p className="text-sm text-zinc-600">{/* a note: */}
        {again // Already approved:
          ? `Sends a fresh invite link for ${named} to their email. The old link stops working.` // says a new link goes,
          : `Needs the interview, both referee checks, and no score of 1 on a child safety question. They will get the usual invite link for ${named}. Once they join, they add their checks, which you confirm before they work with students.`}{/* otherwise what is needed and what happens. */}
        {admin ? " Only the owner can invite an admin." : ""}{/* who can invite admins. */}
      </p>{/* End of the note. */}
    </ActionForm> // End of the form.
  ); // End of what's shown.
} // End of ApproveForm.
