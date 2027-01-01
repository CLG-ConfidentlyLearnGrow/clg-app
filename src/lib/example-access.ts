// Summary: who sees the example Family, Student and Tutor profiles, and
// which ones (Carla, 30 Dec 2026). The owner sees the example Family and
// Student profiles. The Deputy Child Safety Officer (Emma, once Carla
// chooses her under Child safety, "Who receives concerns") sees the example
// Family, Student and Tutor profiles. If the deputy changes, the examples
// move with the job. Operations admins (day to day) see the example Family,
// Student and Tutor profiles too, so they can talk anyone through their own
// profile (Carla, 1 Jan 2027). Nobody else sees them, and seeing them gives
// no real role: the examples are made-up information that is never stored.
//
import "server-only"; // Makes sure this file only ever runs on the server.
import { cache } from "react"; // Remembers a result for the rest of one page load.
import { getAdminLevel, getViewer } from "@/lib/auth"; // The signed-in person's admin level, and who they are.
import { createClient } from "@/lib/supabase/server"; // Connects to the database as the signed-in person.

// The dashboards that have an example profile.
export type ExampleRole = "parent" | "student" | "tutor"; // Family (role id "parent"), Student and Tutor.

// The example profiles the signed-in person may open, in tab order (none
// for most people). Read once per page however many parts ask.
export const getExampleRoles = cache(async (): Promise<ExampleRole[]> => { // No inputs: it is about the signed-in person.
  const viewer = await getViewer(); // Who is signed in (already read once for this page).
  if (!viewer) return []; // Signed out: none.
  if (!viewer.roles.includes("admin") && !viewer.roles.includes("tutor")) return []; // Families and students: none (only staff can be the owner or deputy), with nothing more read, so their pages stay fast.
  const level = viewer.roles.includes("admin") ? await getAdminLevel() : null; // Their admin level (only admins have one).
  if (level === "operations") return ["parent", "student", "tutor"]; // Operations admins: Family, Student and Tutor examples (with nothing more read).
  const { data } = await (await createClient()).rpc("child_safety_contacts_list"); // Who the Child Safety Officer and deputy are (any signed-in person may read this).
  const rows = (data ?? []) as { role: string; account_id: string }[]; // The officer and deputy rows.
  const isDeputy = rows.some((r) => r.role === "deputy" && r.account_id === viewer.id); // Whether they are the Deputy Child Safety Officer.
  if (isDeputy) return ["parent", "student", "tutor"]; // The deputy: Family, Student and Tutor examples.
  if (level === "owner") return ["parent", "student"]; // The owner: Family and Student examples.
  return []; // Everyone else: none.
}); // End of getExampleRoles.
