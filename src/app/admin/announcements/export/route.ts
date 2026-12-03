// Summary: downloads the family contact list (names and emails) as a
// spreadsheet file (CSV) that opens in Excel (Carla, 30 Nov 2026). Only full
// admins (owner and operations, with two-step sign-in) can download it, and
// the database records each download in the audit log.
//
import { audienceCsv, audienceFrom, type AudienceRow } from "@/lib/announcements"; // Builds the file, picks the audience, and the person shape.
import { getAdminLevel, getViewer } from "@/lib/auth"; // Reads the signed-in person and their admin level.
import { createClient } from "@/lib/supabase/server"; // Connects to the database as the signed-in person.

// Sends the list for the audience in the address (?audience=family_contacts
// or ?audience=payers) as a CSV file.
export async function GET(request: Request) { // Runs when the download link is opened.
  const viewer = await getViewer(); // Who is signed in.
  const level = await getAdminLevel(); // Their admin level, if any.
  if (!viewer || viewer.aal !== "aal2" || (level !== "owner" && level !== "operations")) { // Not a full admin with two-step sign-in:
    return new Response("Only the owner and operations admins can download the family contact list (with two-step sign-in).", { status: 403 }); // refuses, in plain words.
  } // End of the check.
  const audience = audienceFrom(new URL(request.url).searchParams.get("audience")); // Which list was asked for.
  const supabase = await createClient(); // Connects to the database.
  const { data, error } = await supabase.rpc("announcement_audience", { p_audience: audience, p_export: true }); // Reads the list (and records the download).
  if (error) return new Response("The list could not be made. Please try again.", { status: 500 }); // Failed: plain message.
  const today = new Date().toLocaleDateString("en-CA", { timeZone: "Australia/Adelaide" }); // Today's date in Adelaide, as 2026-11-30.
  const name = `CLG family contacts ${audience === "payers" ? "(bill payers) " : ""}${today}.csv`; // The file name.
  return new Response("﻿" + audienceCsv((data ?? []) as AudienceRow[]), { // Sends the file (the first mark helps Excel read names with accents correctly):
    headers: { // with these details:
      "Content-Type": "text/csv; charset=utf-8", // it is a CSV file,
      "Content-Disposition": `attachment; filename="${name}"`, // download it with this name,
      "Cache-Control": "private, no-store", // and do not keep a copy anywhere (it has personal details).
    }, // (end of the details)
  }); // End of the reply.
} // End of GET.
