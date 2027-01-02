// Summary: the "Deletion requests" card on the admin privacy page (Carla,
// 30 Dec 2026). Every deletion goes through the owner: approve (starts the
// 14 days to change your mind), refuse with a reason, delete now (when the
// legal time limit would otherwise be passed), and mark refunds of prepaid
// sessions as done. Other full admins see the list but cannot decide.
// See docs/features/take-a-break-and-delete-requests.md.
//
import { decideDeletion } from "@/app/actions/account-closure"; // The owner's decision action.
import { ActionForm } from "@/components/action-form"; // The form that sends to a server action and shows its reply.
import { Card, Empty, Select, TextArea } from "@/components/ui"; // The card, "nothing yet" note, drop-down and text box.
import { DELETION_STATUS_LABELS, deletionIsOpen, type DeletionRequest } from "@/lib/account-closure"; // Request words and shape.
import { dollars } from "@/lib/billing/money"; // Writes cents as dollars.
import { plainDate } from "@/lib/privacy"; // Dates in words.
import { adelaideDay } from "@/lib/adelaide-day"; // Turns a database time into the day it was in Adelaide.

// A deletion request with the asker's name (read by the page).
export type AdminDeletionRequest = DeletionRequest & { asker: { full_name: string } | null }; // the request, and who asked

// The card listing deletion requests that need the owner, and refunds still to do.
export function DeletionRequestsCard({ rows, isOwner }: { rows: AdminDeletionRequest[]; isOwner: boolean }) {
  const today = new Date().toISOString().slice(0, 10); // Today's date (for late warnings).
  return ( // Shows:
    <Card // a card:
      title="Deletion requests" // titled "Deletion requests",
      description="Only the owner decides. Approving starts 14 days for the person to change their mind; the nightly job then deletes the information. Use Delete now only when the reply date would otherwise be passed. Records the law requires (invoices, payments, contracts, pay and child safety records) are never deleted." // with the rules.
    >{/* (end of the card's settings) */}
      {rows.length === 0 ? ( // none:
        <Empty>No deletion requests need you.</Empty> // says so.
      ) : ( // otherwise:
        <ul className="space-y-6">{/* a list: */}
          {rows.map((r) => { // for each request:
            const late = r.delete_on !== null && adelaideDay(r.delete_on) > r.legal_due_on; // whether the 14 days end after the reply date,
            const refundWaiting = (r.refund_cents > 0 || r.deposit_cents > 0) && !r.refund_done_at; // whether money is still to give back,
            return ( // shows:
              <li key={r.id} className="border-b border-zinc-100 pb-6 last:border-0">{/* an item: */}
                <p className="text-sm">{/* a line: */}
                  <strong>{r.names ?? "Deleted person"}</strong>, asked by {r.asker?.full_name ?? "a deleted login"} on {plainDate(r.created_at)}.{" "}{/* who, who asked, and when, */}
                  {DELETION_STATUS_LABELS[r.status] ?? r.status}.{/* where it is up to, */}
                </p>{/* End of the line. */}
                <p className={`text-sm ${deletionIsOpen(r.status) && r.legal_due_on < today ? "font-semibold text-red-700" : "text-zinc-600"}`}>{/* the reply date, in red if passed: */}
                  Must be finished by {plainDate(r.legal_due_on)}.{/* the date, */}
                  {r.status === "cooling_off" && r.delete_on ? ` To be deleted on ${plainDate(r.delete_on)}.` : ""}{/* when it will be deleted, */}
                </p>{/* End of the line. */}
                {late && r.status === "cooling_off" && ( // the 14 days end too late:
                  <p className="text-sm font-semibold text-red-700">The 14 days end after the reply date. Use Delete now on or before {plainDate(r.legal_due_on)}.</p> // says to fast-track,
                )}{/* End of the late warning. */}
                {r.reason && <p className="mt-1 text-sm whitespace-pre-line text-zinc-700">Their words: {r.reason}</p>}{/* why, if they said, */}
                {r.objection && <p className="mt-1 text-sm whitespace-pre-line text-amber-800">Another parent does not agree: {r.objection}</p>}{/* the objection, if any, */}
                {r.approved_at && ( // once approved, the money:
                  <p className="mt-1 text-sm text-zinc-700">{/* a line: */}
                    Prepaid sessions to refund: {dollars(r.refund_cents)}. Booking deposits held: {dollars(r.deposit_cents)}. Invoices still owing: {dollars(r.unpaid_cents)}.{/* the amounts, */}
                    {refundWaiting ? " Check each invoice before refunding: part may have been paid with credit, which is not refunded." : ""}{/* a reminder to check, */}
                  </p> // End of the line.
                )}{/* End of the money. */}
                {isOwner && (deletionIsOpen(r.status) || refundWaiting) && ( // the owner's decision form:
                  <div className="mt-3">{/* a block: */}
                    <ActionForm action={decideDeletion} submitLabel="Save">{/* the form: */}
                      <input type="hidden" name="id" value={r.id} />{/* which request (hidden), */}
                      <Select label="What would you like to do?" name="decision" required defaultValue="">{/* the choices: */}
                        <option value="" disabled>Choose one</option>{/* a blank first option, */}
                        {(r.status === "waiting" || r.status === "objected") && <option value="approve">Approve (starts the 14 days)</option>}{/* approve, */}
                        {deletionIsOpen(r.status) && <option value="refuse">Refuse (write the reason below)</option>}{/* refuse, */}
                        {r.status === "cooling_off" && <option value="delete_now">Delete now (skips the rest of the 14 days)</option>}{/* delete now, */}
                        {refundWaiting && r.status === "done" && <option value="refund_done">Refund done</option>}{/* refund done. */}
                      </Select>{/* End of the choices. */}
                      <TextArea label="Words to the person (needed when refusing; shown to them)" name="words" maxLength={2000} rows={2} />{/* the words, */}
                      <label className="flex items-start gap-2 text-sm">{/* the safety tick: */}
                        <input type="checkbox" name="checked" className="mt-1" />{/* a tick box, */}
                        <span>For Delete now: I have checked there is no hold, child safety matter or legal reason to keep these records. Deleting cannot be undone.</span>{/* and its words. */}
                      </label>{/* End of the line. */}
                    </ActionForm>{/* End of the form. */}
                  </div> // End of the block.
                )}{/* End of the owner's form. */}
              </li> // End of the item.
            ); // End of what is shown for this request.
          })}{/* End of the loop. */}
        </ul> // End of the list.
      )}{/* End of the choice. */}
    </Card> // End of the card.
  ); // End of what is shown.
} // End of DeletionRequestsCard.
