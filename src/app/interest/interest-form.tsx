// Summary: the public "Register tutoring interest" form (Carla, 12 Dec 2026).
// No account is needed. It asks who is filling it in, their contact details,
// a few details for each learner (up to four, with extra learners removable),
// when they would like to start, what they are interested in, and how they
// heard about CLG. It keeps everything typed if there is a problem, and shows
// a thank-you note with next steps once the enquiry is sent.
//
"use client"; // Runs in the browser, so the form can add learner rows and show the reply.

import { useState, useTransition, type FormEvent } from "react"; // React's memory, busy-state and form event helpers.
import { submitTutoringEnquiry } from "@/app/actions/tutoring-enquiries"; // The server action that saves the enquiry.
import { StateSelect } from "@/components/state-select"; // A list to pick the state.
import { BusyButton, Field, FormMessage, Select, SubHeading, TextArea, TextLink } from "@/components/ui"; // The busy button, form boxes, headings, messages and links.
import { YearLevelSelect } from "@/components/year-level-select"; // A list to pick the year level.
import type { FormState } from "@/lib/forms"; // The shape of a form's reply (error or message), for type checking.
import {
  HEARD_FROM, // How they heard about CLG.
  HEARD_FROM_NAMES, // Their words.
  INTERESTED_IN, // What kind of tutoring.
  INTERESTED_IN_NAMES, // Their words.
  MAX_LEARNERS, // The most learners on one enquiry.
  START_WHEN, // When they would like to start.
  START_WHEN_NAMES, // Their words.
  SUBJECTS, // The subjects CLG offers.
  SUBJECT_NAMES, // Their words.
} from "@/lib/tutoring-enquiries"; // (shared words for enquiries)

// One learner's boxes. "n" is the learner's place on the form (1 to 4),
// which names the boxes l1_..., l2_... for the server. "onRemove" is given
// for every learner but the first, so an extra learner can be taken off
// again but there is always at least one (Carla, 30 Dec 2026).
function LearnerRow({ n, isLearner, onRemove }: { n: number; isLearner: boolean; onRemove?: () => void }) {
  const [other, setOther] = useState(false); // Whether "Something else" is ticked (then the other subject must be typed).
  return ( // Shows:
    <fieldset className="space-y-3 rounded-xl border border-zinc-200 p-4">{/* a bordered group: */}
      <legend className="px-1 text-sm font-medium text-zinc-800">{isLearner ? "You" : `Learner ${n}`}</legend>{/* its heading, */}
      <div className="grid gap-4 sm:grid-cols-2">{/* two columns on wider screens: */}
        <Field label="First name" name={`l${n}_first_name`} required maxLength={60} />{/* their first name, */}
        <YearLevelSelect label="Year level or stage of study" name={`l${n}_year_level`} />{/* their year level. */}
      </div>{/* End of the columns. */}
      <fieldset className="space-y-1">{/* The subjects: */}
        <legend className="text-sm font-medium text-zinc-800">Subjects</legend>{/* the question, */}
        <div className="grid gap-1 sm:grid-cols-2">{/* the tick boxes, two columns on wider screens: */}
          {SUBJECTS.map((s) => ( // for each subject:
            <label key={s} className="flex items-center gap-2 text-sm">{/* a line holding: */}
              <input type="checkbox" name={`l${n}_subjects`} value={s} onChange={s === "other" ? (e) => setOther(e.target.checked) : undefined} />{/* a tick box ("Something else" also shows the box below), */}
              {SUBJECT_NAMES[s]}{/* and the subject's name. */}
            </label> // End of the line.
          ))}{/* End of the subjects. */}
        </div>{/* End of the tick boxes. */}
      </fieldset>{/* End of the subjects. */}
      {other && <Field label="Other subjects" name={`l${n}_other_subjects`} required maxLength={200} hint="Tell us which subject." />}{/* other subjects, shown and required only when "Something else" is ticked, */}
      <TextArea label="Educational goal" name={`l${n}_goals`} required maxLength={1000} hint="For example: more confidence in maths, or lifting a grade from a D to an A." />{/* their educational goal (required). */}
      {onRemove && ( // An extra learner:
        <button type="button" onClick={onRemove} className="text-sm font-medium text-red-700 underline">{/* a button to take this learner off: */}
          Remove this learner{/* its words. */}
        </button> // End of the button.
      )}{/* End of the remove button. */}
    </fieldset> // End of the group.
  ); // End of what's shown.
} // End of LearnerRow.

// The form. "started" is the signed "form opened at" stamp from the server,
// and "source" is the advert or post the link came from (or blank).
export function InterestForm({ started, source }: { started: string; source: string }) {
  const [state, setState] = useState<FormState>({}); // The latest reply (error or thanks).
  const [pending, startTransition] = useTransition(); // Whether the enquiry is being sent.
  const [enquirer, setEnquirer] = useState<"parent" | "learner">("parent"); // Who is filling it in (a parent or carer to start).
  const [rows, setRows] = useState<number[]>([1]); // A lasting id for each learner row showing (one to start), so removing one keeps what was typed in the others.
  const [nextId, setNextId] = useState(2); // The id the next added row gets.
  const [heardFrom, setHeardFrom] = useState(""); // How they heard (a referral shows a box for the person's name).
  const shownRows = enquirer === "learner" ? rows.slice(0, 1) : rows; // A learner fills in only their own row.

  // Sends the enquiry. Done by hand (not the form's own sending) so the
  // browser never clears the form when there is a problem to fix.
  function onSubmit(e: FormEvent<HTMLFormElement>) { // Runs when the form is sent (after the browser's own checks pass).
    e.preventDefault(); // Stops the browser sending it the usual way.
    const data = new FormData(e.currentTarget); // Every answer.
    startTransition(async () => { // While sending (the button shows it is busy):
      const reply = await submitTutoringEnquiry({}, data); // sends the enquiry,
      setState(reply); // and shows the reply.
      if (reply.message) window.scrollTo({ top: 0, behavior: "smooth" }); // On success, scrolls up to the thank-you note.
    }); // End of sending.
  } // End of onSubmit.

  if (state.message) { // Sent:
    return ( // shows a thank-you note instead of the form:
      <div role="status" className="space-y-3 rounded-xl border border-teal-200 bg-teal-50 px-5 py-4 text-sm text-teal-900">{/* a green box read out by screen readers: */}
        <p className="font-semibold">{state.message}</p>{/* the thanks, */}
        <p>A member of the CLG team will contact you, usually within two business days, to talk about what would help most. We have also emailed you a copy of these next steps.</p>{/* what happens next, */}
        <p>Ready to set things up now? You can <TextLink href="/signup">create your profile</TextLink> at any time.</p>{/* the next link, */}
        <p><TextLink href="/">Back to the CLG home page</TextLink></p>{/* and a way back. */}
      </div> // End of the box.
    ); // End of what's shown.
  } // End of the sent case.

  return ( // Otherwise shows the form:
    <form onSubmit={onSubmit} className="space-y-4">{/* the form, */}
      <input type="hidden" name="started" value={started} />{/* the signed "form opened at" stamp (spam check), */}
      <input type="hidden" name="source" value={source} />{/* which advert or post the link came from, */}
      {/* A box people never see: bots fill in every box, so anything typed here marks a bot. */}
      <div aria-hidden="true" className="absolute -left-[9999px] h-px w-px overflow-hidden">
        <label>{/* (its label:) */}
          Website (leave this empty){/* its words, */}
          <input type="text" name="website" tabIndex={-1} autoComplete="off" defaultValue="" />{/* and the box (skipped by the Tab key). */}
        </label>{/* End of the label. */}
      </div>{/* End of the hidden box. */}

      <fieldset className="space-y-2">{/* Who is filling it in: */}
        <legend className="text-sm font-medium text-zinc-800">I am</legend>{/* the question, */}
        <label className="flex items-center gap-2 text-sm">{/* the first choice: */}
          <input type="radio" name="enquirer" value="parent" checked={enquirer === "parent"} onChange={() => setEnquirer("parent")} />{/* a round button, */}
          A parent or carer, asking for my child or children{/* and its words. */}
        </label>{/* End of the choice. */}
        <label className="flex items-center gap-2 text-sm">{/* the second choice: */}
          <input type="radio" name="enquirer" value="learner" checked={enquirer === "learner"} onChange={() => setEnquirer("learner")} />{/* a round button, */}
          The learner, aged 16 or over, asking for myself{/* and its words. */}
        </label>{/* End of the choice. */}
        <p className="text-xs text-zinc-500">If you are under 16, please ask a parent or carer to fill in this form.</p>{/* a note for younger learners. */}
      </fieldset>{/* End of the question. */}

      <SubHeading>{enquirer === "parent" ? "Your details" : "Your contact details"}</SubHeading>{/* The contact part: */}
      <div className="grid gap-4 sm:grid-cols-2">{/* two columns on wider screens: */}
        <Field label="First name" name="first_name" autoComplete="given-name" required maxLength={100} />{/* first name, */}
        <Field label="Last name" name="last_name" autoComplete="family-name" required maxLength={100} />{/* last name, */}
        <Field label="Email" name="email" type="email" autoComplete="email" required maxLength={254} />{/* email, */}
        <Field label="Phone" name="phone" type="tel" autoComplete="tel" required minLength={6} maxLength={30} />{/* phone, */}
        <StateSelect label="State" />{/* state, */}
        <Field label="Suburb or town" name="suburb" autoComplete="address-level2" required maxLength={100} hint="So we can find a tutor near you." />{/* suburb or town. */}
      </div>{/* End of the columns. */}

      <SubHeading>{enquirer === "parent" ? "About each learner" : "About your learning"}</SubHeading>{/* The learners part: */}
      <p className="text-sm text-zinc-600">{/* a note: */}
        A first name, year level, subjects and goal are all we need for now. Please do not include health, medical or other sensitive details here. If they would help, you can share them privately once your profile is set up.{/* only the minimum, and no sensitive details. */}
      </p>{/* End of the note. */}
      {shownRows.map((id, i) => ( // For each learner row showing:
        <LearnerRow // the learner's boxes:
          key={id} // (its lasting id, so other rows keep their answers when one is removed)
          n={i + 1} // its place on the form,
          isLearner={enquirer === "learner"} // whether the learner is filling it in,
          onRemove={i > 0 ? () => setRows(rows.filter((r) => r !== id)) : undefined} // and, for extra learners, a way to remove it.
        /> // End of the learner's boxes.
      ))}{/* End of the learner rows. */}
      {enquirer === "parent" && rows.length < MAX_LEARNERS && ( // A parent with room for more learners:
        <button type="button" onClick={() => { setRows([...rows, nextId]); setNextId(nextId + 1); }} className="text-sm font-medium text-teal-700 underline">{/* a button to add a row (with a new id): */}
          Add another learner{/* its words. */}
        </button> // End of the button.
      )}{/* End of the add button. */}

      <SubHeading>When and what</SubHeading>{/* The when-and-what part (no "where" question; Carla 30 Dec 2026): */}
      <div className="grid gap-4 sm:grid-cols-2">{/* two columns on wider screens: */}
        <Select label="When would you like to start?" name="start_when" required defaultValue="">{/* when: */}
          <option value="" disabled>Choose one</option>{/* a prompt, */}
          {START_WHEN.map((w) => <option key={w} value={w}>{START_WHEN_NAMES[w]}</option>)}{/* and each choice. */}
        </Select>{/* End of the list. */}
        <Select label="What are you interested in?" name="interested_in" required defaultValue="">{/* which program or kind of tutoring: */}
          <option value="" disabled>Choose one</option>{/* a prompt, */}
          {INTERESTED_IN.map((w) => <option key={w} value={w}>{INTERESTED_IN_NAMES[w]}</option>)}{/* and each choice. */}
        </Select>{/* End of the list. */}
      </div>{/* End of the columns. */}
      <Field label="Days and times that suit (optional)" name="preferred_times" maxLength={500} hint="For example: weekdays after 4pm, or Saturday mornings (not guaranteed)." />{/* days and times, */}
      <TextArea label="Anything else you would like us to know? (optional)" name="message" maxLength={2000} />{/* anything else, */}
      <Select label="How did you hear about CLG? (optional)" name="heard_from" value={heardFrom} onChange={(e) => setHeardFrom(e.target.value)}>{/* how they heard, from a list (Carla 30 Dec 2026): */}
        <option value="">Choose one</option>{/* a blank first choice, */}
        {HEARD_FROM.map((h) => <option key={h} value={h}>{HEARD_FROM_NAMES[h]}</option>)}{/* and each choice. */}
      </Select>{/* End of the list. */}
      {heardFrom === "referral" && <Field label="Who referred you?" name="referred_by" required maxLength={100} hint="Their name, so we can thank them." />}{/* the referrer's name, shown and required only for a referral. */}

      <SubHeading>Before you send</SubHeading>{/* The agreements part: */}
      <label className="flex items-start gap-2 text-sm">{/* The declaration: */}
        <input type="checkbox" name="declared" required className="mt-1" />{/* a tick box that must be ticked, */}
        <span>{enquirer === "parent" ? "I am the parent or carer of the learners named above, and I agree CLG may contact me about tutoring." : "I am aged 16 or over, and I agree CLG may contact me about tutoring."} I have read how CLG handles this information (above) and the <TextLink href="/privacy">privacy policy</TextLink>.</span>{/* and its words. */}
      </label>{/* End of the line. */}
      <label className="flex items-start gap-2 text-sm">{/* The optional news opt-in: */}
        <input type="checkbox" name="marketing_ok" className="mt-1" />{/* a tick box, never ticked for them, */}
        <span>Email me CLG news and offers. You can stop these at any time.</span>{/* and its words (Carla 30 Dec 2026). */}
      </label>{/* End of the line. */}

      <FormMessage state={state} />{/* Any problem, shown next to the button so it is seen. */}
      <BusyButton // the send button:
        type="submit" // sends the form,
        busy={pending} // switched off and showing a spinner while sending,
        className="rounded-full bg-teal-700 px-6 py-3 text-sm font-medium text-white shadow-sm transition hover:bg-teal-800 disabled:opacity-60" // a filled button, faded while busy,
      >{/* (end of the button's settings) */}
        {pending ? "Sending…" : "Register interest"}{/* its words ("Sending…" while busy). */}
      </BusyButton>{/* End of the button. */}
    </form> // End of the form.
  ); // End of what's shown.
} // End of InterestForm.
