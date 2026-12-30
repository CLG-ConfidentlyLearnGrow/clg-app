// Summary: the server actions for tutoring enquiries (Carla, 12 Dec 2026).
// Anyone can send an enquiry from the public "Register tutoring interest"
// page with no account (with spam checks). Front-desk admins (owner,
// Operations and Support) mark each enquiry as contacted, joined or closed,
// and keep private notes. See docs/features/tutoring-enquiries.md.
//
"use server"; // Marks every function in this file as a server action (it runs only on the server).

import { randomUUID } from "node:crypto"; // Makes a fresh id for the thank-you email.
import { revalidatePath } from "next/cache"; // Refreshes pages after a change, so they show the new data.
import { z } from "zod"; // The form-checking library.
import { checkFormStamp, scrambleAddress, senderAddress } from "@/lib/apply-token"; // The spam checks: the signed form stamp, the sender's address and its scrambled form.
import { FRONT_DESK, requireAdminLevel } from "@/lib/auth"; // The front-desk admin group, and the check that the person is one.
import { STATES } from "@/lib/checks"; // The Australian states.
import { emailIsSetUp, sendEmails } from "@/lib/email/send"; // Checks email is set up, and sends emails.
import type { FormState } from "@/lib/forms"; // The shape of a form's reply (error or message), for type checking.
import { YEAR_LEVELS } from "@/lib/students"; // CLG's year levels.
import { createAdminClient } from "@/lib/supabase/admin"; // Connects with the server's own key (only for saving public enquiries).
import { createClient } from "@/lib/supabase/server"; // Connects to the database as the signed-in person.
import {
  ENQUIRERS, // Who is asking.
  ENQUIRY_NOTICE_VERSION, // The collection notice version shown on the form.
  ENQUIRY_STATUSES, // Where an enquiry can be up to.
  HEARD_FROM, // How they heard about CLG.
  INTERESTED_IN, // What kind of tutoring.
  MAX_LEARNERS, // The most learners on one enquiry.
  START_WHEN, // When they would like to start.
  SUBJECTS, // The subjects CLG offers.
} from "@/lib/tutoring-enquiries"; // (shared words for enquiries)

// The plain database messages that are safe to show as they are (they start
// with these words); anything else gets a general message.
const PLAIN = /^(Please|Too many|We are|Choose|Only |That )/; // The starts of the database's own plain messages.

// A short text answer that must be filled in, with plain messages.
const needed = (label: string, max: number, min = 1) => // Takes the question's name, the longest and shortest lengths:
  z.string().trim().min(min, `Please fill in "${label}".`).max(max, `Please keep "${label}" under ${max.toLocaleString()} characters.`); // and gives back the rule.

// An optional text answer.
const optional = (label: string, max: number) => // Takes the question's name and the longest length:
  z.string().trim().max(max, `Please keep "${label}" under ${max.toLocaleString()} characters.`).default(""); // and gives back the rule (blank if not given).

// The rules for one learner (n counts from 1, for the messages).
const learnerSchema = (n: number) => // Takes the learner's number:
  z.object({ // and gives back the rules:
    first_name: needed(`Learner ${n}: first name`, 60), // their first name,
    year_level: z.enum(YEAR_LEVELS, `Please choose learner ${n}'s year level.`), // their year level,
    subjects: z.array(z.enum(SUBJECTS)).min(1, `Please choose at least one subject for learner ${n}.`), // at least one subject from the list,
    other_subjects: optional(`Learner ${n}: other subjects`, 200), // other subjects (or blank),
    goals: needed(`Learner ${n}: educational goal`, 1000), // their educational goal (required; Carla 30 Dec 2026).
  }).refine((l) => !l.subjects.includes("other") || l.other_subjects !== "", `Please type the other subject for learner ${n}.`); // Ticking "Something else" needs the subject typed in (Carla 30 Dec 2026).

// The rules for the rest of the form.
const enquirySchema = z.object({
  enquirer: z.enum(ENQUIRERS, "Please say who is filling in this form."), // a parent or carer, or the learner,
  first_name: needed("Your first name", 100), // first name,
  last_name: needed("Your last name", 100), // last name,
  email: z.email("Please enter a valid email address.").trim().toLowerCase().max(254), // email (tidied to lower case),
  phone: needed("Phone", 30, 6), // phone,
  state: z.enum(STATES, "Please choose your state."), // state,
  suburb: needed("Suburb or town", 100), // suburb or town,
  start_when: z.enum(START_WHEN, "Please say when you would like to start."), // when,
  interested_in: z.enum(INTERESTED_IN, "Please choose the kind of tutoring you are interested in."), // what kind,
  preferred_times: optional("Days and times that suit", 500), // days and times (optional),
  message: optional("Anything else", 2000), // anything else (optional),
  heard_from: z.union([z.literal(""), z.enum(HEARD_FROM)]).catch(""), // how they heard, from the list (optional; anything else is dropped),
  referred_by: optional("Who referred you", 100), // the name of the person who referred them (only kept for a referral),
  source: z.string().trim().toLowerCase().regex(/^[a-z0-9_-]{0,40}$/).catch(""), // the link's source tag (anything odd is simply dropped).
}); // End of the rules.

// Sends an enquiry from the public page. Spam checks first (the hidden box
// must be empty and the signed stamp must show a person took their time),
// then the answers are checked and saved with the server's own key.
export async function submitTutoringEnquiry(_prev: FormState, formData: FormData): Promise<FormState> {
  // Spam check 1: a hidden box people never see. Bots fill in every box.
  if (String(formData.get("website") ?? "").trim() !== "") { // Something was typed in the hidden box:
    return { message: "Thank you, your enquiry has been sent." }; // pretends it worked (so the bot learns nothing) but saves nothing.
  } // End of the hidden box check.
  // Spam check 2: the signed "form opened at" stamp.
  const stampProblem = checkFormStamp(formData.get("started") as string | null); // Checks the stamp.
  if (stampProblem) return { error: stampProblem }; // Problem: says what to do.

  const text = (name: string) => String(formData.get(name) ?? ""); // Reads one answer as text (blank if missing).
  const parsed = enquirySchema.safeParse(Object.fromEntries(Object.keys(enquirySchema.shape).map((k) => [k, text(k)]))); // Checks every answer against the rules.
  if (!parsed.success) return { error: parsed.error.issues[0].message }; // Shows the first rule that failed.
  const v = parsed.data; // The checked answers.

  // The learners: the form numbers them 1 to 4; a learner with no first
  // name and no year level is an unused row and is skipped.
  const learners = []; // The checked learners (none yet).
  for (let n = 1; n <= MAX_LEARNERS; n++) { // For each possible learner row:
    if (!text(`l${n}_first_name`).trim() && !text(`l${n}_year_level`)) continue; // an empty row is skipped.
    const learner = learnerSchema(n).safeParse({ // checks the row:
      first_name: text(`l${n}_first_name`), // first name,
      year_level: text(`l${n}_year_level`), // year level,
      subjects: formData.getAll(`l${n}_subjects`).map(String), // the ticked subjects,
      other_subjects: text(`l${n}_other_subjects`), // other subjects,
      goals: text(`l${n}_goals`), // what help they want.
    }); // End of the row check.
    if (!learner.success) return { error: learner.error.issues[0].message }; // Shows the first problem in that row.
    learners.push(learner.data); // Keeps the checked learner.
  } // End of the learner rows.
  if (learners.length === 0) return { error: "Please tell us about at least one learner." }; // No learners: asks for one.
  if (v.enquirer === "learner" && learners.length > 1) return { error: "Please tell us about yourself only. A parent or carer can register interest for other learners." }; // A learner listing others: explains.
  if (v.heard_from === "referral" && v.referred_by === "") return { error: "Please type the name of the person who referred you." }; // A referral needs the person's name (Carla 30 Dec 2026).
  if (formData.get("declared") !== "on") return { error: "Please confirm you are the parent or carer, or the learner aged 16 or over." }; // Declaration not ticked: asks for it.

  const { error } = await createAdminClient().rpc("tutoring_enquiry_submit", { // Saves the enquiry with the server's own key:
    p: { // the answers:
      ...v, // everything checked above,
      referred_by: v.heard_from === "referral" ? v.referred_by : "", // the referrer's name, only for a referral (nothing kept otherwise),
      learners, // the checked learners,
      declared: true, // the declaration (checked above),
      marketing_ok: formData.get("marketing_ok") === "on", // whether they asked for news and offers (never ticked for them),
      privacy_version: ENQUIRY_NOTICE_VERSION, // the notice version they saw,
    }, // (end of the answers)
    p_ip_hash: scrambleAddress(await senderAddress()), // and their scrambled internet address, for the daily limit.
  }); // End of the save.
  if (error) { // Saving failed:
    if (!PLAIN.test(error.message)) console.error("Tutoring enquiry save:", error.code, error.message); // notes unexpected problems in the server log,
    return { error: PLAIN.test(error.message) ? error.message : "Could not send your enquiry. Please try again." }; // and shows the database's plain message, or a general one.
  } // End of the failure case.

  // A short "we have got it" email. If it cannot be sent, the enquiry is still saved.
  if (emailIsSetUp()) { // Email is set up:
    const problem = await sendEmails([{ // sends one email:
      id: `tutoring-enquiry-${randomUUID()}`, // a fresh id for it,
      email: v.email, // to the person who asked,
      first_name: v.first_name, // greeting them by first name,
      subject: "Thank you for your interest in CLG Tutoring", // the subject line,
      body: "We have received your tutoring enquiry. A member of the CLG team will contact you, usually within two business days, to talk about what would help most and the next steps. When you are ready, we will help you create your profile in the CLG app. If you need to add anything, just reply to this email.", // what happens next,
      link: "/privacy", // the button opens the privacy policy,
      button: "How we look after your information", // the button's words,
      footer: "You get this email because you registered interest in tutoring with CLG Tutoring.", // and why they got it.
    }]); // End of the email.
    if (problem) console.error("Tutoring enquiry thank-you email:", problem); // Could not send: notes why in the server log.
  } // End of the email.

  revalidatePath("/admin/enquiries"); // Refreshes the admin list.
  return { message: "Thank you, your enquiry has been sent." }; // Thanks them.
} // End of submitTutoringEnquiry.

// The rules for an admin's update.
const saveSchema = z.object({
  id: z.uuid(), // which enquiry,
  status: z.enum(ENQUIRY_STATUSES, "Choose New, Contacted, Joined or Closed."), // where it is up to,
  admin_notes: z.string().trim().max(4000, "Please keep the notes under 4,000 characters.").default(""), // private notes.
}); // End of the rules.

// Saves an enquiry's status and notes (front-desk admins).
export async function saveTutoringEnquiry(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireAdminLevel(FRONT_DESK); // Makes sure the person is a front-desk admin (the database checks again).
  const parsed = saveSchema.safeParse(Object.fromEntries(formData)); // Checks the form against the rules.
  if (!parsed.success) return { error: parsed.error.issues[0].message }; // Shows the first rule that failed.
  const { id, status, admin_notes } = parsed.data; // The enquiry, its status and notes.
  const { error } = await (await createClient()).rpc("tutoring_enquiry_save", { p_id: id, p_status: status, p_notes: admin_notes }); // Saves it as the signed-in admin.
  if (error) return { error: PLAIN.test(error.message) ? error.message : "Could not save. Please try again." }; // Failed: the plain message, or a general one.
  revalidatePath("/admin/enquiries"); // Refreshes the list.
  return { message: "Saved." }; // Confirms it.
} // End of saveTutoringEnquiry.
