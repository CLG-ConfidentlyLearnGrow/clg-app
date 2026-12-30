// Summary: helpers for the times a family picks from their tutor's free
// times (Carla, 30 Dec 2026). The picker sends them in a hidden form value
// called "wanted_times" (a list of up to 3 { starts_at, place }) and the
// session length in "wanted_minutes". These helpers read them, write them
// in words for the request's note, and save them on the family's request.
// The database checks every time again before it saves.

import { z } from "zod"; // Zod checks that the values are the right shape.
import { sessionWhen } from "@/lib/scheduling"; // Writes a session time in words, e.g. "Thu 20 Nov, 4:00pm".
import type { createClient } from "@/lib/supabase/server"; // The type of a database connection.

// One picked time: when it starts, and online or in person.
export type WantedTime = { starts_at: string; place: "online" | "in_person" }; // the start and the place.

// The shape of the picked times: 1 to 3 of them.
const wantedSchema = z.array(z.object({ starts_at: z.iso.datetime({ offset: true }), place: z.enum(["online", "in_person"]) })).min(1).max(3); // a list of 1 to 3 times.

// Reads the picked times and the length from a form (none when nothing was picked or they cannot be read).
export function readWantedTimes(formData: FormData): { times: WantedTime[]; minutes: number } | null { // Takes the form values.
  const raw = formData.get("wanted_times"); // The hidden value from the picker.
  if (typeof raw !== "string" || raw === "" || raw === "[]") return null; // Nothing picked: none.
  let parsed: unknown; // The value once read.
  try { // Tries to read it:
    parsed = JSON.parse(raw); // as a list.
  } catch { // It could not be read:
    return null; // none.
  } // End of reading it.
  const times = wantedSchema.safeParse(parsed); // Checks its shape.
  const minutes = Number(formData.get("wanted_minutes")); // The session length.
  if (!times.success || !Number.isInteger(minutes) || minutes < 30 || minutes > 240) return null; // Not right: none.
  return { times: times.data, minutes }; // The picked times and the length.
} // End of readWantedTimes.

// Writes the picked times in words, for the request's note (e.g. "Times picked: Thu 20 Nov, 4:00pm (online)").
export function wantedTimesText(times: WantedTime[]): string { // Takes the picked times.
  return "Times picked from the tutor's free times: " + times.map((t) => `${sessionWhen(t.starts_at)} (${t.place === "online" ? "online" : "in person"})`).join("; ") + "."; // One line listing them.
} // End of wantedTimesText.

// Saves the picked times on a request. Gives back a plain problem, or null when saved.
export async function saveWantedTimes( // Takes:
  supabase: Awaited<ReturnType<typeof createClient>>, // the database connection,
  requestId: string, // the request,
  wanted: { times: WantedTime[]; minutes: number }, // and the picked times with the length.
): Promise<string | null> { // Gives back a problem or nothing.
  const { error } = await supabase.rpc("add_request_wanted_times", { p_request: requestId, p_wanted: wanted.times, p_minutes: wanted.minutes }); // Saves them (the database checks each one again).
  if (!error) return null; // Saved: no problem.
  const plain = !/violates|syntax|relation|column|function|permission denied|uuid/i.test(error.message); // Whether the database's words are plain.
  return plain ? error.message : "The times you picked could not be saved."; // Its words, or a general message.
} // End of saveWantedTimes.

// Finds the family's newest open request for a student that has no picked
// times yet (the one just made by a "different time" answer).
export async function newestOwnRequest( // Takes:
  supabase: Awaited<ReturnType<typeof createClient>>, // the database connection,
  viewerId: string, // the signed-in person,
  sessionId: string, // and the session the request is about.
): Promise<string | null> { // Gives back the request id, or nothing.
  const { data: session } = await supabase.from("sessions").select("student_id").eq("id", sessionId).maybeSingle(); // The session's student.
  if (!session) return null; // Not found: nothing.
  const { data } = await supabase // Looks up:
    .from("session_requests") // the requests
    .select("id") // (just the id)
    .eq("student_id", session.student_id) // for that student,
    .eq("created_by", viewerId) // made by this person,
    .eq("status", "open") // still open,
    .is("wanted_times", null) // with no picked times yet,
    .order("created_at", { ascending: false }) // newest first,
    .limit(1) // just one,
    .maybeSingle(); // or none.
  return data?.id ?? null; // Its id, or nothing.
} // End of newestOwnRequest.
