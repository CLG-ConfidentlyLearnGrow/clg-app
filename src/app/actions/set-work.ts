// Summary: server actions for "set work" (Carla, 27 Dec 2026): full admins
// set admin work for a tutor and cancel it; a tutor marks their own set
// work done, saying what they did. The database checks again who may do
// each step.
//
"use server"; // Marks every function in this file as a server action (it runs only on the server).

import { revalidatePath } from "next/cache"; // Lets the code refresh pages after a change, so they show the new data.
import { z } from "zod"; // The form-checking library.
import { requireAdmin, requireViewer } from "@/lib/auth"; // Checks for a full admin, and for anyone signed in.
import type { FormState } from "@/lib/forms"; // The shape of a form's reply (error or message), for type checking.
import { createClient } from "@/lib/supabase/server"; // Connects to the database as the signed-in person.
import { ownWords } from "@/lib/db-words"; // Tells the database's own plain refusals apart from its built-in technical messages.

const uuid = z.uuid(); // The rule for a proper id.

// Turns a database error into a reply: its own plain message, or a general one.
function plain(error: { code?: string; message: string } | null, fallback: string): FormState { // Takes the error and a general message.
  if (!error) return {}; // No error: nothing to report.
  const ours = ownWords(error, ["42501", "22023", "23514"]); // True for the database's own plain refusals.
  return { error: ours ? `${error.message}.` : fallback }; // Shows that message, or the general one.
} // End of plain.

// Refreshes the pages that show set work.
function refresh() { // No inputs.
  revalidatePath("/admin/training", "layout"); // The training admin page,
  revalidatePath("/training", "layout"); // the tutor's Training page,
  revalidatePath("/dashboard", "layout"); // and the Overview pages.
} // End of refresh.

// The checks for new set work.
const newWorkSchema = z.object({ // The form's fields:
  account_id: uuid, // the tutor,
  title: z.string().trim().min(2).max(150), // a short name (2 to 150 characters),
  details: z.string().trim().max(2000), // what to do (up to 2,000 characters),
  minutes: z.coerce.number().int().min(5).max(480), // about how long it takes (5 minutes to 8 hours),
  due_on: z.union([z.literal(""), z.iso.date()]), // and an optional due date.
}); // End of the checks.

// A full admin sets work for a tutor.
export async function addSetWork(_prev: FormState, formData: FormData): Promise<FormState> { // Gets the last reply and the form.
  await requireAdmin(); // Only owner and operations admins.
  const f = newWorkSchema.safeParse({ // Reads and checks the fields:
    account_id: formData.get("account_id"), // the tutor,
    title: formData.get("title"), // the name,
    details: formData.get("details") ?? "", // the details,
    minutes: formData.get("minutes"), // the minutes,
    due_on: formData.get("due_on") ?? "", // and the due date.
  }); // End of the reading.
  if (!f.success) return { error: "Please choose a tutor, give a short name (2 to 150 letters), and minutes between 5 and 480." }; // Problem: says what is needed.
  const supabase = await createClient(); // Connects to the database.
  const { error } = await supabase.rpc("set_work_add", { // Asks the database to add it:
    p_account: f.data.account_id, // the tutor,
    p_title: f.data.title, // the name,
    p_details: f.data.details, // the details,
    p_minutes: f.data.minutes, // the minutes,
    p_due: f.data.due_on || null, // and the due date (blank: none).
  }); // End of the request.
  if (error) return plain(error, "Could not set the work. Please try again."); // Failed: plain message.
  refresh(); // Refreshes the pages.
  return { message: "Set. The tutor sees it on their Training page." }; // Says it is done.
} // End of addSetWork.

// A full admin cancels set work that is no longer needed.
export async function cancelSetWork(_prev: FormState, formData: FormData): Promise<FormState> { // Gets the last reply and the form.
  await requireAdmin(); // Only owner and operations admins.
  const id = uuid.safeParse(formData.get("id")); // Reads and checks the set work's id.
  if (!id.success) return { error: "Something went wrong. Please reload the page." }; // Problem: asks to reload.
  const supabase = await createClient(); // Connects to the database.
  const { error } = await supabase.rpc("set_work_cancel", { p_id: id.data }); // Asks the database to cancel it.
  if (error) return plain(error, "Could not cancel it. Please try again."); // Failed: plain message.
  refresh(); // Refreshes the pages.
  return { message: "Cancelled." }; // Says it is done.
} // End of cancelSetWork.

// A tutor marks their own set work done, saying what they did.
export async function finishSetWork(_prev: FormState, formData: FormData): Promise<FormState> { // Gets the last reply and the form.
  await requireViewer(); // Anyone signed in (the database checks it is their own).
  const id = uuid.safeParse(formData.get("id")); // Reads and checks the set work's id.
  if (!id.success) return { error: "Something went wrong. Please reload the page." }; // Problem: asks to reload.
  const note = String(formData.get("note") ?? "").trim().slice(0, 1000); // What they did (up to 1,000 characters).
  if (note.length < 3) return { error: "Please say briefly what you did." }; // No note: asks for one.
  const supabase = await createClient(); // Connects to the database.
  const { error } = await supabase.rpc("set_work_done", { p_id: id.data, p_note: note }); // Asks the database to mark it done.
  if (error) return plain(error, "Could not save it. Please try again."); // Failed: plain message.
  refresh(); // Refreshes the pages.
  return { message: "Marked done. Thank you." }; // Says it is done.
} // End of finishSetWork.
