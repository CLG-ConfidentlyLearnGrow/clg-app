// Summary: where full admins (owner and operations) send an announcement to
// every family (Carla, 30 Nov 2026), for example the 2027 cancellation
// policy notice. The steps are: write a draft; check the preview (who it
// goes to, how many people, and the email as it will look, starting
// "Hi Courtney,"); email a test copy to yourself; tick that you have checked
// it; send. Each person gets an email and a notice on their Overview (plus a
// pop-up if they turned pop-ups on). The page also downloads the family
// contact list as a spreadsheet for Excel.
//
import { deleteAnnouncement, saveAnnouncement, sendAnnouncement, sendTestAnnouncement } from "@/app/actions/announcements"; // The server actions for announcements.
import { ActionForm } from "@/components/action-form"; // The form that sends to a server action and shows its reply.
import { DashboardFrame } from "@/components/dashboard-frame"; // The dashboard tabs and side menu around the page.
import { Card, Empty, Field, PageTitle, Table, TextArea } from "@/components/ui"; // The building blocks.
import { ANNOUNCEMENT_AUDIENCES, ANNOUNCEMENT_EMAIL_FOOTER, type AnnouncementAudience, type AudienceRow } from "@/lib/announcements"; // The audience names, the email small print and the person shape.
import { requireAdmin } from "@/lib/auth"; // Lets in only full admins with two-step sign-in.
import { renderEmail } from "@/lib/email/send"; // Builds the email exactly as it will be sent, for the preview.
import { plainDateTime } from "@/lib/privacy"; // Dates and times in words.
import { createClient } from "@/lib/supabase/server"; // Connects to the database as the signed-in person.

// An announcement, as the database gives it.
type Announcement = { // Its fields:
  id: string; // its id,
  title: string; // its heading (and email subject),
  body: string; // its message,
  audience: AnnouncementAudience; // who it goes to,
  send_email: boolean; // whether it is emailed,
  send_app: boolean; // whether it shows in the app,
  status: "draft" | "sent"; // still a draft, or sent,
  recipient_count: number | null; // how many people it went to,
  sent_at: string | null; // when it was sent,
  created_at: string; // when it was started.
}; // End of the shape.

// One recipient row of a sent announcement, for the delivery counts.
type Delivery = { announcement_id: string; emailed_at: string | null; read_at: string | null }; // which announcement, when emailed, when read.

// The tick boxes for email and the app notice, and the choice of audience.
function WaysAndAudience({ draft }: { draft?: Announcement }) { // Takes the draft being changed, if any.
  return ( // Shows:
    <>{/* (a group) */}
      <fieldset className="space-y-1">{/* who it goes to: */}
        <legend className="text-sm font-medium text-zinc-800">Who is it for?</legend>{/* the question, */}
        {(Object.keys(ANNOUNCEMENT_AUDIENCES) as AnnouncementAudience[]).map((a) => ( // for each audience:
          <label key={a} className="flex items-start gap-2 text-sm">{/* a labelled choice: */}
            <input type="radio" name="audience" value={a} defaultChecked={(draft?.audience ?? "family_contacts") === a} className="mt-1" />{/* the round button (everyone by default), */}
            <span><span className="font-medium">{ANNOUNCEMENT_AUDIENCES[a].label}</span><span className="block text-xs text-zinc-500">{ANNOUNCEMENT_AUDIENCES[a].hint}</span></span>{/* its name and who that is. */}
          </label> // End of the choice.
        ))}{/* End of the audiences. */}
        <p className="text-xs text-zinc-500">A student&apos;s own login never receives announcements, unless that student pays for themselves.</p>{/* who is never included. */}
      </fieldset>{/* End of who it goes to. */}
      <fieldset className="space-y-1">{/* how it is sent: */}
        <legend className="text-sm font-medium text-zinc-800">How should it be sent?</legend>{/* the question, */}
        <label className="flex items-center gap-2 text-sm"><input type="checkbox" name="sendEmail" defaultChecked={draft?.send_email ?? true} /> Email (starting &quot;Hi&quot; and their first name)</label>{/* email, ticked by default, */}
        <label className="flex items-center gap-2 text-sm"><input type="checkbox" name="sendApp" defaultChecked={draft?.send_app ?? true} /> App notice on their Overview, and a pop-up if they turned pop-ups on</label>{/* the app notice, ticked by default. */}
      </fieldset>{/* End of how it is sent. */}
    </> // End of the group.
  ); // End of what is shown.
} // End of WaysAndAudience.

// The form to write a new draft or change one.
function DraftForm({ draft }: { draft?: Announcement }) { // Takes the draft being changed, if any.
  return ( // Shows:
    <ActionForm action={saveAnnouncement} submitLabel={draft ? "Save changes" : "Save draft and preview"}>{/* the form: */}
      {draft && <input type="hidden" name="id" value={draft.id} />}{/* (which draft, when changing one) */}
      <Field label="Heading (also the email subject)" name="title" defaultValue={draft?.title} required minLength={3} maxLength={150} hint="For example: Changes to CLG's cancellation policy from 2027" />{/* the heading, */}
      <TextArea label="Message" name="body" defaultValue={draft?.body} required minLength={10} maxLength={8000} rows={12} hint={'Do not start with "Hi" or a name: each email adds "Hi" and the person\'s first name for you. Line breaks are kept. Write words in full (for example "do not", not "don\'t").'} />{/* the message, */}
      <WaysAndAudience draft={draft} />{/* who it goes to and how. */}
    </ActionForm> // End of the form.
  ); // End of what is shown.
} // End of DraftForm.

// The email as it will look, for the first person in the audience.
function EmailPreview({ draft, example }: { draft: Announcement; example?: AudienceRow }) { // Takes the draft and one person to show it for.
  const { html } = renderEmail({ // Builds the email exactly as the sender will:
    id: draft.id, // (any id; it is not sent)
    email: example?.email ?? "family@example.com", // to the example person,
    first_name: example?.first_name ?? "Courtney", // greeting them by first name,
    subject: draft.title, // with the heading as the subject,
    body: draft.body, // the message,
    link: "/home", // a button to their Overview,
    button: "Open the CLG app", // with the usual words,
    footer: ANNOUNCEMENT_EMAIL_FOOTER, // and the same small print the database adds.
  }); // End of the email.
  return ( // Shows:
    <div className="space-y-2">{/* a small group: */}
      <p className="text-sm text-zinc-700">Email preview, as {example ? `${example.full_name} (${example.email})` : "a family"} will see it. Subject: <span className="font-medium">{draft.title}</span></p>{/* who it is shown for, and the subject, */}
      <iframe title="Email preview" srcDoc={html} sandbox="" className="h-[520px] w-full rounded-xl border border-zinc-200 bg-white" />{/* the email itself, in a locked frame (nothing in it can run). */}
    </div> // End of the group.
  ); // End of what is shown.
} // End of EmailPreview.

// The list of people a draft will go to, folded away until opened.
function RecipientList({ rows }: { rows: AudienceRow[] }) { // Takes the people.
  if (rows.length === 0) return <Empty>Nobody is in this audience yet. Families need an account in the app to receive announcements.</Empty>; // None: says so, and why.
  return ( // Shows:
    <details>{/* an open-and-close box: */}
      <summary className="cursor-pointer text-sm font-medium text-teal-800">See everyone it will go to ({rows.length})</summary>{/* its heading, with the number, */}
      <div className="mt-3 overflow-x-auto">{/* the table, scrolling sideways on a phone: */}
        <Table headings={["Family", "Name", "Email", "Contact type"]}>{/* a table: */}
          {rows.map((r) => ( // one row per person:
            <tr key={r.account_id}>{/* the row: */}
              <td className="px-3 py-2">{r.families}</td>{/* their family, */}
              <td className="px-3 py-2">{r.full_name}</td>{/* their name, */}
              <td className="px-3 py-2">{r.email}</td>{/* their email, */}
              <td className="px-3 py-2">{r.contact_type}</td>{/* and why they are on the list. */}
            </tr> // End of the row.
          ))}{/* End of the people. */}
        </Table>{/* End of the table. */}
      </div>{/* End of the scrolling area. */}
    </details> // End of the box.
  ); // End of what is shown.
} // End of RecipientList.

// Shows the page.
export default async function AdminAnnouncementsPage() { // The page itself.
  const viewer = await requireAdmin(); // Only full admins with two-step sign-in.
  const supabase = await createClient(); // Connects to the database.
  const [list, everyone, payers] = await Promise.all([ // Reads three things at once:
    supabase.from("announcements").select("id, title, body, audience, send_email, send_app, status, recipient_count, sent_at, created_at").order("created_at", { ascending: false }).limit(30), // the latest 30 announcements,
    supabase.rpc("announcement_audience", { p_audience: "family_contacts" }), // everyone in "All family contacts",
    supabase.rpc("announcement_audience", { p_audience: "payers" }), // and everyone in "Bill payers only".
  ]); // End of the reads.
  const rows = (list.data ?? []) as Announcement[]; // The announcements.
  const audiences: Record<AnnouncementAudience, AudienceRow[]> = { // The people in each audience:
    family_contacts: (everyone.data ?? []) as AudienceRow[], // all family contacts,
    payers: (payers.data ?? []) as AudienceRow[], // bill payers only.
  }; // End of the audiences.
  const drafts = rows.filter((a) => a.status === "draft"); // Drafts.
  const sent = rows.filter((a) => a.status === "sent"); // Sent announcements.
  const { data: deliveryData } = sent.length // For the sent ones, reads delivery details:
    ? await supabase.from("announcement_recipients").select("announcement_id, emailed_at, read_at").in("announcement_id", sent.map((a) => a.id)) // when each person was emailed and read it,
    : { data: [] }; // otherwise none.
  const deliveries = (deliveryData ?? []) as Delivery[]; // The delivery details.
  const familyCount = (people: AudienceRow[]) => new Set(people.flatMap((p) => p.families.split(", "))).size; // How many families a list of people covers.

  return ( // Shows:
    <DashboardFrame role="admin" roles={viewer.roles} current="announcements">{/* the dashboard frame: */}
      <PageTitle title="Announcements" intro="Send one message to every family: an email that starts with their first name, and a notice in the app. Use it for service news such as policy changes, term dates or closures, not for advertising." role="admin" />{/* the heading, */}
      <div className="space-y-6">{/* the parts, spaced: */}
        <Card title="Family contact list" description="Download names and emails as a spreadsheet that opens in Excel. Each download is recorded, because it holds personal information. Keep the file private and delete it when you no longer need it.">{/* the download: */}
          <ul className="space-y-2 text-sm">{/* one line per audience: */}
            {(Object.keys(ANNOUNCEMENT_AUDIENCES) as AnnouncementAudience[]).map((a) => ( // for each audience:
              <li key={a}>{/* a line: */}
                <a className="font-medium text-teal-800 underline" href={`/admin/announcements/export?audience=${a}`}>Download {ANNOUNCEMENT_AUDIENCES[a].label.toLowerCase()}</a>{/* the download link, */}
                <span className="text-zinc-600"> ({audiences[a].length} {audiences[a].length === 1 ? "person" : "people"} in {familyCount(audiences[a])} {familyCount(audiences[a]) === 1 ? "family" : "families"})</span>{/* and how many people and families. */}
              </li> // End of the line.
            ))}{/* End of the audiences. */}
          </ul>{/* End of the list. */}
          <p className="mt-3 text-xs text-zinc-500">Only families with an account in the app are listed.</p>{/* who is missing. */}
        </Card>{/* End of the card. */}

        <Card title="Write a new announcement" description="Save it as a draft first. You will see a preview and can email yourself a test before anything goes to families.">{/* starting a draft: */}
          <DraftForm />{/* the form. */}
        </Card>{/* End of the card. */}

        <h2 className="text-lg font-semibold">Drafts</h2>{/* The drafts heading. */}
        {drafts.length === 0 && <Empty>No drafts.</Empty>}{/* "No drafts" when there are none. */}
        {drafts.map((d) => { // For each draft:
          const people = audiences[d.audience]; // who it would go to now,
          const ways = [d.send_email && "email", d.send_app && "app notice"].filter(Boolean).join(" and "); // how it would be sent, in words,
          return ( // shows:
            <Card key={d.id} title={d.title} description={`${ANNOUNCEMENT_AUDIENCES[d.audience].label}: ${people.length} ${people.length === 1 ? "person" : "people"} in ${familyCount(people)} ${familyCount(people) === 1 ? "family" : "families"}, by ${ways}.`}>{/* a card with who and how: */}
              <div className="space-y-5">{/* the parts: */}
                {d.send_email ? <EmailPreview draft={d} example={people[0]} /> : <p className="whitespace-pre-wrap rounded-xl border border-zinc-200 p-4 text-sm">{d.body}</p>}{/* the email preview, or the message as the app shows it, */}
                <RecipientList rows={people} />{/* everyone it will go to, */}
                <details>{/* changing it: */}
                  <summary className="cursor-pointer text-sm font-medium text-teal-800">Change the wording or who it goes to</summary>{/* its heading, */}
                  <div className="mt-3"><DraftForm draft={d} /></div>{/* the form. */}
                </details>{/* End of changing it. */}
                {d.send_email && ( // When it is emailed:
                  <ActionForm action={sendTestAnnouncement} submitLabel="Email a test to me">{/* a test email to the admin: */}
                    <input type="hidden" name="id" value={d.id} />{/* (which draft) */}
                    <p className="text-sm text-zinc-600">Sends one copy to {viewer.email} straight away, so you can check it in your own inbox. Families are not sent anything.</p>{/* what that does. */}
                  </ActionForm> // End of the test form.
                )}{/* End of the test part. */}
                {people.length > 0 && ( // When there is someone to send to:
                  <div className="rounded-xl border border-amber-300 bg-amber-50 p-4">{/* an amber box, because this cannot be undone: */}
                    <ActionForm action={sendAnnouncement} submitLabel={`Send to ${people.length} ${people.length === 1 ? "person" : "people"}`}>{/* the send form: */}
                      <input type="hidden" name="id" value={d.id} />{/* (which draft) */}
                      <input type="hidden" name="expected" value={people.length} />{/* (how many people the preview showed) */}
                      <p className="text-sm text-amber-950">Sending cannot be undone. The notice shows in the app straight away. Emails go out within 5 minutes, except to anyone who has turned on quiet hours: theirs go when their quiet hours end.</p>{/* what happens, */}
                      <label className="flex items-start gap-2 text-sm text-amber-950"><input type="checkbox" name="confirm" required className="mt-1" /> I have checked the preview, the wording and who it goes to.</label>{/* and the "I have checked" tick. */}
                    </ActionForm>{/* End of the form. */}
                  </div> // End of the box.
                )}{/* End of sending. */}
                <ActionForm action={deleteAnnouncement} submitLabel="Delete draft">{/* deleting the draft: */}
                  <input type="hidden" name="id" value={d.id} />{/* (which draft) */}
                </ActionForm>{/* End of the form. */}
              </div>{/* End of the parts. */}
            </Card> // End of the card.
          ); // End of what is shown.
        })}{/* End of the drafts. */}

        <h2 className="text-lg font-semibold">Sent</h2>{/* The sent heading. */}
        {sent.length === 0 && <Empty>Nothing sent yet.</Empty>}{/* "Nothing sent" when there is none. */}
        {sent.map((a) => { // For each sent announcement:
          const mine = deliveries.filter((x) => x.announcement_id === a.id); // its delivery details,
          const emailed = mine.filter((x) => x.emailed_at).length; // how many emails have gone,
          const read = mine.filter((x) => x.read_at).length; // and how many people marked it read.
          return ( // shows:
            <Card key={a.id} title={a.title} description={`Sent ${a.sent_at ? plainDateTime(a.sent_at) : ""} to ${a.recipient_count ?? mine.length} people (${ANNOUNCEMENT_AUDIENCES[a.audience].label.toLowerCase()}).`} collapsible defaultOpen={false}>{/* a closed card with when and to whom: */}
              <ul className="mb-4 space-y-1 text-sm text-zinc-700">{/* the delivery counts: */}
                {a.send_email && <li>Emails sent: {emailed} of {mine.length}{emailed < mine.length ? " (the rest are waiting for someone's quiet hours to end, or were more than 7 days late)" : ""}.</li>}{/* emails sent, */}
                {a.send_app && <li>Marked as read in the app: {read} of {mine.length}.</li>}{/* and read in the app. */}
              </ul>{/* End of the counts. */}
              <p className="whitespace-pre-wrap rounded-xl border border-zinc-200 p-4 text-sm">{a.body}</p>{/* the message that was sent. */}
            </Card> // End of the card.
          ); // End of what is shown.
        })}{/* End of the sent announcements. */}
      </div>{/* End of the parts. */}
    </DashboardFrame> // End of the frame.
  ); // End of what is shown.
} // End of AdminAnnouncementsPage.
