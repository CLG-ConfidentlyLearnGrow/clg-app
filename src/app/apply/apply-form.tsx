// Summary: the public job application form (Carla, 27 Dec 2026): tutoring,
// admin work, or both. The applicant first ticks the role or roles, then
// sees the shared questions once and each chosen role's own questions. It
// sends the answers (and an optional CV) to the server, keeps everything
// typed if there is a problem, and shows a thank-you note once it is sent.
//
"use client"; // Runs in the browser, so the form can keep answers and show the reply.

import { useState, useTransition, type FormEvent } from "react"; // React's memory, busy-state and form event helpers.
import { submitTutorApplication } from "@/app/actions/tutor-applications"; // The server action that saves the application.
import { BusyButton, Field, FormMessage, Select, SubHeading, TextArea, TextLink } from "@/components/ui"; // The button that shows a spinner while busy, form boxes, headings, messages and links.
import { SUBJECT_SUGGESTIONS, YEAR_LEVELS } from "@/lib/students"; // The app's own subject list and the year levels in order.
import { CHECK_NAMES, STATES, STATE_NAMES } from "@/lib/checks"; // The name of each state's check, and the Australian states and their names.
import type { FormState } from "@/lib/forms"; // The shape of a form's reply (error or message), for type checking.
import {
  FIRST_AID_STATUSES, // The first aid answers.
  FIRST_AID_STATUS_NAMES, // Their words.
  RRHAN_STATUSES, // The RRHAN-EC answers.
  RRHAN_STATUS_NAMES, // Their words.
  TEACH_MODES, // How someone can teach.
  TEACH_MODE_NAMES, // Their words.
  ADMIN_AREAS, // The admin areas of interest.
  ADMIN_AREA_NAMES, // Their words.
  APPLY_ROLES, // Tutoring or admin.
  APPLY_ROLE_NAMES, // Their words.
  EMPLOYMENT_TYPES, // Casual, part-time or full-time.
  EMPLOYMENT_TYPE_NAMES, // Their words.
  POLICE_CHECK_NAMES, // The police check answers' words.
  WORK_SETTINGS, // Remote, in-person or both.
  WORK_SETTING_NAMES, // Their words.
  type TeachingSubject, // One subject with a year range, for type checking.
  CHILD_CHECK_ANSWERS, // The answers for each state's check.
  CHILD_CHECK_ANSWER_NAMES, // Their words.
  CHILD_CHECK_KINDS, // Each state's working with children check.
} from "@/lib/tutor-applications"; // (shared words for applications)

// The form. "started" is the signed "form opened at" stamp from the server.
export function ApplyForm({ started }: { started: string }) {
  const [state, setState] = useState<FormState>({}); // The latest reply (error or thanks).
  const [pending, startTransition] = useTransition(); // Whether the application is being sent.
  const [checks, setChecks] = useState<Record<string, string>>({}); // The answer for each state's check (blank = do not have it), to show or hide its details.
  const [roles, setRoles] = useState<string[]>([]); // The roles ticked (tutoring, admin, or both), to show each role's questions.
  const [teachMode, setTeachMode] = useState(""); // How they would tutor, to show the transport question for in-person tutoring.
  const [family, setFamily] = useState(""); // The family question's answer, to show the "who" box for yes.
  const [where, setWhere] = useState("SA"); // The state they live in, or "OS" for outside Australia (to ask for the country).
  const overseas = where === "OS"; // Whether they live outside Australia (Carla, 28 Dec 2026).
  const [subjects, setSubjects] = useState<TeachingSubject[]>([{ subject: "", from_level: "", to_level: "" }]); // The subjects they can tutor (one empty row to start).
  const tutor = roles.includes("tutor"); // Whether they ticked tutoring.
  const admin = roles.includes("admin"); // Whether they ticked admin.

  // Sends the application. Done by hand (not the form's own sending) so the
  // browser never clears a long form when there's a problem to fix.
  function onSubmit(e: FormEvent<HTMLFormElement>) { // Runs when the form is sent (after the browser's own checks pass).
    e.preventDefault(); // Stops the browser sending it the usual way.
    const data = new FormData(e.currentTarget); // Every answer, including the CV.
    data.set("teaching_subjects", JSON.stringify(tutor ? subjects.filter((x) => x.subject !== "") : [])); // Adds the subjects, as one list (none for admin only).
    startTransition(async () => { // While sending (the button shows it's busy):
      const reply = await submitTutorApplication({}, data); // sends the application,
      setState(reply); // and shows the reply.
      if (reply.message) window.scrollTo({ top: 0, behavior: "smooth" }); // On success, scrolls up to the thank-you note.
    }); // End of sending.
  } // End of onSubmit.

  if (state.message) { // Sent:
    return ( // shows a thank-you note instead of the form:
      <div role="status" className="space-y-3 rounded-xl border border-teal-200 bg-teal-50 px-5 py-4 text-sm text-teal-900">{/* a green box read out by screen readers: */}
        <p className="font-semibold">{state.message}</p>{/* the thanks, */}
        <p>We read every application and will be in touch, usually within two weeks. If you are shortlisted, we will invite you to an interview and contact your referees.</p>{/* what happens next, */}
        <p><TextLink href="/">Back to the CLG home page</TextLink></p>{/* and a way back. */}
      </div> // End of the box.
    ); // End of what's shown.
  } // End of the sent case.

  return ( // Otherwise shows the form:
    <form onSubmit={onSubmit} className="space-y-4">{/* the form, */}
      <input type="hidden" name="started" value={started} />{/* the signed "form opened at" stamp (spam check), */}
      {/* A box people never see: bots fill in every box, so anything typed here marks a bot. */}
      <div aria-hidden="true" className="absolute -left-[9999px] h-px w-px overflow-hidden">
        <label>{/* (its label:) */}
          Website (leave this empty){/* its words, */}
          <input type="text" name="website" tabIndex={-1} autoComplete="off" defaultValue="" />{/* and the box (skipped by the Tab key). */}
        </label>{/* End of the label. */}
      </div>{/* End of the hidden box. */}

      <SubHeading>The role</SubHeading>{/* The role part: */}
      <fieldset className="space-y-2">{/* Tutoring, admin, or both: */}
        <legend className="text-sm font-medium text-zinc-800">Which role are you applying for? Tick one or both.</legend>{/* the question, */}
        <div className="flex flex-wrap gap-6 text-sm">{/* the choices side by side: */}
          {APPLY_ROLES.map((r) => ( // each role:
            <label key={r} className="flex items-center gap-2">{/* a tick box and its words: */}
              <input type="checkbox" name="roles" value={r} checked={roles.includes(r)} onChange={(e) => setRoles(e.target.checked ? [...roles, r] : roles.filter((x) => x !== r))} />{/* the tick box (adds or removes the role), */}
              {APPLY_ROLE_NAMES[r]}{/* and its name. */}
            </label> // End of the choice.
          ))}{/* End of the roles. */}
        </div>{/* End of the choices. */}
        {roles.length === 0 && <p className="text-xs text-zinc-500">Tick a role to see its questions.</p>}{/* A prompt until a role is ticked. */}
      </fieldset>{/* End of the role question. */}
      <Select label="Type of work you would like" name="employment_type" required defaultValue="">{/* Casual, part-time or full-time: */}
        <option value="" disabled>Choose one</option>{/* a prompt, */}
        {EMPLOYMENT_TYPES.map((t) => <option key={t} value={t}>{EMPLOYMENT_TYPE_NAMES[t]}</option>)}{/* and each choice. */}
      </Select>{/* End of the list. */}

      <SubHeading>About you</SubHeading>{/* The "About you" part: */}
      <div className="grid gap-4 sm:grid-cols-2">{/* two columns on wider screens: */}
        <Field label="First name" name="first_name" autoComplete="given-name" required maxLength={100} />{/* first name, */}
        <Field label="Last name" name="last_name" autoComplete="family-name" required maxLength={100} />{/* last name, */}
        <Field label="Preferred name (optional)" name="preferred_name" autoComplete="nickname" maxLength={100} hint="The name you like to be called, if different." />{/* preferred name, */}
        <Field label="Email" name="email" type="email" autoComplete="email" required maxLength={254} />{/* email, */}
        <Field label="Phone" name="phone" type="tel" autoComplete="tel" required minLength={6} maxLength={30} hint={overseas ? "Include your country code, for example +44." : undefined} />{/* phone (with the country code from overseas), */}
        <Select label="Where you live" name="state" required value={where} onChange={(e) => setWhere(e.target.value)}>{/* the state, or outside Australia: */}
          {STATES.map((st) => <option key={st} value={st}>{STATE_NAMES[st]}</option>)}{/* each Australian state, */}
          <option value="OS">Outside Australia</option>{/* or overseas. */}
        </Select>{/* End of the list. */}
        {overseas && <Field label="Country" name="country" autoComplete="country-name" required minLength={2} maxLength={100} />}{/* the country, for people overseas, */}
        <Field label={overseas ? "City or town" : "Suburb or town"} name="suburb" autoComplete="address-level2" required maxLength={100} />{/* suburb, town or city. */}
      </div>{/* End of the columns. */}
      <fieldset className="space-y-1">{/* Right to work: */}
        <legend className="text-sm font-medium text-zinc-800">Do you have the right to work in Australia?</legend>{/* the question, */}
        {overseas && <p className="text-xs text-zinc-500">For example, you do if you are an Australian citizen or permanent resident, or hold a visa that lets you work for an Australian employer. CLG employs staff under Australian law.</p>}{/* help for people overseas, */}
        <div className="flex gap-6 text-sm">{/* two choices side by side: */}
          <label className="flex items-center gap-2"><input type="radio" name="right_to_work" value="yes" required /> Yes</label>{/* yes, */}
          <label className="flex items-center gap-2"><input type="radio" name="right_to_work" value="no" /> No</label>{/* no. */}
        </div>{/* End of the choices. */}
      </fieldset>{/* End of the question. */}

      <SubHeading>When you can work</SubHeading>{/* The availability part: */}
      <TextArea // availability:
        label="When are you free?" // its words,
        name="availability" // its name,
        required // must be filled in,
        minLength={3} // at least a few letters,
        maxLength={1000} // up to 1,000 characters,
        hint="Days and times, for example: Monday and Wednesday after 3:30pm, Saturday mornings." // an example.
      />{/* End of availability. */}
      <div className="grid gap-4 sm:grid-cols-2">{/* two columns on wider screens: */}
        <Field label="Hours a week you would like (optional)" name="weekly_hours" type="number" min={1} max={40} step={1} inputMode="numeric" />{/* hours a week, */}
        <Field label="Earliest date you could start (optional)" name="start_date" type="date" />{/* and the start date. */}
      </div>{/* End of the columns. */}

      <SubHeading>Qualifications</SubHeading>{/* The background part: */}
      <TextArea // qualifications:
        label="Qualifications" // its words,
        name="qualifications" // its name,
        required // must be filled in,
        minLength={3} // at least a few letters,
        maxLength={3000} // up to 3,000 characters,
        hint="Degrees, current study (with your year), teaching or business qualifications, and anything else relevant." // what to include.
      />{/* End of qualifications. */}

      {tutor && ( // The tutoring questions, only for tutoring:
        <>{/* (a group:) */}
          <SubHeading>Tutoring</SubHeading>{/* The tutoring part: */}
          <Select label="How would you like to tutor?" name="teach_mode" required value={teachMode} onChange={(e) => setTeachMode(e.target.value)}>{/* In-person, online or both: */}
            <option value="" disabled>Choose one</option>{/* a prompt, */}
            {TEACH_MODES.map((m) => <option key={m} value={m}>{TEACH_MODE_NAMES[m]}</option>)}{/* and each choice. */}
          </Select>{/* End of the list. */}
          {(teachMode === "in_person" || teachMode === "both") && ( // In-person tutoring: the transport question.
            <fieldset className="space-y-1">{/* Transport: */}
              <legend className="text-sm font-medium text-zinc-800">Do you have reliable transport to reach students&apos; homes?</legend>{/* the question, */}
              <div className="flex gap-6 text-sm">{/* two choices side by side: */}
                <label className="flex items-center gap-2"><input type="radio" name="has_transport" value="true" required /> Yes</label>{/* yes, */}
                <label className="flex items-center gap-2"><input type="radio" name="has_transport" value="false" /> No</label>{/* no. */}
              </div>{/* End of the choices. */}
            </fieldset> // End of the question.
          )}{/* End of transport. */}
          <fieldset className="space-y-3">{/* The subjects: */}
            <legend className="text-sm font-medium text-zinc-800">Subjects you can tutor, with the year levels for each</legend>{/* the question, */}
            {subjects.map((row, i) => ( // each subject row:
              <div key={i} className="grid gap-3 rounded-xl border border-zinc-200 p-3 sm:grid-cols-3">{/* a bordered row: */}
                <Select label="Subject" value={row.subject} onChange={(e) => setSubjects(subjects.map((x, j) => (j === i ? { ...x, subject: e.target.value } : x)))}>{/* the subject, from the app's list: */}
                  <option value="">Choose a subject</option>{/* a prompt (a blank row is left out), */}
                  {SUBJECT_SUGGESTIONS.map((sub) => <option key={sub} value={sub}>{sub}</option>)}{/* each subject. */}
                </Select>{/* End of the subject. */}
                <Select label="From" value={row.from_level} required={row.subject !== ""} onChange={(e) => setSubjects(subjects.map((x, j) => (j === i ? { ...x, from_level: e.target.value } : x)))}>{/* the lowest year: */}
                  <option value="">Choose</option>{/* a prompt, */}
                  {YEAR_LEVELS.map((y) => <option key={y} value={y}>{y}</option>)}{/* each year level. */}
                </Select>{/* End of the lowest year. */}
                <Select label="To" value={row.to_level} required={row.subject !== ""} onChange={(e) => setSubjects(subjects.map((x, j) => (j === i ? { ...x, to_level: e.target.value } : x)))}>{/* the highest year: */}
                  <option value="">Choose</option>{/* a prompt, */}
                  {YEAR_LEVELS.map((y) => <option key={y} value={y}>{y}</option>)}{/* each year level. */}
                </Select>{/* End of the highest year. */}
              </div> // End of the row.
            ))}{/* End of the rows. */}
            {subjects.length < 30 && ( // Room for more:
              <button type="button" onClick={() => setSubjects([...subjects, { subject: "", from_level: "", to_level: "" }])} className="rounded-full border border-teal-700 px-4 py-2 text-sm font-medium text-teal-800 hover:bg-teal-50">{/* a button to add a row: */}
                Add another subject{/* its words. */}
              </button> // End of the button.
            )}{/* End of the add button. */}
          </fieldset>{/* End of the subjects. */}
          <Field label="Teacher registration number (optional)" name="teacher_registration" maxLength={100} hint="If you are a registered teacher, for example with the Teachers Registration Board of SA." />{/* teacher registration, */}
          <TextArea // experience:
            label="Teaching or tutoring experience" // its words,
            name="experience" // its name,
            required // must be filled in,
            minLength={3} // at least a few letters,
            maxLength={3000} // up to 3,000 characters,
            rows={4} // four lines tall,
            hint="Where, who with (ages and year levels), and for how long. Coaching, mentoring and volunteering count too." // what to include.
          />{/* End of experience. */}
          <Select label="National police check (optional)" name="police_check_status" defaultValue="">{/* The police check: */}
            <option value="">Prefer not to say</option>{/* no answer, */}
            {(["held", "not_held"] as const).map((p) => <option key={p} value={p}>{POLICE_CHECK_NAMES[p]}</option>)}{/* or each answer. */}
          </Select>{/* End of the police check. */}
          <TextArea // a time they helped:
            label="Tell us about a time you helped a young person understand something they found difficult." // its words,
            name="helped_example" // its name,
            required // must be filled in,
            minLength={30} // at least a sentence or two,
            maxLength={3000} // up to 3,000 characters,
            rows={4} // four lines tall,
            hint="What was hard for them, what you did, and how you knew it had worked. Please leave out the young person's name." // what to include.
          />{/* End of the example. */}
        </>
      )}{/* End of the tutoring questions. */}

      {admin && ( // The admin questions, only for admin:
        <>{/* (a group:) */}
          <SubHeading>Admin</SubHeading>{/* The admin part: */}
          <fieldset className="space-y-1">{/* Areas of interest: */}
            <legend className="text-sm font-medium text-zinc-800">Which areas interest you? Tick all that apply.</legend>{/* the question, */}
            <div className="grid gap-2 text-sm sm:grid-cols-2">{/* the choices: */}
              {ADMIN_AREAS.map((a) => <label key={a} className="flex items-center gap-2"><input type="checkbox" name="admin_areas" value={a} /> {ADMIN_AREA_NAMES[a]}</label>)}{/* each area. */}
            </div>{/* End of the choices. */}
          </fieldset>{/* End of the areas. */}
          <Select label="Where would you like to work?" name="work_setting" required defaultValue="">{/* Remote, in-person or both: */}
            <option value="" disabled>Choose one</option>{/* a prompt, */}
            {WORK_SETTINGS.map((w) => <option key={w} value={w}>{WORK_SETTING_NAMES[w]}</option>)}{/* and each choice. */}
          </Select>{/* End of the list. */}
          <TextArea label="Admin, office or customer service experience" name="admin_experience" required minLength={3} maxLength={3000} rows={4} hint="Where, what you did, and for how long." />{/* experience, */}
          <TextArea label="Software you can use" name="software_skills" required minLength={3} maxLength={1000} rows={2} hint="For example Xero, Microsoft 365 (Teams, Excel, Outlook) and any other software." />{/* software, */}
          <TextArea label="Tell us about a time you dealt with an upset customer or family. What did you do?" name="upset_customer_example" required minLength={30} maxLength={3000} rows={4} />{/* an upset customer, */}
          <TextArea label="Tell us about a time you handled private or confidential information." name="confidential_example" required minLength={30} maxLength={3000} rows={4} hint="What it was (without names), and how you kept it safe." />{/* private information. */}
        </>
      )}{/* End of the admin questions. */}

      <SubHeading>Child safety checks</SubHeading>{/* The checks part: */}
      <p className="text-sm text-zinc-600">{/* a note: */}
        Everyone who works with CLG, tutors and admin staff, needs a current working with children check for each state or territory whose children they work with or can see the records of. For South Australian students (all CLG students today), staff also need RRHAN-EC training, and for Victorian students, Victoria&apos;s mandatory child safety training. First aid is encouraged. If you do not have these yet, you can still apply: we will help you get them.{/* what's needed, and that they can still apply. */}
      </p>{/* End of the note. */}
      <fieldset className="space-y-3">{/* The working with children checks, one per state: */}
        <legend className="text-sm font-medium">Working with children checks</legend>{/* its heading, */}
        {overseas && <p className="rounded-xl bg-zinc-50 p-3 text-sm text-zinc-700">You live outside Australia, so you may not have one of these yet. You can leave them all as &quot;I do not have this&quot;. If you are offered a role, CLG will tell you which check to apply for. You will need it, verified, before you work with any students.</p>}{/* a note for people overseas, */}
        <p className="text-sm text-zinc-600">Each state has its own check, with its own name. For each check you already have, choose &quot;I have this&quot;. If you do not have any, choose &quot;I have applied or am applying for this&quot; for the state you live in. Leave the rest as &quot;I do not have this&quot;.</p>{/* what to do, */}
        {CHILD_CHECK_KINDS.map((kind) => ( // each state's check:
          <div key={kind} className="rounded-xl border border-zinc-200 p-3">{/* a bordered box: */}
            <Select label={CHECK_NAMES[kind]} name={`check_${kind}`} value={checks[kind] ?? ""} onChange={(e) => setChecks({ ...checks, [kind]: e.target.value })}>{/* the answer for this check: */}
              <option value="">I do not have this</option>{/* not held (the starting answer), */}
              {CHILD_CHECK_ANSWERS.map((a) => <option key={a} value={a}>{CHILD_CHECK_ANSWER_NAMES[a]}</option>)}{/* held, or applying. */}
            </Select>{/* End of the answer. */}
            {checks[kind] === "held" && ( // If they have it:
              <div className="mt-3 grid gap-4 sm:grid-cols-2">{/* two boxes across on wider screens: */}
                <Field label="Check or card number" name={`check_${kind}_number`} maxLength={50} />{/* its number, */}
                <Field label="Expiry date" name={`check_${kind}_expiry`} type="date" />{/* and its expiry. */}
              </div> // End of the boxes.
            )}{/* End of the details. */}
          </div> // End of the box.
        ))}{/* End of the checks. */}
      </fieldset>{/* End of the working with children checks. */}
      <div className="grid gap-4 sm:grid-cols-2">{/* two lists side by side: */}
        <Select label="RRHAN-EC training (Fundamentals and Masterclass)" name="rrhan_ec_status" required defaultValue="">{/* RRHAN-EC: */}
          <option value="" disabled>Choose one</option>{/* a prompt, */}
          {RRHAN_STATUSES.map((s) => <option key={s} value={s}>{RRHAN_STATUS_NAMES[s]}</option>)}{/* and each choice. */}
        </Select>{/* End of the list. */}
        <Select label="First aid certificate" name="first_aid_status" required defaultValue="">{/* First aid: */}
          <option value="" disabled>Choose one</option>{/* a prompt, */}
          {FIRST_AID_STATUSES.map((s) => <option key={s} value={s}>{FIRST_AID_STATUS_NAMES[s]}</option>)}{/* and each choice. */}
        </Select>{/* End of the list. */}
      </div>{/* End of the lists. */}

      <SubHeading>Two referees</SubHeading>{/* The referees part: */}
      <p className="text-sm text-zinc-600">{/* a note: */}
        At least one should be a recent supervisor or manager. Ideally, one has seen you work with children or young people. Please do not use family members. Referees can live in any country.{/* who makes a good referee. */}
      </p>{/* End of the note. */}
      {[1, 2].map((n) => ( // For each of the two referees:
        <fieldset key={n} className="space-y-3 rounded-xl border border-zinc-200 p-4">{/* a bordered group: */}
          <legend className="px-1 text-sm font-medium text-zinc-800">Referee {n}</legend>{/* its heading, */}
          <div className="grid gap-4 sm:grid-cols-2">{/* two columns on wider screens: */}
            <Field label="Name" name={`ref${n}_name`} required minLength={2} maxLength={200} />{/* their name, */}
            <Field label="How they know you" name={`ref${n}_relationship`} required minLength={2} maxLength={300} hint="For example: my manager at ... for 2 years." />{/* how they know them, */}
            <Field label="Email" name={`ref${n}_email`} type="email" maxLength={254} />{/* their email, */}
            <Field label="Phone" name={`ref${n}_phone`} type="tel" maxLength={30} hint="Give an email, a phone number, or both." />{/* their phone. */}
          </div>{/* End of the columns. */}
        </fieldset> // End of the group.
      ))}{/* End of the referees. */}
      <label className="flex items-start gap-2 text-sm">{/* Referee permission: */}
        <input type="checkbox" name="referee_consent" required className="mt-1" />{/* a tick box that must be ticked, */}
        <span>My referees know I have named them and are happy for CLG to contact them.</span>{/* and its words. */}
      </label>{/* End of the line. */}

      <SubHeading>In your own words</SubHeading>{/* The statement part: */}
      <TextArea // why CLG:
        label="Why would you like to work with CLG?" // its words,
        name="statement" // its name,
        required // must be filled in,
        minLength={30} // at least a sentence or two,
        maxLength={3000} // up to 3,000 characters,
        rows={4} // four lines tall,
      />{/* End of the statement. */}
      <fieldset className="space-y-1">{/* Conflicts of interest: */}
        <legend className="text-sm font-medium text-zinc-800">Is anyone in your family a CLG student or family?</legend>{/* the question, */}
        <div className="flex gap-6 text-sm">{/* two choices side by side: */}
          <label className="flex items-center gap-2"><input type="radio" name="family_conflict" value="true" required onChange={() => setFamily("true")} /> Yes</label>{/* yes, */}
          <label className="flex items-center gap-2"><input type="radio" name="family_conflict" value="false" onChange={() => setFamily("false")} /> No</label>{/* no. */}
        </div>{/* End of the choices. */}
        <p className="text-xs text-zinc-500">CLG never matches staff with their own family. Saying so does not affect your application.</p>{/* why it is asked. */}
      </fieldset>{/* End of the question. */}
      {family === "true" && <Field label="Who? (name and how they are related)" name="family_conflict_note" required minLength={2} maxLength={1000} />}{/* Who, for yes. */}
      <TextArea label="Do you need any adjustments for the interview? (optional)" name="adjustments" maxLength={1000} rows={2} hint="For example a quiet room, extra time, or an online interview." />{/* adjustments, */}
      <Field label="How did you hear about CLG? (optional)" name="heard_from" maxLength={200} />{/* how they heard. */}
      <label className="block space-y-1">{/* The CV: */}
        <span className="text-sm font-medium text-zinc-800">Your CV (optional, PDF)</span>{/* its words, */}
        <input type="file" name="cv" accept="application/pdf" className="block w-full text-sm" />{/* the file picker (PDFs only), */}
        <span className="block text-xs text-zinc-500">Up to 3.5MB. In Word, choose File, then Save as, then PDF.</span>{/* and help. */}
      </label>{/* End of the CV. */}

      <SubHeading>Declarations</SubHeading>{/* The declarations part: */}
      <label className="flex items-start gap-2 text-sm">{/* The first declaration: */}
        <input type="checkbox" name="declared_true" required className="mt-1" />{/* a tick box that must be ticked, */}
        <span>The information in this application is true and complete. I agree CLG may contact my referees and verify my working with children check and other checks.</span>{/* and its words. */}
      </label>{/* End of the line. */}
      <label className="flex items-start gap-2 text-sm">{/* The second declaration: */}
        <input type="checkbox" name="declared_suitable" required className="mt-1" />{/* a tick box that must be ticked, */}
        <span>I am not prohibited from working with children, and I know of no reason I would be unsuitable to work with children and young people.</span>{/* and its words. */}
      </label>{/* End of the line. */}

      <FormMessage state={state} />{/* Any problem, shown next to the button so it's seen. */}
      <BusyButton // the send button:
        type="submit" // sends the form,
        busy={pending} // switched off and showing a spinner while sending,
        className="rounded-full bg-teal-700 px-6 py-3 text-sm font-medium text-white shadow-sm transition hover:bg-teal-800 disabled:opacity-60" // a filled button, faded while busy,
      >{/* (end of the button's settings) */}
        {pending ? "Sending…" : "Send my application"}{/* its words ("Sending…" while busy). */}
      </BusyButton>{/* End of the button. */}
    </form> // End of the form.
  ); // End of what's shown.
} // End of ApplyForm.
