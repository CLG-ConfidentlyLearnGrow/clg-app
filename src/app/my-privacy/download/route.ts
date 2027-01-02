// Summary: "Download your information" (Carla, 28 Dec 2026). Sends one .zip
// file with the parts the person ticked, about the people they ticked:
// an easy-to-read page (your-information.html), the same information as
// data (your-information.json), and any documents in a "files" folder.
//
import { type NextRequest } from "next/server"; // The type for the incoming request.
import { z } from "zod"; // The form-checking library (used to check the ticks).
import { createClient } from "@/lib/supabase/server"; // Connects to the database as the signed-in person.
import { EXPORT_PART_IDS, FILE_SOURCES, exportPage, type ChosenExport, type ExportRow } from "@/lib/data-export"; // The parts, where files are kept, and the easy-to-read page.
import { zipStream, type ZipEntry } from "@/lib/zip-stream"; // Makes the .zip piece by piece.
import { adelaideDay } from "@/lib/adelaide-day"; // Turns a database time into the day it was in Adelaide.

// A plain reply that the browser never saves.
function plainReply(text: string, status: number): Response {
  return new Response(text, { status, headers: { "Content-Type": "text/plain; charset=utf-8", "Cache-Control": "no-store" } }); // The words, the status, and "do not save".
} // End of plainReply.

// Makes a name safe to use as a file or folder name on any computer.
function safeName(text: string): string {
  return text.replace(/[\\/:*?"<>|\u0000-\u001f]/g, "-").replace(/\s+/g, " ").trim().slice(0, 80) || "file"; // Swaps out characters computers do not allow, tidies spaces, and keeps it short.
} // End of safeName.

// The file ending for each kind of file the app accepts.
const ENDINGS: Record<string, string> = { "application/pdf": "pdf", "image/jpeg": "jpg", "image/png": "png", "image/webp": "webp" }; // PDF and the three picture kinds.

// The database works out what is included, using the person's own access
// rules (a student never gets a sibling's information, and only bill payers
// get billing). The download is logged (who and when, not what).
export async function GET(request: NextRequest) {
  const supabase = await createClient(); // Connects to the database.
  const { data: claims } = await supabase.auth.getClaims(); // Reads who is signed in.
  const me = claims?.claims?.sub; // Their account id.
  if (!me) return plainReply("Please sign in first.", 401); // Nobody signed in: asks them to sign in.

  const params = request.nextUrl.searchParams; // The ticks the page sent.
  const parts = params.getAll("part").filter((p) => EXPORT_PART_IDS.includes(p)); // The parts ticked (only known ones).
  const people = params.getAll("person").filter((p) => z.uuid().safeParse(p).success); // The people ticked (only real ids; the database ignores anyone not theirs).
  if (params.has("chosen") && (parts.length === 0 || people.length === 0)) { // The form was sent with nothing ticked in one of the lists:
    return plainReply("Please tick at least one part and at least one person, then try again.", 400); // a plain message.
  } // End of that check.

  const { data, error } = await supabase.rpc("my_chosen_data_export", { p_parts: parts, p_people: people }); // Asks the database for the chosen information.
  if (error || !data) return plainReply("We could not make your download. Please try again, or send CLG a privacy request.", 500); // Could not make it: a plain message.
  const result = data as ChosenExport; // The information, by part.
  await supabase.rpc("log_my_data_export"); // Logs that a download happened.

  // Names: the person's own, and each learner's, so the page can say who each record is about.
  const ids = new Set<string>(); // Every learner id in the download.
  for (const tables of Object.values(result.parts)) for (const rows of Object.values(tables)) for (const row of rows) if (typeof row.student_id === "string") ids.add(row.student_id); // Collects them.
  const [account, learners] = await Promise.all([ // Reads two things at once:
    supabase.from("accounts").select("full_name").eq("id", me).maybeSingle(), // the person's own name,
    ids.size > 0 ? supabase.from("students").select("id, full_name").in("id", [...ids]) : Promise.resolve({ data: [] }), // and the learners' names (only those they may see).
  ]); // End of the reads.
  const names = new Map(((learners.data ?? []) as { id: string; full_name: string }[]).map((s) => [s.id, s.full_name])); // Learner id to name.
  const personName = (account.data as { full_name: string } | null)?.full_name ?? "you"; // The person's name.

  // The files to add: each upload or session file in a chosen part.
  const wanted: { id: string; bucket: string; path: string; name: string }[] = []; // The files, with where they are kept and their name in the download.
  const files = new Map<string, string>(); // Record id to its path in the download (for the page).
  const used = new Set<string>(); // Paths already used (so two files never share a name).
  for (const source of FILE_SOURCES) { // For each place files come from:
    for (const row of (result.parts[source.part]?.[source.table] ?? []) as ExportRow[]) { // each record there:
      if (typeof row.id !== "string" || typeof row.file_path !== "string") continue; // (skips any without a file)
      const learner = safeName(names.get(String(row.student_id)) ?? "Learner"); // The learner's name, for the folder.
      const day = adelaideDay(String(row.dated_on ?? row.uploaded_at ?? "")); // The date, for the start of the name.
      const ending = ENDINGS[String(row.file_type)] ?? "bin"; // The file ending.
      let path = `files/${source.folder}/${learner}/${safeName(`${day} ${String(row.title ?? "File")}`)}.${ending}`; // Its path in the download.
      for (let n = 2; used.has(path); n += 1) path = path.replace(/( \(\d+\))?\.(\w+)$/, ` (${n}).$2`); // Adds (2), (3) and so on if the name is taken.
      used.add(path); // Marks the path as used.
      files.set(row.id, path); // Notes it for the page.
      wanted.push({ id: row.id, bucket: source.bucket, path: row.file_path, name: path }); // Adds it to the list.
    } // (end of the records)
  } // (end of the places)

  // The .zip's contents, made one at a time as the browser downloads.
  async function* entries(): AsyncGenerator<ZipEntry> {
    const missing: string[] = []; // Files that could not be added.
    for (const file of wanted) { // For each file:
      const { data: blob } = await supabase.storage.from(file.bucket).download(file.path); // reads it (the file store checks the person may open it).
      if (!blob) { // Could not read it:
        missing.push(file.name.split("/").pop() ?? file.name); // notes its name,
        files.delete(file.id); // takes it off the page,
        continue; // and moves on.
      } // (end of that)
      yield { name: file.name, data: new Uint8Array(await blob.arrayBuffer()) }; // Adds it to the .zip.
    } // (end of the files)
    const encoder = new TextEncoder(); // Turns text into bytes.
    yield { name: "your-information.html", data: encoder.encode(exportPage(result, personName, names, files, missing)) }; // The easy-to-read page.
    yield { name: "your-information.json", data: encoder.encode(JSON.stringify(result, null, 2)) }; // The same information as data.
  } // End of entries.

  const day = new Date().toLocaleDateString("en-CA", { timeZone: "Australia/Adelaide" }); // Today's date in Adelaide, as 2026-12-28.
  return new Response(zipStream(entries()), { // Sends the .zip as it is made:
    headers: { // (the file's details:)
      "Content-Type": "application/zip", // it is a .zip file,
      "Content-Disposition": `attachment; filename="clg-my-information-${day}.zip"`, // download it with a name like clg-my-information-2026-12-28.zip,
      "Cache-Control": "no-store", // and never save it in the browser.
    }, // (end of the details)
  }); // End of the reply.
} // End of GET.
