// Summary: opens a CLG document kept in the app (such as the Child Safe
// Policy or the Staff Code of Conduct) as a PDF (Carla's notes, 21 Dec
// 2026). The PDF is made from the wording saved in the app, so it always
// matches the document page at /policies/<key>. Anyone signed in can open
// it, the same as the page (the database checks this). It opens in the
// browser's own PDF viewer, where it can be saved or printed.
//
import { NextResponse, type NextRequest } from "next/server"; // The reply tools for sending files.
import { siteUrl } from "@/lib/env"; // The app's own web address (for links inside the PDF).
import { makePolicyPdf } from "@/lib/policy-pdf"; // Makes the PDF.
import { createClient } from "@/lib/supabase/server"; // Connects to the database as the signed-in person.

// A plain-text reply (for problems), never saved by the browser.
function message(text: string, status: number) { // Takes the words and the status.
  return new NextResponse(text, { status, headers: { "Cache-Control": "no-store", "Content-Type": "text/plain; charset=utf-8" } }); // The reply.
} // End of message.

// Reads CLG's logo from the app's own public files (skipped if it cannot be read).
async function readLogo(request: NextRequest): Promise<Uint8Array | null> { // Takes the request (for the app's address).
  try { // Tries:
    const res = await fetch(new URL("/brand/clg-logo-transparent.png", request.url)); // fetching the logo from the app itself,
    return res.ok ? new Uint8Array(await res.arrayBuffer()) : null; // and gives back its bytes (or nothing).
  } catch { // It could not be read:
    return null; // carries on without it.
  } // End of the try.
} // End of readLogo.

// Makes and sends the PDF.
export async function GET(request: NextRequest, ctx: RouteContext<"/policies/[key]/pdf">) { // Takes the request and the address's parts.
  const { key } = await ctx.params; // Which document, from the address.
  if (!/^[a-z_]{2,40}$/.test(key)) return message("That document was not found.", 404); // An odd address: not found.
  const supabase = await createClient(); // Connects to the database as the signed-in person.
  const { data: auth } = await supabase.auth.getUser(); // Who is signed in.
  if (!auth.user) return message("Please sign in to the CLG app to open this document.", 401); // Nobody signed in: asks them to sign in.
  const { data } = await supabase.from("employment_contract_documents").select("title, url, body, approved_at, updated_at").eq("key", key).maybeSingle(); // Reads the document (only if they may).
  if (!data || data.url !== `/policies/${key}`) return message("That document was not found.", 404); // Not there, or not kept in the app: not found.
  const pdf = await makePolicyPdf({ // Makes the PDF from:
    title: data.title as string, // the document's name,
    body: (data.body as string) ?? "", // its wording,
    approved: Boolean(data.approved_at), // whether it is approved (a draft says so),
    updatedOn: new Date(data.updated_at as string).toLocaleDateString("en-AU", { timeZone: "Australia/Adelaide", dateStyle: "long" }), // when it was last changed, in words,
    siteUrl: siteUrl(), // the app's address, for links to app pages,
    logo: await readLogo(request), // and CLG's logo.
  }); // End of the details.
  const filename = `${(data.title as string).replace(/[^A-Za-z0-9 -]/g, "").trim().replace(/\s+/g, "-") || "CLG-document"}.pdf`; // A tidy file name, e.g. "CLG-Child-Safe-Policy.pdf".
  return new NextResponse(Buffer.from(pdf), { // Sends the PDF:
    headers: { // with these settings:
      "Content-Type": "application/pdf", // it is a PDF,
      "Content-Disposition": `inline; filename="${filename}"`, // open it in the browser (saving uses the tidy name),
      "Cache-Control": "private, no-store", // never kept by shared caches, and always fresh (so a newly approved version shows straight away).
    }, // End of the settings.
  }); // End of the reply.
} // End of GET.
