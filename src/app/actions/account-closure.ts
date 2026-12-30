// Summary: server actions for "Take a break", deletion requests and "Keep
// my account" (Carla, 30 Dec 2026). Families and learners use the first
// group on Your privacy; the owner uses the second group on the admin
// privacy page. The database checks who may do each one.
// See docs/features/take-a-break-and-delete-requests.md.
//
"use server"; // Marks every function in this file as a server action (it runs only on the server).

import { revalidatePath } from "next/cache"; // Lets the code refresh pages after a change, so they show the new data.
import { z } from "zod"; // The form-checking library.
import { requireAdmin, requireViewer } from "@/lib/auth"; // Makes sure someone is signed in, or is a full admin.
import { readableError } from "@/lib/account-closure"; // Turns database errors into messages for people.
import type { FormState } from "@/lib/forms"; // The form reply shape.
import { createClient } from "@/lib/supabase/server"; // Connects to the database as the signed-in person.

// Refreshes both privacy pages after a change.
function refresh() {
  revalidatePath("/my-privacy"); // the person's Your privacy page,
  revalidatePath("/admin/privacy"); // and the admin privacy page.
} // End of refresh.

// ---------------------------------------------------------------------------
// For families and learners
// ---------------------------------------------------------------------------

// The rules for starting a break:
const breakSchema = z.object({
  family_id: z.uuid({ message: "Please choose the family." }), // which family,
  reason: z.string().trim().max(500, "Please keep the reason under 500 characters.").optional(), // and why (optional).
}); // End of the rules.

// Starts a break for a family.
export async function startBreak(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireViewer(); // Makes sure someone is signed in.
  const parsed = breakSchema.safeParse(Object.fromEntries(formData)); // Checks the form against the rules.
  if (!parsed.success) return { error: parsed.error.issues[0].message }; // Shows the first rule that failed.
  const supabase = await createClient(); // Connects to the database as the signed-in person.
  const { error } = await supabase.rpc("family_break_start", { p_family: parsed.data.family_id, p_reason: parsed.data.reason || undefined }); // Asks the database to start the break.
  if (error) return { error: readableError(error, "We could not start the break. Please try again, or message CLG in the help chat.") ?? "" }; // Failed: the database's words, or a general message.
  refresh(); // Refreshes the pages.
  return { message: "Your break has started. Press \"Come back\" whenever you are ready to book again." }; // Confirms and says how to come back.
} // End of startBreak.

// Ends a family's break ("Come back").
export async function endBreak(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireViewer(); // Makes sure someone is signed in.
  const family = z.uuid().safeParse(formData.get("family_id")); // Checks the family id.
  if (!family.success) return { error: "Please choose the family." }; // Missing or wrong: asks for it.
  const supabase = await createClient(); // Connects to the database as the signed-in person.
  const { error } = await supabase.rpc("family_break_end", { p_family: family.data }); // Asks the database to end the break.
  if (error) return { error: readableError(error, "We could not end the break. Please try again.") ?? "" }; // Failed: plain message.
  refresh(); // Refreshes the pages.
  return { message: "Welcome back. CLG has been told and will help you find a tutor and times again." }; // Confirms and says what happens next.
} // End of endBreak.

// Asks CLG to delete the person's login and/or the learners ticked.
export async function askToDelete(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireViewer(); // Makes sure someone is signed in.
  const own = formData.get("own") === "on"; // Whether "My login" is ticked.
  const people = formData.getAll("student").map(String).filter((id) => z.uuid().safeParse(id).success); // The learners ticked (ids only).
  const reason = String(formData.get("reason") ?? "").trim(); // Why (optional).
  if (!own && people.length === 0) return { error: "Please tick what you would like deleted." }; // Nothing ticked: asks for a choice.
  if (reason.length > 1000) return { error: "Please keep the reason under 1,000 characters." }; // Too long: says so.
  if (formData.get("understood") !== "on") return { error: "Please tick the box to say you have read what happens next." }; // The "I understand" box is needed.
  const supabase = await createClient(); // Connects to the database as the signed-in person.
  const { error } = await supabase.rpc("deletion_request_make", { p_own: own, p_students: people, p_reason: reason || undefined }); // Asks the database to save the request.
  if (error) return { error: readableError(error, "We could not send that. Please try again, or message CLG in the help chat.") ?? "" }; // Failed: plain message.
  refresh(); // Refreshes the pages.
  return { message: "Sent. CLG will check your request and reply within 28 days. You can follow it, or cancel it, below." }; // Confirms and says what happens next.
} // End of askToDelete.

// The person who asked cancels their deletion request.
export async function cancelDeletion(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireViewer(); // Makes sure someone is signed in.
  const id = z.uuid().safeParse(formData.get("id")); // Checks the request id.
  if (!id.success) return { error: "Please try again." }; // Missing or wrong: plain message.
  const supabase = await createClient(); // Connects to the database as the signed-in person.
  const { error } = await supabase.rpc("deletion_request_cancel", { p_id: id.data }); // Asks the database to cancel it.
  if (error) return { error: readableError(error, "We could not cancel it. Please try again.") ?? "" }; // Failed: plain message.
  refresh(); // Refreshes the pages.
  return { message: "Cancelled. Nothing has been deleted." }; // Confirms nothing was deleted.
} // End of cancelDeletion.

// Another parent says they do not agree with a deletion request.
export async function objectToDeletion(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireViewer(); // Makes sure someone is signed in.
  const parsed = z.object({ id: z.uuid(), why: z.string().trim().min(3, "Please say briefly why you do not agree.").max(1000, "Please keep it under 1,000 characters.") }).safeParse(Object.fromEntries(formData)); // Checks the request and the reason.
  if (!parsed.success) return { error: parsed.error.issues[0].message }; // Shows the first rule that failed.
  const supabase = await createClient(); // Connects to the database as the signed-in person.
  const { error } = await supabase.rpc("deletion_request_object", { p_id: parsed.data.id, p_why: parsed.data.why }); // Asks the database to record the objection.
  if (error) return { error: readableError(error, "We could not send that. Please try again.") ?? "" }; // Failed: plain message.
  refresh(); // Refreshes the pages.
  return { message: "Thank you. Nothing will be deleted until CLG has talked with you both and decided." }; // Confirms the request is paused.
} // End of objectToDeletion.

// "Keep my account": keeps the person's login and their learners' records.
export async function keepMyAccount(): Promise<FormState> {
  await requireViewer(); // Makes sure someone is signed in.
  const supabase = await createClient(); // Connects to the database as the signed-in person.
  const { error } = await supabase.rpc("retention_keep_mine"); // Asks the database to keep them.
  if (error) return { error: readableError(error, "We could not save that. Please try again.") ?? "" }; // Failed: plain message.
  refresh(); // Refreshes the pages.
  return { message: "Thank you. CLG will keep your account and your learners' records." }; // Confirms.
} // End of keepMyAccount.

// ---------------------------------------------------------------------------
// For the owner (the database refuses anyone else)
// ---------------------------------------------------------------------------

// The rules for an owner's decision on a request:
const decisionSchema = z.object({
  id: z.uuid(), // which request,
  decision: z.enum(["approve", "refuse", "delete_now", "refund_done"], { message: "Please choose what to do." }), // what to do,
  words: z.string().trim().max(2000, "Please keep it under 2,000 characters.").optional(), // words to the asker (a note, or the reason for refusing),
}); // End of the rules.

// The owner decides on a deletion request.
export async function decideDeletion(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireAdmin(); // Makes sure the person is a full admin (the database checks for the owner).
  const parsed = decisionSchema.safeParse(Object.fromEntries(formData)); // Checks the form against the rules.
  if (!parsed.success) return { error: parsed.error.issues[0].message }; // Shows the first rule that failed.
  const { id, decision, words } = parsed.data; // The request, the decision and the words.
  if (decision === "delete_now" && formData.get("checked") !== "on") return { error: "Tick the box to confirm you have checked this. Deleting cannot be undone." }; // Deleting now needs a tick.
  const supabase = await createClient(); // Connects to the database as the signed-in person.
  const { error } = // Asks the database to carry out the decision:
    decision === "approve" ? await supabase.rpc("deletion_request_approve", { p_id: id, p_note: words || undefined }) // approve (with an optional note),
    : decision === "refuse" ? await supabase.rpc("deletion_request_refuse", { p_id: id, p_reason: words ?? "" }) // refuse (with the reason),
    : decision === "delete_now" ? await supabase.rpc("deletion_request_delete_now", { p_id: id }) // delete straight away,
    : await supabase.rpc("deletion_request_refund_done", { p_id: id }); // or mark the refund done.
  if (error) return { error: readableError(error, "We could not save that. Please try again.") ?? "" }; // Failed: plain message.
  refresh(); // Refreshes the pages.
  const done: Record<typeof decision, string> = { // What to say for each decision:
    approve: "Approved. The information will be deleted in 14 days unless the person cancels.", // approved,
    refuse: "Refused. The person can see your reason on their Your privacy page.", // refused,
    delete_now: "Deleted. Remember to refund any prepaid sessions shown.", // deleted,
    refund_done: "Refund marked as done.", // refund done.
  }; // End of the messages.
  return { message: done[decision] }; // Confirms.
} // End of decideDeletion.
