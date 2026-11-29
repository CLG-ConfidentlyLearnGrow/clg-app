// Summary: the "Announcement from CLG" boxes at the top of a family's
// Overview (Carla, 30 Nov 2026). Each shows one announcement CLG sent to
// every family (for example a policy change), until the person chooses
// "Mark as read". Only the person's own unread notices are read, and the
// database's access rules make sure of that too.
//
import { markAnnouncementRead } from "@/app/actions/announcements"; // Marks one announcement as read.
import { ActionForm } from "@/components/action-form"; // The form that sends to a server action and shows its reply.
import { plainDate } from "@/lib/privacy"; // Dates in words.
import { createClient } from "@/lib/supabase/server"; // Connects to the database as the signed-in person.

// One unread notice, as the database gives it (the recipient row with its announcement).
type Row = { // Its fields:
  announcement_id: string; // which announcement,
  announcement: { title: string; body: string; sent_at: string | null; send_app: boolean } | null; // its heading, message, sent time and whether it shows in the app.
}; // End of the shape.

// Shows the person's unread announcements, newest first (nothing if none).
export async function AnnouncementsCard({ viewerId }: { viewerId: string }) { // Takes the person's id.
  const supabase = await createClient(); // Connects to the database.
  const { data } = await supabase // Reads their unread notices:
    .from("announcement_recipients") // from the recipient rows,
    .select("announcement_id, announcement:announcements(title, body, sent_at, send_app)") // with each announcement's words,
    .eq("account_id", viewerId) // only their own,
    .is("read_at", null) // not read yet,
    .order("created_at", { ascending: false }) // newest first,
    .limit(5); // at most 5 at once.
  const rows = ((data ?? []) as unknown as Row[]).filter((r) => r.announcement?.send_app); // Only ones meant for the app.
  if (rows.length === 0) return null; // None: shows nothing.
  return ( // Shows:
    <div className="mb-6 space-y-4">{/* the boxes, spaced: */}
      {rows.map((r) => ( // for each notice:
        <section key={r.announcement_id} className="rounded-2xl border border-[#a8815b]/40 bg-[#ede8e4] p-5 text-sm text-zinc-900 shadow-sm" role="status">{/* a cream box in CLG's colours, read out by screen readers: */}
          <p className="text-xs font-semibold tracking-wide text-[#76573a] uppercase">Announcement from CLG{r.announcement?.sent_at ? `, ${plainDate(r.announcement.sent_at)}` : ""}</p>{/* a small label with the date, */}
          <h2 className="mt-1 text-lg font-semibold">{r.announcement?.title}</h2>{/* the heading, */}
          <p className="mt-2 whitespace-pre-wrap leading-relaxed">{r.announcement?.body}</p>{/* the message, keeping its line breaks, */}
          <div className="mt-4">{/* and: */}
            <ActionForm action={markAnnouncementRead} submitLabel="Mark as read">{/* the "Mark as read" button: */}
              <input type="hidden" name="id" value={r.announcement_id} />{/* (which notice) */}
            </ActionForm>{/* End of the form. */}
          </div>{/* End of the button area. */}
        </section> // End of the box.
      ))}{/* End of the notices. */}
    </div> // End of the boxes.
  ); // End of what is shown.
} // End of AnnouncementsCard.
