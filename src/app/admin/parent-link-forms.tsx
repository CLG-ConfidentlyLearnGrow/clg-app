// Summary: admin forms and lists for parent links and possible double-up students.
//
"use client"; // Runs in the browser, so the forms can show their result straight away.

import { dismissDuplicate, linkParent, mergeStudents, unlinkParent } from "@/app/actions/parent-links"; // The server actions for these forms.
import { ActionForm } from "@/components/action-form"; // The form that sends to a server action and shows its reply.
import { Button, Empty, Field, FormMessage, Select } from "@/components/ui"; // The button, the "nothing yet" note, input box, message box and drop-down list.
import { initialFormState, type FormState } from "@/lib/forms"; // The empty starting reply, and the reply's shape.
import { useState, useTransition, type FormEvent, type ReactNode } from "react"; // Remembering the last reply, sending in the background, and the type for "anything that can be shown".

type StudentOption = { id: string; name: string; born: string | null }; // A student to choose: id, name and date of birth.

// A parent link as the database gives it.
export type ParentLinkRow = {
  student_id: string; // the student,
  student_name: string; // their name,
  parent_id: string; // the parent,
  parent_name: string; // their name,
  relationship: string; // the relationship,
  can_manage: boolean; // whether they can change details,
  confirmed: boolean; // and whether CLG has confirmed it.
}; // End of the shape.

// A pair of students that may be the same child.
export type DuplicateRow = {
  student_id: string; // the first student,
  full_name: string; // their name,
  date_of_birth: string | null; // date of birth,
  parents: string | null; // parents,
  added_at: string; // when added;
  other_student_id: string; // the second student,
  other_full_name: string; // their name,
  other_date_of_birth: string | null; // date of birth,
  other_parents: string | null; // parents,
  other_added_at: string; // when added.
}; // End of the shape.

// Writes a date of birth in words, or says there isn't one.
function born(date: string | null) {
  return date ? `born ${new Date(date).toLocaleDateString("en-AU", { timeZone: "Australia/Adelaide" })}` : "no date of birth yet"; // e.g. "born 3/5/2014" (the day in Adelaide).
} // End of born.

// When a row was added, as the day in Adelaide (CLG is based there), e.g. "3/1/2027".
function addedOn(iso: string) {
  return new Date(iso).toLocaleDateString("en-AU", { timeZone: "Australia/Adelaide" }); // The Adelaide day, whatever the viewer's own time zone.
} // End of addedOn.

// A button for one row of a list. Its reply is handed up to the list, which
// shows it above the rows: after a merge or a removed link the row itself
// disappears, so a message inside it would never be seen (test finding,
// 2 Jan 2027).
function RowAction({ action, label, onResult, children }: { // Takes:
  action: (prev: FormState, data: FormData) => Promise<FormState>; // the server action,
  label: string; // the button's words,
  onResult: (reply: FormState) => void; // where to hand the reply,
  children: ReactNode; // and the hidden fields and notes.
}) { // (end of the settings)
  const [pending, startTransition] = useTransition(); // Whether it is sending, and the way to send in the background.
  // Sends the row's fields to the action and hands back its reply.
  function onSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault(); // stops the browser's own send,
    const data = new FormData(event.currentTarget); // reads the fields,
    startTransition(async () => onResult(await replyFrom(action, data))); // sends them, and hands the reply to the list.
  } // End of onSubmit.
  return ( // Shows:
    <form onSubmit={onSubmit} className="space-y-2">{/* the form: */}
      {children}{/* the hidden fields and notes, */}
      <Button type="submit" busy={pending}>{pending ? "Please wait…" : label}</Button>{/* and the button (busy while sending). */}
    </form> // End of the form.
  ); // End of what's shown.
} // End of RowAction.

// Runs an action and always gives back a reply, even if the connection fails.
async function replyFrom(action: (prev: FormState, data: FormData) => Promise<FormState>, data: FormData): Promise<FormState> {
  try { // Tries:
    return await action(initialFormState, data); // the action's own reply,
  } catch { // and if it could not be reached:
    return { error: "We could not do that. Please try again." }; // a plain message.
  } // End of the try.
} // End of replyFrom.

// Link another parent or guardian to a student already in the app.
export function LinkParentForm({ students }: { students: StudentOption[] }) {
  if (students.length === 0) return <Empty>No students yet.</Empty>; // No students: says so.
  return ( // Shows:
    <ActionForm action={linkParent} submitLabel="Link parent">{/* a form that links the parent: */}
      <Select label="Student" name="student_id" required defaultValue="">{/* a drop-down of students: */}
        <option value="" disabled>{/* a blank first option that can't be picked: */}
          Choose…{/* "Choose…", */}
        </option>{/* (end of the option) */}
        {students.map((s) => ( // for each student:
          <option key={s.id} value={s.id}>{/* an option: */}
            {s.name} ({born(s.born)}){/* their name and date of birth. */}
          </option> // (end of the option)
        ))}{/* End of the loop. */}
      </Select>{/* End of the drop-down. */}
      <Field // The email box:
        label="Parent's or guardian's email" // its label,
        name="email" // its field name,
        type="email" // an email address,
        required // that must be filled in,
        hint="If they already have a CLG account (for example they are also a tutor), we use it. If not, we make one and send them a link." // and a hint about new and existing accounts.
      />{/* (end of the box) */}
      <Field // The name box:
        label="Their full name (only needed if they are new to CLG)" // its label,
        name="contact_name" // its field name,
        maxLength={200} // up to 200 characters,
        autoComplete="off" // no browser autofill.
      />{/* (end of the box) */}
      <Select label="Relationship to the student" name="relationship" required defaultValue="parent">{/* A drop-down of relationship: */}
        <option value="parent">Parent</option>{/* parent, */}
        <option value="guardian">Guardian</option>{/* guardian, */}
        <option value="carer">Carer</option>{/* carer, */}
        <option value="other">Other</option>{/* other. */}
      </Select>{/* End of the drop-down. */}
      <label className="flex items-start gap-2 text-sm">{/* A line holding: */}
        <input type="checkbox" name="can_manage" defaultChecked className="mt-1" />{/* a tick box (ticked to start), */}
        <span>{/* (the words:) */}
          Can change the student&apos;s details and bookings. Untick for someone who should only see progress (for example a
          parent a court order limits).{/* whether they can change details, or only see progress. */}
        </span>{/* (end of the words) */}
      </label>{/* End of the line. */}
    </ActionForm> // End of the form.
  ); // End of what's shown.
} // End of LinkParentForm.

// Every student's parents, with a way to remove a link made by mistake.
export function ParentLinkList({ rows }: { rows: ParentLinkRow[] }) {
  const [reply, setReply] = useState<FormState>(initialFormState); // The last reply (shown above the list).
  if (rows.length === 0) return <><FormMessage state={reply} /><Empty>No parent links yet.</Empty></>; // None: the last reply, and says so.
  const byStudent = new Map<string, ParentLinkRow[]>(); // The links grouped by student.
  for (const r of rows) byStudent.set(r.student_id, [...(byStudent.get(r.student_id) ?? []), r]); // Adds each link to its student's group.
  return ( // Shows:
    <>{/* (a group:) */}
    <FormMessage state={reply} />{/* the last reply (for example "Link removed."), */}
    <ul className="divide-y divide-zinc-100 text-sm">{/* a list: */}
      {[...byStudent.values()].map((links) => ( // for each student:
        <li key={links[0].student_id} className="py-3 first:pt-0 last:pb-0">{/* a list item: */}
          <p className="font-medium">{links[0].student_name}</p>{/* the student's name, */}
          <ul className="mt-1 space-y-2">{/* a list: */}
            {links.map((l) => ( // for each parent:
              <li key={l.parent_id} className="rounded-lg border border-zinc-200 p-3">{/* a bordered box: */}
                <p>{/* a line: */}
                  {l.parent_name} ({l.relationship}{/* the parent's name and relationship, */}
                  {l.can_manage ? "" : ", can only see"}{/* whether they can only see, */}
                  {l.confirmed ? "" : ", waiting for CLG"}){/* and whether CLG still has to confirm. */}
                </p>{/* End of the line. */}
                <details className="mt-1">{/* A section that opens when clicked: */}
                  <summary className="cursor-pointer text-xs text-teal-800 underline">Remove this link</summary>{/* its heading "Remove this link", */}
                  <div className="mt-2">{/* a block: */}
                    <RowAction action={unlinkParent} label="Remove link" onResult={setReply}>{/* a form that removes it (its reply shows above the list): */}
                      <input type="hidden" name="parent_id" value={l.parent_id} />{/* which parent (hidden), */}
                      <input type="hidden" name="student_id" value={l.student_id} />{/* which student (hidden), */}
                      <p className="text-xs text-zinc-600">{/* a small note: */}
                        {l.parent_name} will stop seeing {l.student_name}. Their account stays.{/* what removing does. */}
                      </p>{/* End of the note. */}
                    </RowAction>{/* End of the form. */}
                  </div>{/* End of the block. */}
                </details>{/* End of the section. */}
              </li> // End of the box.
            ))}{/* End of the parents loop. */}
          </ul>{/* End of the list. */}
        </li> // End of the list item.
      ))}{/* End of the students loop. */}
    </ul>{/* End of the list. */}
    </> // End of the group.
  ); // End of what's shown.
} // End of ParentLinkList.

// Students that look like the same child added twice.
export function DuplicateList({ rows }: { rows: DuplicateRow[] }) {
  const [reply, setReply] = useState<FormState>(initialFormState); // The last reply (shown above the list).
  if (rows.length === 0) return <><FormMessage state={reply} /><Empty>No possible double-ups.</Empty></>; // None: the last reply, and says so.
  return ( // Shows:
    <>{/* (a group:) */}
    <FormMessage state={reply} />{/* the last reply (for example "Merged."), */}
    <ul className="space-y-4 text-sm">{/* a list: */}
      {rows.map((d) => { // for each pair:
        const older = d.added_at <= d.other_added_at; // true if the first was added first.
        const keep = older // The one to keep (the older):
          ? { id: d.student_id, name: d.full_name } // the first,
          : { id: d.other_student_id, name: d.other_full_name }; // or the second.
        const remove = older // The one to remove (the newer):
          ? { id: d.other_student_id, name: d.other_full_name } // the second,
          : { id: d.student_id, name: d.full_name }; // or the first.
        return ( // Shows:
          <li key={`${d.student_id}-${d.other_student_id}`} className="rounded-xl border border-amber-200 bg-amber-50 p-4">{/* an amber box: */}
            <ol className="list-decimal space-y-1 pl-5">{/* a numbered list: */}
              <li>{/* the first student: */}
                <strong>{d.full_name}</strong>, {born(d.date_of_birth)}. Parents: {d.parents ?? "none"}. Added{" "}{/* name, date of birth, parents, and */}
                {addedOn(d.added_at)}.{/* when added (the day in Adelaide). */}
              </li>{/* (end of the first) */}
              <li>{/* The second student: */}
                <strong>{d.other_full_name}</strong>, {born(d.other_date_of_birth)}. Parents: {d.other_parents ?? "none"}.
                Added {addedOn(d.other_added_at)}.{/* when added (the day in Adelaide). */}
              </li>{/* (end of the second) */}
            </ol>{/* End of the list. */}
            <p className="mt-2 text-zinc-700">{/* A line: */}
              If this is the same child, merge them: the older profile is kept, every parent is linked to it, and the
              newer one is deleted. If the older one has no history yet but the newer one does (for example a tutor or
              bookings), keep the newer one instead. Check with the family first if you are not sure the second adult should see this
              child.{/* what merging does, and when to keep the newer one. */}
            </p>{/* End of the line. */}
            <div className="mt-3 flex flex-wrap gap-4">{/* A row of buttons: */}
              <RowAction action={mergeStudents} label="Same child: merge" onResult={setReply}>{/* a form that merges, keeping the older (its reply shows above the list): */}
                <input type="hidden" name="keep" value={keep.id} />{/* (the one to keep) */}
                <input type="hidden" name="remove" value={remove.id} />{/* (the one to remove) */}
              </RowAction>{/* End of the form. */}
              <RowAction action={mergeStudents} label="Same child: keep the newer one" onResult={setReply}>{/* A form that merges, keeping the newer: */}
                <input type="hidden" name="keep" value={remove.id} />{/* (the one to keep) */}
                <input type="hidden" name="remove" value={keep.id} />{/* (the one to remove) */}
              </RowAction>{/* End of the form. */}
              <RowAction action={dismissDuplicate} label="Different children" onResult={setReply}>{/* A form that marks them as different children: */}
                <input type="hidden" name="student_id" value={d.student_id} />{/* (the first) */}
                <input type="hidden" name="other_id" value={d.other_student_id} />{/* (the second) */}
              </RowAction>{/* End of the form. */}
            </div>{/* End of the row. */}
          </li> // End of the box.
        ); // End of what's shown for this pair.
      })}{/* End of the pairs loop. */}
    </ul>{/* End of the list. */}
    </> // End of the group.
  ); // End of what's shown.
} // End of DuplicateList.
