// Summary: the server actions for announcements to families (Carla, 30 Nov
// 2026). Full admins (owner and operations) save a draft, email a test copy
// to themselves, send it to every family contact, or delete a draft. Anyone
// who received one can mark it as read on their Overview. The database
// checks every one of these rules again.
//
"use server"; // Marks every function in this file as a server action (it runs only on the server).

import { randomUUID } from "node:crypto"; // Makes a one-off id for the test email.
import { revalidatePath } from "next/cache"; // Lets the code refresh pages after a change, so they show the new data.
import { z } from "zod"; // The form-checking library.
import { requireAdmin, requireViewer } from "@/lib/auth"; // Makes sure a full admin, or anyone, is signed in.
import { sendEmails } from "@/lib/email/send"; // Sends emails through Resend.
import type { FormState } from "@/lib/forms"; // The form reply shape.
import { createClient } from "@/lib/supabase/server"; // Connects to the database as the signed-in person.
import { ownWords } from "@/lib/db-words"; // Tells the database's own plain refusals apart from its built-in technical messages.

// Turns a database refusal into a plain message. Messages the database wrote
// for people (codes 42501 and 22023) are shown as they are; anything else
// gets the general message.
function plainError(error: { code?: string; message: string }): string { // Takes the database error.
  return ownWords(error, ["42501", "22023"]) ? error.message : "We could not do that. Please try again."; // The database's own words, or the general message.
} // End of plainError.

// Refreshes the pages that show announcements.
function refresh() { // No inputs.
  revalidatePath("/admin/announcements"); // The admin page.
  revalidatePath("/home"); // The Overview pages, where families see them.
} // End of refresh.

// The rules for a draft's form.
const draftSchema = z.object({ // The fields:
  id: z.union([z.uuid(), z.literal("")]).optional(), // which draft (empty for a new one),
  title: z.string().trim().min(3, "Please give the announcement a heading (it is also the email subject).").max(150, "Please keep the heading under 150 characters."), // the heading,
  body: z.string().trim().min(10, "Please write the message.").max(8000, "Please keep the message under 8,000 characters."), // the message,
  audience: z.enum(["family_contacts", "payers"], { message: "Please choose who the announcement is for." }), // who it goes to,
  sendEmail: z.string().optional(), // "on" when Email is ticked,
  sendApp: z.string().optional(), // "on" when App notice is ticked.
}); // End of the rules.

// Saves a new draft, or changes a draft. After saving, the page shows the
// preview: who it goes to, how many, and the email as it will look.
export async function saveAnnouncement(_prev: FormState, formData: FormData): Promise<FormState> { // Takes the form; gives back a message.
  await requireAdmin(); // Full admins with two-step sign-in only.
  const parsed = draftSchema.safeParse(Object.fromEntries(formData)); // Checks the form.
  if (!parsed.success) return { error: parsed.error.issues[0].message }; // Shows the first rule that failed.
  const d = parsed.data; // The checked answers.
  if (!d.sendEmail && !d.sendApp) return { error: "Please tick email, the app, or both." }; // Must go somewhere.
  const supabase = await createClient(); // Connects to the database.
  const { error } = await supabase.rpc("announcement_save", { // Saves it:
    p_id: d.id || null, // the draft (or none for a new one),
    p_title: d.title, // the heading,
    p_body: d.body, // the message,
    p_audience: d.audience, // who it goes to,
    p_send_email: Boolean(d.sendEmail), // email it?
    p_send_app: Boolean(d.sendApp), // show it in the app?
  }); // End of the save.
  if (error) return { error: plainError(error) }; // Failed: plain message.
  refresh(); // Refreshes the pages.
  return { message: "Saved. Check the preview below, send yourself a test email, then send it." }; // Confirms, with the next step.
} // End of saveAnnouncement.

// Deletes a draft (sent announcements are kept as a record).
export async function deleteAnnouncement(_prev: FormState, formData: FormData): Promise<FormState> { // Takes the form; gives back a message.
  await requireAdmin(); // Full admins with two-step sign-in only.
  const id = z.uuid().safeParse(formData.get("id")); // Checks the draft's id.
  if (!id.success) return { error: "That draft was not found." }; // Not a real id.
  const supabase = await createClient(); // Connects to the database.
  const { error } = await supabase.rpc("announcement_delete", { p_id: id.data }); // Deletes it (drafts only).
  if (error) return { error: plainError(error) }; // Failed: plain message.
  refresh(); // Refreshes the pages.
  return { message: "Draft deleted." }; // Confirms.
} // End of deleteAnnouncement.

// Emails the draft to the admin themselves, straight away, so they can see
// it in their own inbox before families do. Families are not emailed.
export async function sendTestAnnouncement(_prev: FormState, formData: FormData): Promise<FormState> { // Takes the form; gives back a message.
  const viewer = await requireAdmin(); // Full admins with two-step sign-in only.
  const id = z.uuid().safeParse(formData.get("id")); // Checks the draft's id.
  if (!id.success) return { error: "That draft was not found." }; // Not a real id.
  const supabase = await createClient(); // Connects to the database.
  const { data } = await supabase.from("announcements").select("title, body").eq("id", id.data).maybeSingle(); // Reads the draft (the access rules let full admins read it).
  if (!data) return { error: "That draft was not found." }; // Not there.
  const problem = await sendEmails([{ // Sends one email:
    id: randomUUID(), // with a one-off id (so it is never mistaken for a repeat),
    email: viewer.email, // to the admin's own email,
    first_name: viewer.fullName.trim().split(" ")[0] || null, // greeting them by first name,
    subject: `Test: ${data.title}`, // marked as a test in the subject,
    body: data.body, // with the message,
    link: "/home", // a button to their Overview,
    button: "Open the CLG app", // with the usual words,
    footer: "This is a test copy of an announcement. Families have not been sent anything yet.", // and small print saying it is only a test.
  }]); // End of the email.
  if (problem) return { error: "The test email could not be sent. Please try again later, or check that email is set up in Vercel." }; // Failed: plain message (details are in the server log).
  return { message: `A test email is on its way to ${viewer.email}. Families have not been sent anything.` }; // Confirms.
} // End of sendTestAnnouncement.

// Sends the draft to every family contact in its audience. The form carries
// the number of people shown in the preview, and the admin must tick that
// they have checked it.
export async function sendAnnouncement(_prev: FormState, formData: FormData): Promise<FormState> { // Takes the form; gives back a message.
  await requireAdmin(); // Full admins with two-step sign-in only.
  const parsed = z.object({ // The rules:
    id: z.uuid(), // which draft,
    expected: z.coerce.number().int().min(1), // the number of people in the preview,
    confirm: z.literal("on", { message: "Please tick the box to say you have checked the preview." }), // the "I have checked" tick.
  }).safeParse(Object.fromEntries(formData)); // Checks the form.
  if (!parsed.success) return { error: parsed.error.issues[0].message }; // Shows the first rule that failed.
  const supabase = await createClient(); // Connects to the database.
  const { data, error } = await supabase.rpc("announcement_send", { p_id: parsed.data.id, p_expected: parsed.data.expected }); // Sends it.
  if (error) return { error: plainError(error) }; // Failed: plain message (for example, the number changed).
  refresh(); // Refreshes the pages.
  return { message: `Sent to ${data} ${data === 1 ? "person" : "people"}. Emails go out within 5 minutes (or when quiet hours end, for anyone who has turned them on).` }; // Confirms, with when emails go.
} // End of sendAnnouncement.

// The person marks an announcement as read, so it leaves their Overview.
export async function markAnnouncementRead(_prev: FormState, formData: FormData): Promise<FormState> { // Takes the form; gives back a message.
  await requireViewer(); // Makes sure someone is signed in.
  const id = z.uuid().safeParse(formData.get("id")); // Checks the announcement's id.
  if (!id.success) return { error: "That notice was not found." }; // Not a real id.
  const supabase = await createClient(); // Connects to the database.
  const { error } = await supabase.rpc("announcement_mark_read", { p_id: id.data }); // Marks it read (only their own).
  if (error) return { error: plainError(error) }; // Failed: plain message.
  revalidatePath("/home"); // Refreshes the Overview.
  return { message: "Marked as read." }; // Confirms.
} // End of markAnnouncementRead.
