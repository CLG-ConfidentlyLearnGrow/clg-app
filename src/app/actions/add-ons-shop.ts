// Summary: the add-ons shop's actions (Carla, 4 Dec 2026). The person who
// pays buys or cancels an add-on for a student in Billing; CLG's admins mark
// a one-off add-on delivered. The database checks who may do each one and
// writes the invoices, so these only check the form and pass it on.
//
"use server"; // Marks every function in this file as a server action (it runs only on the server).

import { revalidatePath } from "next/cache"; // Lets the code refresh pages after a change, so they show the new data.
import { z } from "zod"; // The form-checking library.
import { FINANCE, requireAdminLevel, requireViewer } from "@/lib/auth"; // The billing admin group, and the sign-in and admin-level checks.
import type { FormState } from "@/lib/forms"; // The shape of a form's reply (error or message), for type checking.
import { createClient } from "@/lib/supabase/server"; // Connects to the database as the signed-in person.
import { ownWords } from "@/lib/db-words"; // Tells the database's own plain refusals apart from its built-in technical messages.

// Turns a database error into a reply. The shop's own refusals are written
// for people, so they are shown as they are; anything else gets a general
// message.
function plain(error: { code?: string; message: string }, fallback: string): FormState { // Takes the error and the general message.
  const ours = ownWords(error, ["42501", "22023"]); // True for the shop's own plain refusals.
  return { error: ours ? error.message : fallback }; // Shows that message, or the general one.
} // End of plain.

// The person who pays buys an add-on for one of their students. One-off
// add-ons are invoiced straight away; ongoing ones are invoiced for the
// first period (weekly, per term or yearly) and renew by themselves.
export async function buyAddOn(_prev: FormState, formData: FormData): Promise<FormState> { // Takes the form's last reply (unused) and its fields.
  await requireViewer(); // Makes sure someone is signed in.
  const parsed = z // Checks the form has:
    .object({ // (the rules:)
      student_id: z.uuid(), // a student,
      item: z.string().regex(/^[a-z0-9_]{2,40}$/), // an add-on from the list,
      pay_every: z.enum(["once", "week", "term", "year"]), // how often it is paid,
      subject: z.string().trim().max(100).optional(), // and a subject (materials only).
    }) // (end of the rules)
    .safeParse(Object.fromEntries(formData)); // (from the form's fields)
  if (!parsed.success) return { error: "Please choose the student, the add-on and how often to pay." }; // Problem: asks for each choice.
  const supabase = await createClient(); // Connects to the database as the signed-in person.
  const { error } = await supabase.rpc("shop_buy", { // Asks the database to record the order and make its invoice:
    p_student: parsed.data.student_id, // for this student,
    p_item: parsed.data.item, // this add-on,
    p_pay_every: parsed.data.pay_every, // paid this often,
    p_subject: parsed.data.subject || null, // for this subject (if any).
  }); // (end of the request)
  if (error) return plain(error, "Could not buy the add-on. Please try again."); // Failed: plain message.
  revalidatePath("/billing"); // Refreshes the family billing page, so the order and invoice show.
  return { message: "Thank you. The invoice is under Invoices below and will be taken from your saved card or bank account. The add-on starts once it is paid." }; // Confirms it, and says what happens next.
} // End of buyAddOn.

// The person who pays (or an admin) cancels an add-on. An ongoing add-on
// stops at the end of the period already paid for; an unpaid one is
// cancelled with its invoice.
export async function cancelAddOn(_prev: FormState, formData: FormData): Promise<FormState> { // Takes the form's last reply (unused) and its fields.
  await requireViewer(); // Makes sure someone is signed in.
  const order = z.uuid().safeParse(formData.get("order_id")); // Reads and checks the order's id.
  if (!order.success) return { error: "Something went wrong. Please refresh the page and try again." }; // Problem: asks them to try again.
  const supabase = await createClient(); // Connects to the database as the signed-in person.
  const { error } = await supabase.rpc("shop_cancel", { p_order: order.data }); // Asks the database to cancel it.
  if (error) return plain(error, "Could not cancel the add-on. Please try again."); // Failed: plain message.
  revalidatePath("/billing"); // Refreshes the family billing page.
  revalidatePath("/admin/billing"); // Refreshes the admin billing page too.
  return { message: "Cancelled. Nothing more will be charged for it." }; // Confirms it.
} // End of cancelAddOn.

// An admin marks a paid one-off add-on as delivered, with an optional note.
export async function markAddOnDelivered(_prev: FormState, formData: FormData): Promise<FormState> { // Takes the form's last reply (unused) and its fields.
  await requireAdminLevel(FINANCE); // Owner, operations and Finance admins (who see the orders on the billing page).
  const parsed = z // Checks the form has:
    .object({ order_id: z.uuid(), note: z.string().trim().max(500).optional() }) // an order and an optional note,
    .safeParse(Object.fromEntries(formData)); // (from the form's fields).
  if (!parsed.success) return { error: "Please keep the note under 500 characters." }; // Problem: the note is too long.
  const supabase = await createClient(); // Connects to the database as the signed-in person.
  const { error } = await supabase.rpc("shop_mark_delivered", { p_order: parsed.data.order_id, p_note: parsed.data.note || null }); // Asks the database to mark it delivered.
  if (error) return plain(error, "Could not mark it delivered. Please try again."); // Failed: plain message.
  revalidatePath("/admin/billing"); // Refreshes the admin billing page.
  revalidatePath("/billing"); // Refreshes the family billing page, so the family sees it was delivered.
  return { message: "Marked delivered." }; // Confirms it.
} // End of markAddOnDelivered.
