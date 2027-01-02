// Summary: drafting feedback hours actions (Carla, 9 Dec 2026). A tutor (or
// an admin) records drafting feedback given to a student, and the owner or
// a Finance admin adds hours to a student's balance. The database checks who
// may do each one and the hours left, so these only check the form.
//
"use server"; // Marks every function in this file as a server action (it runs only on the server).

import { revalidatePath } from "next/cache"; // Lets the code refresh pages after a change, so they show the new data.
import { z } from "zod"; // The form-checking library.
import { PAY, requireAdminLevel, requireViewer } from "@/lib/auth"; // The owner and Finance admin group, and the sign-in and admin-level checks.
import type { FormState } from "@/lib/forms"; // The shape of a form's reply (error or message), for type checking.
import { createClient } from "@/lib/supabase/server"; // Connects to the database as the signed-in person.
import { ownWords } from "@/lib/db-words"; // Tells the database's own plain refusals apart from its built-in technical messages.

// Turns a database error into a reply: the database's own refusals are
// written for people, so they are shown as they are.
function plain(error: { code?: string; message: string }, fallback: string): FormState { // Takes the error and the general message.
  const ours = ownWords(error, ["42501", "22023"]); // True for the database's own plain refusals.
  return { error: ours ? `${error.message}.` : fallback }; // Shows that message, or the general one.
} // End of plain.

// Reads typed hours (such as "1.5" or "1,5") as whole minutes, or null.
function minutesFrom(text: string): number | null { // Takes the typed hours.
  const hours = Number(text.replace(",", ".")); // Reads the number (allowing a comma).
  return Number.isFinite(hours) && hours > 0 ? Math.round(hours * 60) : null; // Whole minutes, or null when it is not a number above 0.
} // End of minutesFrom.

// A tutor (or an admin) records drafting feedback given to a student. For
// a tutor it also goes on their My pay hours for approval.
export async function logDrafting(_prev: FormState, formData: FormData): Promise<FormState> { // Takes the form's last reply (unused) and its fields.
  await requireViewer(); // Makes sure someone is signed in.
  const parsed = z // Checks the form has:
    .object({ // (the rules:)
      student_id: z.uuid(), // a student,
      day: z.string().regex(/^\d{4}-\d{2}-\d{2}$/), // a day,
      hours: z.string().trim().min(1), // the hours,
      note: z.string().trim().min(3).max(300), // and what was reviewed.
    }) // (end of the rules)
    .safeParse(Object.fromEntries(formData)); // (from the form's fields)
  if (!parsed.success) return { error: "Please choose the student and the day, enter the hours, and say what you reviewed." }; // Problem: asks for each part.
  const minutes = minutesFrom(parsed.data.hours); // The hours as minutes.
  if (minutes === null) return { error: "Please enter the hours as a number, for example 1.5." }; // Problem: not a number.
  const supabase = await createClient(); // Connects to the database as the signed-in person.
  const { error } = await supabase.rpc("drafting_log", { p_student: parsed.data.student_id, p_day: parsed.data.day, p_minutes: minutes, p_note: parsed.data.note }); // Asks the database to record it.
  if (error) return plain(error, "Could not record the drafting feedback. Please try again."); // Failed: plain message.
  revalidatePath("/pay"); // Refreshes My pay, so the hours entry and balance show.
  return { message: "Recorded. It is on your hours below for CLG to approve." }; // Confirms it.
} // End of logDrafting.

// The owner or a Finance admin adds drafting hours to a student's balance
// for this year.
export async function addDraftingHours(_prev: FormState, formData: FormData): Promise<FormState> { // Takes the form's last reply (unused) and its fields.
  await requireAdminLevel(PAY); // The owner and Finance admins only.
  const parsed = z // Checks the form has:
    .object({ student_id: z.uuid(), hours: z.string().trim().min(1), note: z.string().trim().min(3).max(300) }) // a student, the hours and a reason,
    .safeParse(Object.fromEntries(formData)); // (from the form's fields).
  if (!parsed.success) return { error: "Please choose the student, enter the hours and give a reason." }; // Problem: asks for each part.
  const minutes = minutesFrom(parsed.data.hours); // The hours as minutes.
  if (minutes === null) return { error: "Please enter the hours as a number, for example 2." }; // Problem: not a number.
  const supabase = await createClient(); // Connects to the database as the signed-in person.
  const { error } = await supabase.rpc("drafting_add_hours", { p_student: parsed.data.student_id, p_minutes: minutes, p_note: parsed.data.note }); // Asks the database to add them.
  if (error) return plain(error, "Could not add the hours. Please try again."); // Failed: plain message.
  revalidatePath("/admin/billing"); // Refreshes the admin billing page.
  return { message: "Hours added." }; // Confirms it.
} // End of addDraftingHours.
