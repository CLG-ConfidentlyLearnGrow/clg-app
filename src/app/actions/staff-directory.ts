// Summary: the staff directory module: job titles, adding and removing
// roles, removing someone who has left CLG, and sending staff sign-in or
// invitation links.
//
"use server"; // Marks every function in this file as a server action (it runs only on the server).

import { revalidatePath } from "next/cache"; // Lets the code refresh pages after a change, so they show the new data.
import { z } from "zod"; // The form-checking library.
import { inviteStaff } from "@/app/actions/admin"; // Sends staff invitation links.
import { requireAdmin, requireAdminLevel } from "@/lib/auth"; // Makes sure the person is a full admin, or an admin at the right level.
import { emailSignInLink } from "@/lib/email/sign-in-link"; // Emails a sign-in link to someone who already has an account.
import type { FormState } from "@/lib/forms"; // The shape of a form's reply (error or message), for type checking.
import { createAdminClient } from "@/lib/supabase/admin"; // The all-powerful database helper (secret key).
import { createClient } from "@/lib/supabase/server"; // Connects to the database as the signed-in person.
import { endEmploymentInXero } from "@/lib/billing/staff-xero"; // Billing's step that ends someone's employment in Xero.
import { XERO_LEAVING_CODES } from "@/lib/billing/payroll"; // The tax office's reasons for leaving, as Xero takes them.

// Staff directory module: job titles, roles and links. Every action checks
// the admin's level here, and the database checks again.

// The rules for the job title form:
const titleSchema = z.object({
  account_id: z.uuid(), // whose title,
  job_title: z.string().trim().max(80, "Keep the job title to 80 characters or fewer."), // the title (up to 80 letters; blank removes it).
}); // End of the rules.

// Saves (or removes) a staff member's job title.
export async function setJobTitle(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireAdmin(); // Makes sure the person is a full admin (sends anyone else away).
  const parsed = titleSchema.safeParse(Object.fromEntries(formData)); // Checks the form against the rules.
  if (!parsed.success) return { error: parsed.error.issues[0].message }; // Shows the first rule that failed.
  const { account_id, job_title } = parsed.data; // The checked values.
  if (job_title.length === 1) return { error: "A job title needs at least 2 characters." }; // One letter isn't a title.

  const supabase = await createClient(); // Connects to the database as the signed-in person.
  const { error } = await supabase.rpc("set_staff_job_title", { p_account: account_id, p_title: job_title }); // Asks the database to save it.
  if (error) { // It failed:
    const plain = ["42501", "22023"].includes(error.code ?? "") && !/^permission denied for /.test(error.message); // true for the database's own plain refusals,
    return { error: plain ? `${error.message}.` : "Could not save the job title. Please try again." }; // shows that message, or a general one.
  } // End of the failure case.
  revalidatePath("/admin/staff"); // Refreshes the staff page.
  return { message: job_title ? "Saved" : "Removed" }; // Confirms saved or removed.
} // End of setJobTitle.

// ---------------------------------------------------------------------------
// Roles
// ---------------------------------------------------------------------------

const ROLE_WORDS: Record<string, string> = { tutor: "tutor", admin: "admin", parent: "Family", student: "student" }; // The word for each role in messages.

// The rules for adding a role:
const addSchema = z.object({
  account_id: z.uuid(), // whose account,
  role: z.enum(["tutor", "admin", "parent"], "Choose a role to add."), // tutor, admin or parent,
  level: z.enum(["operations", "support", "finance"]).optional(), // and the admin level (only for admins).
}); // End of the rules.

// Owner or operations gives a staff member another role. Only the owner can
// add admins; the database checks this again.
export async function addRole(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireAdmin(); // Makes sure the person is a full admin (sends anyone else away).
  const parsed = addSchema.safeParse(Object.fromEntries(formData)); // Checks the form against the rules.
  if (!parsed.success) return { error: parsed.error.issues[0].message }; // Shows the first rule that failed.
  const { account_id, role } = parsed.data; // The checked values.
  const level = role === "admin" ? (parsed.data.level ?? "operations") : null; // The admin level (operations by default), only for admins.

  const supabase = await createClient(); // Connects to the database as the signed-in person.
  const { error } = await supabase.rpc("admin_add_role", { p_account: account_id, p_role: role, p_level: level }); // Asks the database to add the role.
  if (error) { // It failed:
    const plain = ["42501", "22023", "23505"].includes(error.code ?? "") && !/^permission denied for /.test(error.message); // true for the database's own plain refusals,
    return { error: plain ? `${error.message}.` : "Could not add the role. Please try again." }; // shows that message, or a general one.
  } // End of the failure case.
  revalidatePath("/admin/staff"); // Refreshes the staff page.
  revalidatePath("/admin"); // Refreshes the admin pages.
  const extra = // An extra note for the message:
    role === "tutor" // for tutors,
      ? " They will need confirmed checks before they are matched with students." // checks are needed before matching,
      : role === "admin" // for admins,
        ? " They will see the admin tools next time they open a page (two-step login needed)." // two-step login is needed,
        : " Any child they add needs an admin to confirm the link."; // for parents, children need confirming.
  return { message: `Added the ${ROLE_WORDS[role]} role.${extra}` }; // Confirms the role was added, with the note.
} // End of addRole.

// The rules for removing a role:
const removeSchema = z.object({
  account_id: z.uuid(), // whose account,
  role: z.enum(["tutor", "admin", "parent", "student"], "Choose a role to remove."), // which role,
  confirm_name: z.string().trim().min(1, "Type the person's full name to confirm."), // their full name typed to confirm.
  end_in_xero: z.literal("on").optional(), // the "end their employment in Xero too" tick box (ticked or not),
  xero_reason: z.enum(XERO_LEAVING_CODES).optional(), // and the reason Xero sends to the tax office.
}); // End of the rules.

// The owner takes away one role. Records are kept under the usual keeping
// rules (see docs/features/remove-roles-delete-accounts.md).
export async function removeRole(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireAdminLevel(["owner"]); // Owner only.
  const parsed = removeSchema.safeParse(Object.fromEntries(formData)); // Checks the form against the rules.
  if (!parsed.success) return { error: parsed.error.issues[0].message }; // Shows the first rule that failed.
  const { account_id, role, confirm_name } = parsed.data; // The checked values.

  const supabase = await createClient(); // Connects to the database as the signed-in person.
  const { error } = await supabase.rpc("admin_remove_role", { // Asks the database to remove the role:
    p_account: account_id, // from this account,
    p_role: role, // this role,
    p_confirm_name: confirm_name, // with the typed name as a check.
  }); // End of the request.
  if (error) { // It failed:
    const plain = ["42501", "22023", "23514"].includes(error.code ?? "") && !/^permission denied for /.test(error.message); // true for the database's own plain refusals,
    return { error: plain ? `${error.message}.` : "Could not remove the role. Please try again." }; // shows that message, or a general one.
  } // End of the failure case.
  revalidatePath("/admin/staff"); // Refreshes the staff page.
  revalidatePath("/admin"); // Refreshes the admin pages.
  return { message: `Removed the ${ROLE_WORDS[role]} role. Their records are kept under the usual keeping rules.` }; // Confirms, noting records are kept.
} // End of removeRole.

// ---------------------------------------------------------------------------
// Leaving CLG
// ---------------------------------------------------------------------------

// The reasons someone may leave, as the database expects them.
const LEAVING_REASONS = ["own_study_or_work", "moved", "pay", "hours", "workload", "personal", "contract_ended", "clg_ended", "other"] as const; // The fixed list of reasons.

// The rules for removing someone from the team:
const leaveSchema = z.object({
  account_id: z.uuid(), // whose account,
  left_on: z.iso.date("Enter their last day."), // their last day (a real date),
  reason: z.enum(LEAVING_REASONS, "Choose why they left."), // why they left (from the list),
  details: z.string().trim().max(1000, "Keep the note to 1,000 characters or fewer.").optional(), // an optional short note,
  confirm_name: z.string().trim().min(1, "Type the person's full name to confirm."), // their full name typed to confirm.
  end_in_xero: z.literal("on").optional(), // the "end their employment in Xero too" tick box (ticked or not),
  xero_reason: z.enum(XERO_LEAVING_CODES).optional(), // and the reason Xero sends to the tax office.
}); // End of the rules.

// The owner removes someone who has left CLG: their tutor and admin access
// ends, they're signed out, and their last day and reason are written down.
// Records CLG must keep (pay, sessions, checks) stay. The database does
// every step together and checks the owner again. See
// docs/features/staff-leaving.md.
export async function removeFromTeam(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireAdminLevel(["owner"]); // Owner only.
  const parsed = leaveSchema.safeParse(Object.fromEntries(formData)); // Checks the form against the rules.
  if (!parsed.success) return { error: parsed.error.issues[0].message }; // Shows the first rule that failed.
  const { account_id, left_on, reason, details, confirm_name, end_in_xero, xero_reason } = parsed.data; // The checked values.
  if (end_in_xero && !xero_reason) return { error: "Choose the reason to send to Xero, or untick ending their employment in Xero." }; // Xero needs a reason.

  const supabase = await createClient(); // Connects to the database as the signed-in person.
  const { error } = await supabase.rpc("staff_leave", { // Asks the database to remove them:
    p_account: account_id, // this person,
    p_left_on: left_on, // their last day,
    p_reason: reason, // why they left,
    p_details: details || null, // the note (or none),
    p_confirm_name: confirm_name, // and the typed name as a check.
  }); // End of the request.
  if (error) { // It failed:
    const plain = ["42501", "22023", "23514"].includes(error.code ?? "") && !/^permission denied for /.test(error.message); // true for the database's own plain refusals,
    return { error: plain ? `${error.message}.` : "Could not remove them from the team. Please try again." }; // shows that message, or a general one.
  } // End of the failure case.
  revalidatePath("/admin/staff"); // Refreshes the staff page.
  revalidatePath("/admin"); // Refreshes the admin pages.
  revalidatePath("/admin/billing"); // Refreshes billing, where the Xero to-do list is.
  const done = "Done. They have been removed from the team and signed out. Their records are kept for 7 years."; // What happened in the app.
  if (!end_in_xero || !xero_reason) { // The owner chose not to change Xero from here:
    return { message: `${done} Remember to end their employment in Xero too; it is on the Xero to-do list on Admin > Billing > Staff pay.` }; // reminds them.
  } // End of that case.
  const xero = await endEmploymentInXero(account_id, left_on, xero_reason); // Ends their employment in Xero (never throws).
  return { message: `${done} ${xero.note}` }; // Confirms, with what happened in Xero.
} // End of removeFromTeam.

// ---------------------------------------------------------------------------
// Links
// ---------------------------------------------------------------------------

const accountSchema = z.object({ account_id: z.uuid() }); // The rules: one account id.

// Emails a staff member a link to sign in: a link to choose their password
// if they've never signed in, otherwise a password reset link. If the email
// can't be sent, the admin gets the link to pass on themselves.
export async function sendStaffLoginLink(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireAdmin(); // Makes sure the person is a full admin (sends anyone else away).
  const parsed = accountSchema.safeParse(Object.fromEntries(formData)); // Checks the form.
  if (!parsed.success) return { error: "Something went wrong. Please refresh the page and try again." }; // Problem: asks to refresh.

  // Checked with the admin's own access first: only staff in the directory.
  const supabase = await createClient(); // Connects to the database as the signed-in person.
  const { data } = await supabase.rpc("staff_directory"); // Reads the staff directory (only staff the admin can see).
  const person = ((data ?? []) as { account_id: string; full_name: string; email: string | null; left_on: string | null }[]).find( // Finds this person in it:
    (p) => p.account_id === parsed.data.account_id, // by account id.
  ); // End of the search.
  if (!person) return { error: "That person is not in the staff directory." }; // Not found: says so.
  if (person.left_on) return { error: `${person.full_name} has left CLG. Add a role first to bring them back, then send a link.` }; // Former staff get no sign-in link.
  if (!person.email) return { error: `We do not have an email for ${person.full_name}.` }; // No email: says so.
  const email = person.email; // Their email.

  const admin = createAdminClient(); // Connects with full access.
  const user = await admin.auth.admin.getUserById(person.account_id); // Reads their sign-in account.
  if (user.error || !user.data.user) return { error: "We could not check that account. Please try again." }; // Couldn't read it: plain message.
  const neverSignedIn = !user.data.user.last_sign_in_at; // True if they've never signed in.

  // Sent through Resend like staff invitations (not Supabase's own email),
  // with a fresh link every time, so it can be re-sent as often as needed.
  const sent = await emailSignInLink( // Emails the link:
    email, // to their address,
    neverSignedIn ? "Your link to sign in to the CLG app" : "Set a new password for the CLG app", // with a subject to match,
    neverSignedIn // and a message to match:
      ? "Use the button to choose your password and sign in to the CLG app." // for someone who's never signed in,
      : "Use the button to choose a new password and sign in to the CLG app. This also unlocks your account if it was locked.", // for everyone else.
  ); // End of sending.
  if (sent.sent) { // It sent:
    return { // tells the admin:
      message: neverSignedIn // if never signed in,
        ? `We have emailed ${email} a new link to choose a password and sign in. It can take a few minutes; ask them to check junk or spam too.` // a new link to choose a password,
        : `We have emailed ${email} a link to set a new password. It can take a few minutes; ask them to check junk or spam too.`, // otherwise a link to set a new password.
    }; // End of the message.
  } // End of the sent case.
  console.error("Staff login link email failed:", sent.problem); // Notes the email failure in the server log.
  if (!sent.link) return { error: "We could not make a new link. Please try again." }; // No link either: tells the admin plainly.
  return { // Gives the admin the link to send themselves:
    message: `The email could not be sent. Copy this link and send it to ${email} yourself (for example from your own CLG email). It works once, for one hour: ${sent.link}`, // (the message, with the link)
  }; // End of the message.
} // End of sendStaffLoginLink.

const inviteIdSchema = z.object({ id: z.uuid() }); // The rules: one invitation id.

// Sends a new invitation link to someone who hasn't joined yet. Same as
// adding them again under "Add staff": the old link stops working.
export async function resendStaffInvite(prev: FormState, formData: FormData): Promise<FormState> {
  await requireAdmin(); // Makes sure the person is a full admin.
  const parsed = inviteIdSchema.safeParse(Object.fromEntries(formData)); // Checks the form.
  if (!parsed.success) return { error: "Something went wrong. Please refresh the page and try again." }; // Problem: asks to refresh.
  const supabase = await createClient(); // Connects to the database as the signed-in person.
  const { data: inv } = await supabase // Reads the invitation:
    .from("invitations") // from the invitations table,
    .select("email, role, admin_level") // its email, role and admin level,
    .eq("id", parsed.data.id) // this invitation,
    .is("accepted_at", null) // only if not yet used,
    .maybeSingle(); // (one at most).
  if (!inv) return { error: "That invitation has been used or cancelled. Refresh the page." }; // Used or cancelled: says so.

  const again = new FormData(); // Builds a fresh form:
  again.set("email", inv.email as string); // with the email,
  again.set("role", inv.role as string); // the role,
  if (inv.role === "admin" && inv.admin_level) again.set("level", inv.admin_level as string); // and the admin level, for admins.
  const result = await inviteStaff(prev, again); // Sends it through the normal "Add staff" step (the old link stops working).
  revalidatePath("/admin/staff"); // Refreshes the staff page.
  return result; // Passes on the result.
} // End of resendStaffInvite.
