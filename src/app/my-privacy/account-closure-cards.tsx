// Summary: the Your privacy cards for "Keep my account", "Take a break" and
// "Delete your information" (Carla, 30 Dec 2026). The page reads the data
// and passes it in; the database decides who may do what.
// See docs/features/take-a-break-and-delete-requests.md.
//
import { askToDelete, cancelDeletion, endBreak, keepMyAccount, objectToDeletion, startBreak } from "@/app/actions/account-closure"; // The server actions these cards use.
import { ActionForm } from "@/components/action-form"; // The form that sends to a server action and shows its reply.
import { Card, Empty, TextArea, TextLink } from "@/components/ui"; // The card, "nothing yet" note, text box and link style.
import { DELETION_STATUS_LABELS, deletionIsOpen, type DeletionRequest } from "@/lib/account-closure"; // Request words and shape.
import { dollars } from "@/lib/billing/money"; // Writes cents as dollars.
import { plainDate } from "@/lib/privacy"; // Dates in words.

// A family the person can take a break for.
export type BreakFamily = { family_id: string; family_name: string; on_break: boolean; break_since: string | null; sessions_booked: number }; // its id, name, whether on a break, since when, and sessions still booked

// Something of the person's that is due to be deleted soon.
export type DueItem = { kind: string; name: string; due_on: string }; // a login or learner, its name, and the day it is due

// The "Keep my account" card: shown when something is due to be deleted in
// the next 30 days, or when the person came from a warning email.
export function KeepCard({ due, fromEmail }: { due: DueItem[]; fromEmail: boolean }) {
  if (due.length === 0 && !fromEmail) return null; // Nothing due and not from the email: shows nothing.
  return ( // Shows:
    <div id="keep">{/* a block the email link jumps to: */}
      <Card title="Keep my account" description="CLG deletes information it no longer needs, to protect your privacy. If you would like CLG to keep yours, press the button.">{/* a card: */}
        {due.length === 0 ? ( // nothing due:
          <p className="text-sm">Nothing of yours is due to be deleted in the next 30 days.</p> // says so,
        ) : ( // otherwise:
          <ul className="mb-3 list-disc space-y-1 pl-5 text-sm">{/* a list: */}
            {due.map((d) => ( // for each one due:
              <li key={`${d.kind}-${d.name}`}>{/* an item: */}
                {d.kind === "account" ? "Your login" : `${d.name}'s records`} will be deleted on {plainDate(d.due_on)}.{/* what, and when. */}
              </li> // (end of the item)
            ))}{/* End of the loop. */}
          </ul> // End of the list.
        )}{/* End of the choice. */}
        <ActionForm action={keepMyAccount} submitLabel="Keep my account">{/* the button: */}
          <p className="text-xs text-zinc-500">{/* a small grey note: */}
            This keeps your login and the records of the learners you look after, and the usual keeping period starts again from today. You can still download or delete your information at any time.{/* what it does. */}
          </p>{/* End of the note. */}
        </ActionForm>{/* End of the form. */}
      </Card>{/* End of the card. */}
    </div> // End of the block.
  ); // End of what is shown.
} // End of KeepCard.

// The "Take a break" card: one part per family the person looks after.
export function BreakCard({ families }: { families: BreakFamily[] }) {
  if (families.length === 0) return null; // Not a parent or adult learner: shows nothing.
  return ( // Shows:
    <Card title="Take a break" description="Pause your family's tutoring and come back whenever you like. Nothing is deleted, there is no time limit, and nothing is charged while you are on a break.">{/* a card: */}
      <ul className="space-y-6">{/* a list: */}
        {families.map((f) => ( // for each family:
          <li key={f.family_id} className="border-b border-zinc-100 pb-4 last:border-0">{/* an item: */}
            {families.length > 1 && <p className="mb-2 text-sm font-medium">{f.family_name}</p>}{/* the family's name, when there is more than one, */}
            {f.on_break ? ( // on a break:
              <ActionForm action={endBreak} submitLabel="Come back">{/* a "Come back" button: */}
                <input type="hidden" name="family_id" value={f.family_id} />{/* which family (hidden), */}
                <p className="text-sm">Your family has been taking a break since {f.break_since ? plainDate(f.break_since) : "recently"}.</p>{/* since when, */}
                <p className="text-xs text-zinc-500">When you come back, CLG will help you find a tutor and times again.</p>{/* what happens next. */}
              </ActionForm> // End of the form.
            ) : ( // not on a break:
              <ActionForm action={startBreak} submitLabel="Take a break">{/* a "Take a break" form: */}
                <input type="hidden" name="family_id" value={f.family_id} />{/* which family (hidden), */}
                <ul className="list-disc space-y-1 pl-5 text-xs text-zinc-600">{/* what happens: */}
                  <li>First cancel any sessions still booked (the usual cancellation rules apply).{f.sessions_booked > 0 ? ` You have ${f.sessions_booked} still booked.` : ""}</li>{/* sessions first, with how many are left, */}
                  <li>Your tutor matches end and any waiting list places close, so your tutor may be matched with another learner.</li>{/* matches end, */}
                  <li>Invoices you already owe stay owing, and any credit stays on your account.</li>{/* money, */}
                  <li>CLG keeps a learner&apos;s records for 2 years after their last session. You will get emails 30 days and 7 days before anything is deleted.</li>{/* the keeping rule and warnings, */}
                </ul>{/* End of the list. */}
                <TextArea label="Why are you taking a break? (optional)" name="reason" maxLength={500} rows={2} />{/* why (optional). */}
              </ActionForm> // End of the form.
            )}{/* End of the choice. */}
          </li> // End of the item.
        ))}{/* End of the loop. */}
      </ul>{/* End of the list. */}
    </Card> // End of the card.
  ); // End of what is shown.
} // End of BreakCard.

// The "Delete your information" card: a request to CLG, and the person's
// deletion requests (their own, and ones about their children by another
// parent, which they can object to).
export function DeleteCard({
  viewerId, // The signed-in person's id.
  isStaff, // Whether they are CLG staff (staff records are kept by law).
  people, // The learners they can ask about: their own learner record and their children.
  requests, // Their deletion requests, and ones about their children.
}: { viewerId: string; isStaff: boolean; people: { id: string; full_name: string }[]; requests: DeletionRequest[] }) {
  const open = requests.filter((r) => deletionIsOpen(r.status)); // Requests still open.
  const mineOpen = open.some((r) => r.asked_by === viewerId); // Whether they already have one open.
  return ( // Shows:
    <Card title="Delete your information" description="Ask CLG to delete your login, or a learner's records. CLG checks every request first and replies within 28 days.">{/* a card: */}
      {mineOpen ? ( // already one open:
        <p className="text-sm">You have a request open. You can follow it, or cancel it, below.</p> // says so,
      ) : isStaff && people.length === 0 ? ( // CLG staff with nobody else to ask about:
        <p className="text-sm">CLG must keep staff records under employment law. To ask what can be deleted, use &quot;Ask CLG about your information&quot; above.</p> // points to the general request,
      ) : ( // otherwise the form:
        <ActionForm action={askToDelete} submitLabel="Send my request to CLG">{/* a form: */}
          <p className="text-sm">{/* step 1: */}
            <strong>Step 1.</strong> Download a copy first, using &quot;Download your information&quot; above. Once information is deleted, CLG cannot get it back.{/* download first, */}
          </p>{/* End of step 1. */}
          <fieldset>{/* step 2: the tick boxes */}
            <legend className="text-sm"><strong>Step 2.</strong> Tick what you would like deleted.</legend>{/* the heading, */}
            <ul className="mt-2 space-y-2">{/* a list: */}
              {!isStaff && ( // not staff:
                <li>{/* their own login: */}
                  <label className="flex items-start gap-2 text-sm">{/* a line holding: */}
                    <input type="checkbox" name="own" className="mt-1" />{/* a tick box, */}
                    <span>My login and my own details{/* and its words, */}
                      <span className="block text-xs text-zinc-500">If you are the only parent or carer of a child in the app, tick the child too.</span>{/* with a hint. */}
                    </span>{/* (end of the words) */}
                  </label>{/* End of the line. */}
                </li> // (end of the item)
              )}{/* End of the login part. */}
              {people.map((p) => ( // for each learner:
                <li key={p.id}>{/* an item: */}
                  <label className="flex items-center gap-2 text-sm">{/* a line holding: */}
                    <input type="checkbox" name="student" value={p.id} />{/* a tick box, */}
                    {p.full_name}&apos;s learner records{/* and the learner's name. */}
                  </label>{/* End of the line. */}
                </li> // (end of the item)
              ))}{/* End of the loop. */}
            </ul>{/* End of the list. */}
          </fieldset>{/* End of step 2. */}
          <TextArea label="Anything CLG should know? (optional)" name="reason" maxLength={1000} rows={2} />{/* why (optional). */}
          <div className="rounded-lg bg-zinc-50 p-3 text-xs text-zinc-700">{/* what happens next: */}
            <p className="font-medium">What happens next</p>{/* the heading, */}
            <ul className="mt-1 list-disc space-y-1 pl-5">{/* a list: */}
              <li>CLG checks the request. Any other parent or carer of the child is told and can say if they do not agree.</li>{/* checking and other parents, */}
              <li>Once CLG approves it, you have 14 days to change your mind and cancel it here. Then the information is deleted.</li>{/* the 14 days, */}
              <li>Sessions still booked are cancelled. Sessions you paid for in advance and not yet held are refunded. Credits are not refunded. Invoices you owe stay owing.</li>{/* money, */}
              <li>CLG keeps only what the law requires: invoices and payment records, and any child safety records.</li>{/* what is kept, */}
              <li>If you only want a break, use &quot;Take a break&quot; instead: nothing is deleted.</li>{/* the break option. */}
            </ul>{/* End of the list. */}
          </div>{/* End of the box. */}
          <label className="flex items-start gap-2 text-sm">{/* the "I understand" line: */}
            <input type="checkbox" name="understood" required className="mt-1" />{/* a tick box, */}
            <span>I have read what happens next.</span>{/* and its words. */}
          </label>{/* End of the line. */}
        </ActionForm> // End of the form.
      )}{/* End of the choice. */}

      <h3 className="mt-6 mb-2 text-sm font-semibold">Deletion requests</h3>{/* The list's heading. */}
      {requests.length === 0 ? ( // none:
        <Empty>No deletion requests.</Empty> // says so.
      ) : ( // otherwise:
        <ul className="space-y-4 text-sm">{/* a list: */}
          {requests.map((r) => { // for each request:
            const mine = r.asked_by === viewerId; // whether this person asked for it,
            return ( // shows:
              <li key={r.id} className="border-b border-zinc-100 pb-3 last:border-0">{/* an item: */}
                <p>{/* a line: */}
                  <strong>{r.names ?? "Deletion request"}</strong>: {DELETION_STATUS_LABELS[r.status] ?? r.status}{/* who, and where it is up to, */}
                  {r.status === "cooling_off" && r.delete_on ? `. To be deleted on ${plainDate(r.delete_on)}` : ""}.{/* the date, if approved, */}
                </p>{/* End of the line. */}
                <p className="text-xs text-zinc-500">{mine ? "You asked" : "Another parent or carer asked"} on {plainDate(r.created_at)}.</p>{/* who asked and when, */}
                {r.status === "cooling_off" && r.refund_cents > 0 && ( // a refund is due:
                  <p className="text-xs text-zinc-500">Sessions paid in advance to be refunded: {dollars(r.refund_cents)}.</p> // how much,
                )}{/* End of the refund line. */}
                {r.answer && <p className="mt-1">CLG&apos;s answer: {r.answer}</p>}{/* CLG's answer, if given. */}
                {r.status === "refused" && ( // refused:
                  <p className="mt-1 text-xs text-zinc-500">{/* a small grey note: */}
                    If you are not happy with this, you can complain to the{" "}<TextLink href="https://www.oaic.gov.au/privacy/privacy-complaints">OAIC</TextLink>.{/* how to complain. */}
                  </p> // End of the note.
                )}{/* End of the refused part. */}
                {deletionIsOpen(r.status) && mine && ( // open and theirs:
                  <div className="mt-2">{/* a block: */}
                    <ActionForm action={cancelDeletion} submitLabel="Cancel this request">{/* a cancel button: */}
                      <input type="hidden" name="id" value={r.id} />{/* which request (hidden). */}
                    </ActionForm>{/* End of the form. */}
                  </div> // End of the block.
                )}{/* End of the cancel part. */}
                {(r.status === "waiting" || r.status === "cooling_off") && !mine && ( // open and asked by another parent:
                  <div className="mt-2">{/* a block: */}
                    <ActionForm action={objectToDeletion} submitLabel="I do not agree">{/* an objection form: */}
                      <input type="hidden" name="id" value={r.id} />{/* which request (hidden), */}
                      <TextArea label="Why do you not agree?" name="why" required minLength={3} maxLength={1000} rows={2} />{/* why. */}
                    </ActionForm>{/* End of the form. */}
                  </div> // End of the block.
                )}{/* End of the objection part. */}
              </li> // End of the item.
            ); // End of what is shown for this request.
          })}{/* End of the loop. */}
        </ul> // End of the list.
      )}{/* End of the choice. */}
    </Card> // End of the card.
  ); // End of what is shown.
} // End of DeleteCard.
