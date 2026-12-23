// Summary: the "3. Tell CLG" form on the Child safety page (Carla's notes,
// 21 Dec 2026). It runs in the browser so parts can appear only when they
// are needed:
//   * "Is this about someone who works for CLG?" must be answered Yes or No.
//     Yes opens a search box and a list of CLG workers, and more than one
//     person can be chosen (up to five).
//   * "Which child is it about?" is a search box too, so a long list of
//     children is easy to use. The name and state boxes for a child who is
//     not listed only appear when "Someone not listed" is chosen.
// The server action and the database check every answer again.
//
"use client"; // Marks this file as code that runs in the browser (it needs to react to choices).

import { useState } from "react"; // React's helper for remembering choices on the page.
import { raiseConcern } from "@/app/actions/child-safety"; // The server action that saves the concern.
import { ActionForm } from "@/components/action-form"; // The form that sends to a server action and shows its reply.
import { Field, Select, TextArea } from "@/components/ui"; // The text box, drop-down and multi-line box.

// A child safety contact (the officer or the deputy).
type Contact = { full_name: string }; // only the name is needed here.

// A CLG worker who can be named in a concern.
export type ConcernWorker = { account_id: string; full_name: string; job: string }; // the account, the name and "Tutor" or "CLG staff".

// A child the person can choose.
export type ConcernChild = { id: string; full_name: string }; // the student's id and name.

// A state or territory for the "child not listed" drop-down.
export type ConcernState = { state: string; stateName: string }; // the short code and the full name.

// The most people one concern can name (the server action has the same limit).
const MOST_PEOPLE = 5; // five people.

// The style for a radio button or tick box, so they match the app's other fields.
const tick = "h-4 w-4 shrink-0 accent-teal-700"; // small, in CLG's teal.

// The style for a search box, matching the app's other text boxes.
const searchBox = "w-full rounded-lg border border-zinc-300 bg-white px-3 py-2.5 text-sm shadow-sm focus:border-brand focus:ring-2 focus:ring-teal-100 focus:outline-none"; // rounded, bordered, bronze outline when in use.

// True when a name matches what was typed (ignoring capitals and extra spaces).
function matches(name: string, typed: string): boolean { // Takes the name and the search words.
  const words = typed.trim().toLowerCase().split(/\s+/).filter(Boolean); // The typed words, in lower case, without blanks.
  const lower = name.toLowerCase(); // The name in lower case.
  return words.every((w) => lower.includes(w)); // A match when every typed word is somewhere in the name.
} // End of matches.

// Shows the concern form.
export function ConcernForm({ officer, deputy, workers, students, states }: { // The settings:
  officer: Contact; // the Child Safety Officer,
  deputy: Contact | undefined; // the deputy, if one is named,
  workers: ConcernWorker[]; // the CLG workers this person can name,
  students: ConcernChild[]; // the children this person can see,
  states: ConcernState[]; // and the states, for a child not listed.
}) { // End of the settings.
  const [aboutWorker, setAboutWorker] = useState<"" | "yes" | "no">(""); // The answer to "Is this about someone who works for CLG?" (blank until answered).
  const [picked, setPicked] = useState<string[]>([]); // The workers chosen so far (their account ids).
  const [workerSearch, setWorkerSearch] = useState(""); // What has been typed in the worker search box.
  const [child, setChild] = useState(""); // The child chosen: a student id, "other" for someone not listed, or blank.
  const [childSearch, setChildSearch] = useState(""); // What has been typed in the child search box.

  const shownWorkers = workers.filter((w) => matches(w.full_name, workerSearch)); // The workers that match the search.
  const shownStudents = students.filter((s) => matches(s.full_name, childSearch)); // The children that match the search.
  const pickedWorkers = workers.filter((w) => picked.includes(w.account_id)); // The chosen workers, with their names.
  const chosenChild = students.find((s) => s.id === child); // The chosen child, when it is a listed one.

  // Adds or removes one worker from the chosen list.
  function toggleWorker(id: string) { // Takes the worker's account id.
    setPicked((now) => (now.includes(id) ? now.filter((p) => p !== id) : now.length >= MOST_PEOPLE ? now : [...now, id])); // Removes them if chosen; otherwise adds them, unless five are already chosen.
  } // End of toggleWorker.

  return ( // Shows:
    <ActionForm action={raiseConcern} submitLabel="Send to CLG">{/* the form that sends the concern: */}
      <fieldset className="space-y-2">{/* the "who to send to" choice: */}
        <legend className="text-sm font-medium text-zinc-800">Who should get this?</legend>{/* its question, */}
        <label className="flex items-start gap-2 text-sm">{/* the officer option: */}
          <input type="radio" name="send_to" value="officer" defaultChecked className={`${tick} mt-0.5`} />{/* its radio button (chosen at the start), */}
          <span>{/* its words: */}
            <strong>{officer.full_name}</strong>, Child Safety Officer (usual choice){/* the officer's name and job. */}
          </span>{/* End of the words. */}
        </label>{/* End of the option. */}
        {deputy && ( // If a deputy is named:
          <label className="flex items-start gap-2 text-sm">{/* the deputy option: */}
            <input type="radio" name="send_to" value="deputy" className={`${tick} mt-0.5`} />{/* its radio button, */}
            <span>{/* its words: */}
              <strong>{deputy.full_name}</strong>, Deputy Child Safety Officer. Choose this if you cannot reach {officer.full_name}.{/* the deputy's name, job and when to choose them. */}
            </span>{/* End of the words. */}
          </label> // End of the option.
        )}{/* End of the deputy option. */}
        {deputy && ( // If a deputy is named, explains how naming a contact changes where it goes:
          <p className="text-xs text-zinc-600">{/* a small note: */}
            If you name {officer.full_name} below, it goes to {deputy.full_name} instead, and if you name{" "}
            {deputy.full_name} it goes to {officer.full_name}. If you name both, both get it.{/* the routing rule in words. */}
          </p> // End of the note.
        )}{/* End of the routing note. */}
      </fieldset>{/* End of the choice. */}

      <fieldset className="space-y-2">{/* the "is it about a CLG worker" question: */}
        <legend className="text-sm font-medium text-zinc-800">Is this about someone who works for CLG?</legend>{/* its question (must be answered), */}
        <label className="flex items-center gap-2 text-sm">{/* the "yes" option: */}
          <input type="radio" name="about_worker" value="yes" required checked={aboutWorker === "yes"} onChange={() => setAboutWorker("yes")} className={tick} />{/* its radio button, */}
          Yes{/* its words. */}
        </label>{/* End of the option. */}
        <label className="flex items-center gap-2 text-sm">{/* the "no" option: */}
          <input type="radio" name="about_worker" value="no" required checked={aboutWorker === "no"} onChange={() => setAboutWorker("no")} className={tick} />{/* its radio button, */}
          No{/* its words. */}
        </label>{/* End of the option. */}
        {aboutWorker === "yes" && ( // Only after "Yes": the list of workers.
          <div className="space-y-2 rounded-xl bg-zinc-50 p-4">{/* a shaded box: */}
            <p className="text-xs text-zinc-600">{/* the promise and how to use it: */}
              Search for the person or people it is about and tick them (up to {MOST_PEOPLE}). They will never see this
              concern or be told who raised it.{/* what to do and the promise. */}
            </p>{/* End of the note. */}
            <input type="search" value={workerSearch} onChange={(e) => setWorkerSearch(e.target.value)} placeholder="Type a name to search" aria-label="Search for a CLG worker" className={searchBox} />{/* the search box, */}
            {pickedWorkers.length > 0 && ( // If anyone is chosen, lists them:
              <p className="text-sm">{/* a line: */}
                <span className="font-medium">Chosen:</span> {pickedWorkers.map((w) => w.full_name).join(", ")}{/* their names, */}
              </p> // End of the line.
            )}{/* End of the chosen list. */}
            {picked.map((id) => <input key={id} type="hidden" name="about" value={id} />)}{/* the chosen people, sent with the form (kept even when the search hides them), */}
            <div className="max-h-56 space-y-1 overflow-y-auto rounded-lg border border-zinc-200 bg-white p-2">{/* a scrolling list: */}
              {shownWorkers.length === 0 && <p className="px-1 text-sm text-zinc-600">Nobody matches that search.</p>}{/* a note when nobody matches, */}
              {shownWorkers.map((w) => ( // for each matching worker:
                <label key={w.account_id} className="flex items-center gap-2 rounded px-1 py-0.5 text-sm hover:bg-zinc-50">{/* a tick box: */}
                  <input type="checkbox" checked={picked.includes(w.account_id)} onChange={() => toggleWorker(w.account_id)} disabled={!picked.includes(w.account_id) && picked.length >= MOST_PEOPLE} className={tick} />{/* its box (no name: the hidden fields above carry the choice), */}
                  <span>{w.full_name} <span className="text-zinc-500">({w.job})</span></span>{/* their name and job. */}
                </label> // End of the tick box.
              ))}{/* End of the loop. */}
            </div>{/* End of the scrolling list. */}
          </div> // End of the shaded box.
        )}{/* End of the "Yes" part. */}
      </fieldset>{/* End of the question. */}

      <fieldset className="space-y-2">{/* the danger question: */}
        <legend className="text-sm font-medium text-zinc-800">Is a child in immediate danger right now?</legend>{/* its question, */}
        <label className="flex items-center gap-2 text-sm">{/* the "yes" option: */}
          <input type="radio" name="immediate_danger" value="yes" required className={tick} />{/* its radio button, */}
          Yes{/* its words. */}
        </label>{/* End of the option. */}
        <label className="flex items-center gap-2 text-sm">{/* the "no" option: */}
          <input type="radio" name="immediate_danger" value="no" required className={tick} />{/* its radio button, */}
          No{/* its words. */}
        </label>{/* End of the option. */}
        <p className="rounded-lg bg-red-50 px-3 py-2 text-sm font-medium text-red-900">{/* a red reminder: */}
          If yes, stop and call 000 first. Come back to this form afterwards.{/* call 000 first. */}
        </p>{/* End of the reminder. */}
        <label className="flex items-center gap-2 text-sm">{/* the "I called 000" tick box: */}
          <input type="checkbox" name="called_000" className={tick} />{/* its box, */}
          I have called 000 about this{/* its words. */}
        </label>{/* End of the tick box. */}
      </fieldset>{/* End of the danger question. */}

      <fieldset className="space-y-2">{/* the "which child" choice: */}
        <legend className="text-sm font-medium text-zinc-800">Which child is it about?</legend>{/* its question, */}
        <input type="hidden" name="child" value={child} />{/* the chosen child, sent with the form, */}
        {students.length > 0 && ( // If they can see any children, a search box:
          <input type="search" value={childSearch} onChange={(e) => setChildSearch(e.target.value)} placeholder="Type a name to search" aria-label="Search for a child" className={searchBox} />
        )}{/* End of the search box. */}
        {chosenChild && <p className="text-sm"><span className="font-medium">Chosen:</span> {chosenChild.full_name}</p>}{/* the chosen child's name, so it stays clear even when the search hides them, */}
        <div className="max-h-56 space-y-1 overflow-y-auto rounded-lg border border-zinc-200 bg-white p-2">{/* a scrolling list: */}
          {students.length > 0 && shownStudents.length === 0 && <p className="px-1 text-sm text-zinc-600">Nobody matches that search.</p>}{/* a note when nobody matches, */}
          {shownStudents.map((s) => ( // for each matching child:
            <label key={s.id} className="flex items-center gap-2 rounded px-1 py-0.5 text-sm hover:bg-zinc-50">{/* a radio button: */}
              <input type="radio" name="child_pick" checked={child === s.id} onChange={() => setChild(s.id)} className={tick} />{/* its button, */}
              {s.full_name}{/* their name. */}
            </label> // End of the option.
          ))}{/* End of the loop. */}
          <label className="flex items-center gap-2 rounded px-1 py-0.5 text-sm hover:bg-zinc-50">{/* the "not listed" option, always shown last: */}
            <input type="radio" name="child_pick" checked={child === "other"} onChange={() => setChild("other")} className={tick} />{/* its button, */}
            Someone not listed{/* its words. */}
          </label>{/* End of the option. */}
        </div>{/* End of the scrolling list. */}
      </fieldset>{/* End of the choice. */}
      {child === "other" && ( // Only after "Someone not listed": the child's name and state.
        <div className="grid gap-4 rounded-xl bg-zinc-50 p-4 sm:grid-cols-2">{/* a shaded box: */}
          <Field label="Child's name (or a description)" name="child_name" required maxLength={200} />{/* the name box, */}
          <Select label="State or territory the child lives in" name="child_state" required defaultValue="">{/* the state drop-down: */}
            <option value="" disabled>Choose a state or territory</option>{/* a blank first option that cannot be picked, */}
            {states.map((s) => ( // for each state:
              <option key={s.state} value={s.state}>{s.stateName}</option> // an option with its name.
            ))}{/* End of the loop. */}
          </Select>{/* End of the drop-down. */}
        </div> // End of the shaded box.
      )}{/* End of the "not listed" part. */}

      <TextArea // the main box:
        label="What happened?" // its label,
        name="what_happened" // its name,
        required // must be filled in,
        minLength={10} // at least a sentence,
        maxLength={8000} // at most 8,000 letters,
        rows={6} // six lines tall,
        hint="What you saw, heard or were told, and when. Use the child's own words where you can. Facts only: please do not guess or investigate." // and what to write.
      />{/* End of the box. */}
      <Field label="When did it happen or when did you notice? (optional)" name="happened_on" type="date" />{/* the date box. */}

      <fieldset className="space-y-2">{/* the reporting-line question: */}
        <legend className="text-sm font-medium text-zinc-800">Have you reported this to the child protection line (step 2)?</legend>{/* its question, */}
        <label className="flex items-center gap-2 text-sm">{/* the "yes" option: */}
          <input type="radio" name="reported_to_line" value="yes" required className={tick} />{/* its radio button, */}
          Yes{/* its words. */}
        </label>{/* End of the option. */}
        <label className="flex items-center gap-2 text-sm">{/* the "not yet" option: */}
          <input type="radio" name="reported_to_line" value="no" required className={tick} />{/* its radio button, */}
          Not yet{/* its words. */}
        </label>{/* End of the option. */}
        <label className="flex items-center gap-2 text-sm">{/* the "not sure" option: */}
          <input type="radio" name="reported_to_line" value="not_sure" required className={tick} />{/* its radio button, */}
          Not sure whether it needs reporting{/* its words. */}
        </label>{/* End of the option. */}
      </fieldset>{/* End of the question. */}
      <Field label="Reference number from the line (if you have one)" name="line_reference" maxLength={100} />{/* the reference box. */}
    </ActionForm> // End of the form.
  ); // End of what is shown.
} // End of ConcernForm.
