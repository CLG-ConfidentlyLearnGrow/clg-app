// Summary: saving the living yearly study plan (Carla, 11 Dec 2026). The
// student's tutor or an admin saves the overview and each term's focus with
// linked roadmap goals and assessments. The database decides who may save
// (see migration 20261211100100_living_year_plans.sql); this action only
// checks the form.
//
"use server"; // Marks every function in this file as a server action (it runs only on the server).

import { revalidatePath } from "next/cache"; // Lets the code refresh pages after a change, so they show the new data.
import { z } from "zod"; // The form-checking library.
import { requireViewer } from "@/lib/auth"; // Makes sure someone is signed in.
import type { FormState } from "@/lib/forms"; // The shape of a form's reply (error or message), for type checking.
import { createClient } from "@/lib/supabase/server"; // Connects to the database as the signed-in person.
import { ownWords } from "@/lib/db-words"; // Tells the database's own plain refusals apart from its built-in technical messages.

const TERMS = [1, 2, 3, 4] as const; // The four terms of the school year.

// The rules for the form's simple boxes:
const planSchema = z.object({
  student_id: z.uuid(), // which student,
  plan_year: z.coerce.number().int().min(2026).max(2100), // the year it covers,
  overview: z.string().max(1500, "Keep the overview under 1500 letters.").optional(), // the overview of the year,
  change_note: z.string().max(300, "Keep the note on what changed under 300 letters.").optional(), // what changed (optional).
}); // End of the rules.

// Saves the whole yearly plan. Each save becomes a new dated version, and
// the family is told.
export async function saveYearPlan(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireViewer(); // Makes sure someone is signed in.
  const parsed = planSchema.safeParse(Object.fromEntries(formData)); // Checks the simple boxes.
  if (!parsed.success) return { error: parsed.error.issues[0].message }; // Shows the first rule that failed.
  const terms = TERMS.map((term) => ({ // For each term:
    term, // its number,
    focus: String(formData.get(`term${term}_focus`) ?? "").trim(), // what it focuses on,
    targets: formData.getAll(`term${term}_targets`).map(String).filter((id) => z.uuid().safeParse(id).success), // and the ticked goals and assessments (real ids only).
  })).filter((t) => t.focus.length > 0 || t.targets.length > 0); // Keeps only terms with something in them.
  if (terms.some((t) => t.focus.length > 1500)) return { error: "Keep each term's focus under 1500 letters." }; // Too long: says so.

  const supabase = await createClient(); // Connects to the database.
  const { error } = await supabase.rpc("save_year_plan", { // Asks the database to save the plan:
    p_student: parsed.data.student_id, // for this student,
    p_year: parsed.data.plan_year, // and year,
    p_overview: parsed.data.overview ?? "", // the overview,
    p_terms: terms, // the terms,
    p_change_note: parsed.data.change_note ?? null, // and what changed.
  }); // End of the request.
  if (error) { // It failed:
    const plain = ownWords(error, ["22023", "42501"]); // true for the database's own plain refusals,
    return { error: plain ? error.message : "The plan could not be saved. Please try again." }; // shows that message, or a general one.
  } // End of the failure case.
  revalidatePath(`/students/${parsed.data.student_id}/progress`); // Refreshes the student's progress page.
  return { message: `The ${parsed.data.plan_year} plan is saved. The family has been told.` }; // Confirms it.
} // End of saveYearPlan.
