// Summary: the "Your privacy" page: download your information, make requests, emails, and agreements.
//
import { makePrivacyRequest, setMarketingEmail } from "@/app/actions/privacy"; // The server actions for privacy requests and marketing emails.
import { turnOffTwoStep } from "@/app/actions/mfa"; // The server action that turns optional two-step login off.
import { setQuotePermission } from "@/app/actions/help-chat"; // The server action for agreeing to be quoted without a name (Carla, 16 Nov 2026).
import { ActionForm } from "@/components/action-form"; // The form that sends to a server action and shows its reply.
import { Card, Empty, Page, Select, Table, TextArea, TextLink } from "@/components/ui"; // The card, "nothing yet" note, page frame, drop-down, table, text box and link style.
import { requireViewer } from "@/lib/auth"; // Makes sure someone is signed in.
import { PRIVACY_REQUEST_KINDS, REQUEST_STATUS_LABELS, plainDate, requestKindLabel } from "@/lib/privacy"; // Request kinds and statuses, dates in words, and request names.
import { createClient } from "@/lib/supabase/server"; // Connects to the database as the signed-in person.
import { EXPORT_PARTS } from "@/lib/data-export"; // The parts a person can tick in "Download your information".
import { BreakCard, DeleteCard, KeepCard, type BreakFamily, type DueItem } from "./account-closure-cards"; // The "Keep my account", "Take a break" and "Delete your information" cards (Carla, 30 Dec 2026).
import { DELETION_REQUEST_COLUMNS, type DeletionRequest } from "@/lib/account-closure"; // The columns and shape of a deletion request.

// "Your privacy": everyone's own privacy controls. Download your
// information, ask CLG to fix, delete or stop using it, complain, and turn
// marketing emails on or off. Not behind the agreement page, so a person can
// always reach it, including to withdraw consent.

// A privacy request as the database gives it.
type Request = {
  id: string; // its id,
  kind: string; // the kind of request,
  details: string; // the details,
  status: string; // where it's up to,
  received_at: string; // when it was received,
  due_on: string; // when it's due,
  extended_to: string | null; // a later due date (if extended),
  extension_reason: string | null; // why it was extended,
  outcome: string | null; // CLG's answer (if given),
  student: { full_name: string } | null; // and the child it's about (if any).
}; // End of the shape.

type Consent = { id: string; kind: string; given_at: string; withdrawn_at: string | null; student: { full_name: string } | null }; // An agreement: its kind, when given and withdrawn, and the child (if any).

const CONSENT_LABELS: Record<string, string> = { // Words for each kind of agreement:
  privacy_policy: "Privacy policy", // privacy policy,
  terms_of_service: "Terms of support", // terms of support,
  child_safe_policy: "Child safe policy", // child safe policy,
  parental_consent: "Parent or guardian consent", // parent or guardian consent,
  marketing_email: "News and offers by email", // marketing emails.
}; // End of the list.

// Shows the "Your privacy" page.
export default async function MyPrivacyPage({ searchParams }: PageProps<"/my-privacy">) {
  const viewer = await requireViewer(); // Makes sure someone is signed in, and gets who they are.
  const fromEmail = (await searchParams).keep === "1"; // Whether they came from a "Keep my account" email.
  const supabase = await createClient(); // Connects to the database.
  const [requests, marketing, quote, consents, links, own, breakFamilies, due, deletions] = await Promise.all([ // Reads nine things at once:
    supabase // their requests:
      .from("privacy_requests") // (from the privacy requests table)
      .select("id, kind, details, status, received_at, due_on, extended_to, extension_reason, outcome, student:students(full_name)") // with their details,
      .eq("account_id", viewer.id) // made by this person,
      .order("received_at", { ascending: false }), // newest first;
    supabase.rpc("my_marketing_email"), // whether marketing emails are on;
    supabase.rpc("my_quote_permission"), // whether they agreed to be quoted without their name, and whether they can choose;
    supabase // their agreements:
      .from("consent_records") // (from the agreements table)
      .select("id, kind, given_at, withdrawn_at, student:students(full_name)") // with their details,
      .eq("account_id", viewer.id) // for this person,
      .order("given_at", { ascending: false }) // newest first,
      .limit(30), // at most 30;
    supabase.from("parent_student_links").select("student:students(id, full_name)").eq("parent_id", viewer.id).eq("can_manage", true), // the children they manage,
    supabase.from("students").select("id, full_name").eq("account_id", viewer.id), // their own student profile (if any),
    supabase.rpc("my_break_families"), // the families they can take a break for,
    supabase.rpc("my_retention_due"), // what of theirs is due to be deleted in the next 30 days,
    supabase.from("deletion_requests").select(DELETION_REQUEST_COLUMNS).order("created_at", { ascending: false }).limit(20), // and their deletion requests (the access rules show only theirs and ones about their children).
  ]);
  const factors = await supabase.auth.mfa.listFactors(); // Their authenticator apps (from the sign-in service, not the database).
  const twoStepOn = (factors.data?.totp ?? []).some((f) => f.status === "verified"); // Whether two-step login is turned on.
  const isStaff = viewer.roles.includes("admin") || viewer.roles.includes("tutor"); // CLG staff must always use it.
  const quoteRow = ((quote.data ?? []) as { agreed: boolean; can_choose: boolean }[])[0]; // Their quote choice, and whether they can make it. // End of the reads.
  const requestRows = (requests.data ?? []) as unknown as Request[]; // The requests.
  const consentRows = (consents.data ?? []) as unknown as Consent[]; // The agreements.
  const people = [ // Who a request can be about:
    ...((own.data ?? []) as { id: string; full_name: string }[]), // their own student profile,
    ...((links.data ?? []) as unknown as { student: { id: string; full_name: string } | null }[]) // and their children:
      .map((l) => l.student) // (each child)
      .filter((s): s is { id: string; full_name: string } => Boolean(s)), // leaving out missing ones.
  ]; // End of the list.
  const children = people.filter((p) => !((own.data ?? []) as { id: string }[]).some((o) => o.id === p.id)); // The children they look after (their own learner profile is part of "Me").

  return ( // Shows:
    <Page // a page:
      title="Your privacy" // titled "Your privacy",
      intro="See what CLG holds about you and your children, ask for changes, and choose what we send you. CLG replies to every request within 28 days." // with a short explanation.
    >{/* (end of the page's settings) */}
      <KeepCard due={(due.data ?? []) as DueItem[]} fromEmail={fromEmail} />{/* "Keep my account", when something is due to be deleted soon. */}
      <Card title="Download your information" description="Tick the parts you want and who they are about. You get one .zip file with an easy-to-read page, the same information as a data file, and any documents.">{/* A card for downloading: */}
        <form method="get" action="/my-privacy/download" className="space-y-4">{/* a form that asks for the download with the ticks chosen: */}
          <input type="hidden" name="chosen" value="1" />{/* (tells the download that the ticks were sent) */}
          <fieldset>{/* A group of tick boxes for the parts: */}
            <legend className="text-sm font-medium">What to include</legend>{/* its heading, */}
            <ul className="mt-2 space-y-2">{/* a list: */}
              {EXPORT_PARTS.map((part) => ( // for each part:
                <li key={part.id}>{/* a list item: */}
                  <label className="flex items-start gap-2 text-sm">{/* a line holding: */}
                    <input type="checkbox" name="part" value={part.id} defaultChecked className="mt-1" />{/* a tick box, ticked to start with, */}
                    <span>{/* and its words: */}
                      {part.label}{/* the part's name, */}
                      <span className="block text-xs text-zinc-500">{part.hint}</span>{/* with a small grey hint. */}
                    </span>{/* (end of the words) */}
                  </label>{/* End of the line. */}
                </li> // (end of the item)
              ))}{/* End of the loop. */}
            </ul>{/* End of the list. */}
          </fieldset>{/* End of the parts. */}
          <fieldset>{/* A group of tick boxes for the people: */}
            <legend className="text-sm font-medium">Who it is about</legend>{/* its heading, */}
            <ul className="mt-2 space-y-2">{/* a list: */}
              <li>{/* the person themselves: */}
                <label className="flex items-center gap-2 text-sm">{/* a line holding: */}
                  <input type="checkbox" name="person" value={viewer.id} defaultChecked />{/* a tick box, ticked to start with, */}
                  Me (my own account){/* and "Me". */}
                </label>{/* End of the line. */}
              </li>{/* (end of the item) */}
              {children.map((child) => ( // for each child they look after:
                <li key={child.id}>{/* a list item: */}
                  <label className="flex items-center gap-2 text-sm">{/* a line holding: */}
                    <input type="checkbox" name="person" value={child.id} defaultChecked />{/* a tick box, ticked to start with, */}
                    {child.full_name}{/* and the child's name. */}
                  </label>{/* End of the line. */}
                </li> // (end of the item)
              ))}{/* End of the loop. */}
            </ul>{/* End of the list. */}
          </fieldset>{/* End of the people. */}
          <button // the download button:
            type="submit" // sends the form,
            className="inline-block rounded-full bg-teal-700 px-5 py-2.5 text-sm font-medium text-white shadow-sm transition hover:bg-teal-900 hover:font-bold" // (the button style).
          >{/* (end of the button's settings) */}
            Download (.zip file){/* "Download (.zip file)". */}
          </button>{/* End of the button. */}
        </form>{/* End of the form. */}
        <p className="mt-3 text-xs text-zinc-500">{/* A small grey note: */}
          Open your-information.html in a web browser to read or print it. The data file can be moved to another service.
          Keep the download somewhere safe: it holds personal details.{/* how to open it, and to keep it safe. */}
        </p>{/* End of the note. */}
      </Card>{/* End of the card. */}

      <BreakCard families={(breakFamilies.data ?? []) as BreakFamily[]} />{/* "Take a break" (families and adult learners only). */}

      <DeleteCard viewerId={viewer.id} isStaff={isStaff} people={people} requests={(deletions.data ?? []) as DeletionRequest[]} />{/* "Delete your information", and deletion requests. */}

      <Card title="Ask CLG about your information" description="To see, fix or delete information, stop a use of it, withdraw consent, or make a complaint.">{/* A card for requests: */}
        <ActionForm action={makePrivacyRequest} submitLabel="Send to CLG">{/* a form that sends the request: */}
          <Select label="What would you like?" name="kind" required defaultValue="">{/* a drop-down of what they'd like: */}
            <option value="" disabled>{/* a blank first option that can't be picked: */}
              Choose one{/* "Choose one", */}
            </option>{/* (end of the option) */}
            {PRIVACY_REQUEST_KINDS.map((k) => ( // for each kind:
              <option key={k.id} value={k.id}>{/* an option: */}
                {k.label}{/* its words. */}
              </option> // (end of the option)
            ))}{/* End of the loop. */}
          </Select>{/* End of the drop-down. */}
          {people.length > 0 && ( // If they have children:
            <Select label="Who is it about?" name="student_id" defaultValue="">{/* a drop-down of who it's about: */}
              <option value="">Me (my own account)</option>{/* themselves, */}
              {people.map((p) => ( // for each child:
                <option key={p.id} value={p.id}>{/* an option: */}
                  {p.full_name}{/* their name. */}
                </option> // (end of the option)
              ))}{/* End of the loop. */}
            </Select> // End of the drop-down.
          )}{/* End of that part. */}
          <TextArea label="Details" name="details" required minLength={3} maxLength={2000} rows={4} />{/* The details box. */}
        </ActionForm>{/* End of the form. */}
        <ul className="mt-4 space-y-1 text-xs text-zinc-500">{/* A small grey list: */}
          {PRIVACY_REQUEST_KINDS.filter((k) => k.hint).map((k) => ( // for each kind with a hint:
            <li key={k.id}>{/* a list item: */}
              <strong>{k.label}:</strong> {k.hint}{/* its name and hint. */}
            </li> // (end of the item)
          ))}{/* End of the loop. */}
        </ul>{/* End of the list. */}
      </Card>{/* End of the card. */}

      <Card title="Your requests">{/* A card of their requests: */}
        {requestRows.length === 0 ? ( // if none:
          <Empty>No requests yet.</Empty> // says so.
        ) : ( // Otherwise:
          <ul className="space-y-4 text-sm">{/* a list: */}
            {requestRows.map((r) => ( // for each request:
              <li key={r.id} className="border-b border-zinc-100 pb-3 last:border-0">{/* a list item: */}
                <p>{/* a line: */}
                  <strong>{requestKindLabel(r.kind)}</strong>{/* the kind in bold, */}
                  {r.student ? ` about ${r.student.full_name}` : ""}: {REQUEST_STATUS_LABELS[r.status] ?? r.status}{/* who it's about, and where it's up to. */}
                </p>{/* End of the line. */}
                <p className="text-zinc-600">{/* A grey line: */}
                  Sent {plainDate(r.received_at)}.{" "}{/* when it was sent, */}
                  {r.status === "done" || r.status === "refused" // if it's finished,
                    ? "" // nothing,
                    : `CLG will reply by ${plainDate(r.extended_to ?? r.due_on)}.`}{/* otherwise when CLG will reply by, */}
                  {r.extended_to && r.extension_reason ? ` More time needed: ${r.extension_reason}` : ""}{/* and why more time is needed, if so. */}
                </p>{/* End of the line. */}
                {r.outcome && <p className="mt-1">CLG&apos;s answer: {r.outcome}</p>}{/* CLG's answer, if given. */}
                {r.status === "refused" && ( // If refused:
                  <p className="mt-1 text-xs text-zinc-500">{/* a small grey note: */}
                    If you are not happy with this, you can complain to the privacy regulator. In Australia that is
                    the <TextLink href="https://www.oaic.gov.au/privacy/privacy-complaints">OAIC</TextLink>.{/* how to complain to the OAIC. */}
                  </p> // End of the note.
                )}{/* End of that part. */}
              </li> // End of the list item.
            ))}{/* End of the loop. */}
          </ul> // End of the list.
        )}{/* End of the choice. */}
      </Card>{/* End of the card. */}

      <Card title="Two-step login" description="An extra check when you sign in: after your password, you enter a 6-digit code from an app on your phone. Someone who learns your password still cannot get in.">{/* A card for two-step login: */}
        {twoStepOn ? ( // if it is on:
          <div className="space-y-3">{/* a block with space between parts: */}
            <p className="text-sm">Two-step login is on.</p>{/* says it is on, */}
            {isStaff ? ( // for CLG staff:
              <p className="text-xs text-zinc-500">CLG staff must keep two-step login turned on.</p> // explains it stays on,
            ) : ( // for families and students:
              <ActionForm action={turnOffTwoStep} submitLabel="Turn off two-step login">{/* a button that turns it off: */}
                <p className="text-xs text-zinc-500">{/* a small grey note: */}
                  If you turn it off, you sign in with your password only.{/* what turning it off means. */}
                </p>{/* End of the note. */}
              </ActionForm> // End of the form.
            )}{/* End of the choice. */}
          </div> // End of the block.
        ) : ( // if it is off:
          <div className="space-y-3">{/* a block with space between parts: */}
            <p className="text-sm">Two-step login is off. We recommend turning it on. (Optional.)</p>{/* says it is off and recommended, */}
            <TextLink href="/mfa">Turn on two-step login</TextLink>{/* a link to set it up, */}
            <p className="text-xs text-zinc-500">{/* a small grey note: */}
              You will need an authenticator app on your phone, such as Microsoft Authenticator or Google Authenticator. If you
              ever lose your phone, contact CLG and we will turn it off for you after checking it is you.{/* what is needed, and what to do if the phone is lost. */}
            </p>{/* End of the note. */}
          </div> // End of the block.
        )}{/* End of the choice. */}
      </Card>{/* End of the card. */}

      <Card title="Emails from CLG">{/* A card for emails: */}
        <ActionForm action={setMarketingEmail} submitLabel="Save">{/* a form that saves the choice: */}
          <label className="flex items-start gap-2 text-sm">{/* a line holding: */}
            <input type="checkbox" name="marketing" defaultChecked={marketing.data === true} className="mt-1" />{/* a tick box for news and offers, */}
            <span>Send me CLG news and offers by email. (Off unless you turn it on.)</span>{/* and its words. */}
          </label>{/* End of the line. */}
          <p className="text-xs text-zinc-500">{/* A small grey note: */}
            Messages about sessions, invoices and safety are always sent, because they are part of CLG&apos;s support.{/* that service messages are always sent. */}
          </p>{/* End of the note. */}
        </ActionForm>{/* End of the form. */}
      </Card>{/* End of the card. */}

      {quoteRow?.can_choose && ( // For anyone 18 or over (learners under 18 are never quoted):
        <Card title="Quoting what you write">{/* A card for the quote choice: */}
          <ActionForm action={setQuotePermission} submitLabel="Save">{/* a form that saves the choice: */}
            <label className="flex items-start gap-2 text-sm">{/* a line holding: */}
              <input type="checkbox" name="quote" defaultChecked={quoteRow.agreed} className="mt-1" />{/* a tick box, */}
              <span>CLG may use short quotes from what I write to CLG (for example in the help chat or feedback) in its advertising, without my name or anything that could identify me or my child. (Off unless you turn it on.)</span>{/* and its words. */}
            </label>{/* End of the line. */}
            <p className="text-xs text-zinc-500">{/* A small grey note: */}
              You can turn this off any time, and CLG will stop using new quotes from you. CLG never quotes learners under 18.{/* that it can be withdrawn. */}
            </p>{/* End of the note. */}
          </ActionForm>{/* End of the form. */}
        </Card> // End of the card.
      )}{/* End of the quote part. */}

      <Card collapsible defaultOpen={false} title="What you have agreed to">{/* A closed card of agreements: */}
        {consentRows.length === 0 ? ( // if none:
          <Empty>Nothing recorded.</Empty> // says so.
        ) : ( // Otherwise:
          <Table headings={["Agreement", "Given", "Withdrawn"]}>{/* a table with these headings: */}
            {consentRows.map((c) => ( // for each agreement:
              <tr key={c.id}>{/* a row: */}
                <td>{/* a cell: */}
                  {CONSENT_LABELS[c.kind] ?? c.kind}{/* the agreement's name, */}
                  {c.student ? ` for ${c.student.full_name}` : ""}{/* and the child, if any. */}
                </td>{/* End of the cell. */}
                <td>{plainDate(c.given_at)}</td>{/* When given, */}
                <td>{c.withdrawn_at ? plainDate(c.withdrawn_at) : "-"}</td>{/* when withdrawn (or "-"). */}
              </tr> // End of the row.
            ))}{/* End of the loop. */}
          </Table> // End of the table.
        )}{/* End of the choice. */}
        <p className="mt-3 text-xs text-zinc-500">{/* A small grey note: */}
          To withdraw an agreement, use &quot;Withdraw a consent&quot; above. Read the{" "}{/* how to withdraw, and a link to */}
          <TextLink href="/privacy">privacy policy</TextLink>.{/* the privacy policy. */}
        </p>{/* End of the note. */}
      </Card>{/* End of the card. */}
    </Page> // End of the page.
  ); // End of what's shown.
} // End of MyPrivacyPage.
