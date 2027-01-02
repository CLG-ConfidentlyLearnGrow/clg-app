// Summary: shared words for "Take a break" and deletion requests (Carla,
// 30 Dec 2026), used by the Your privacy page and the admin privacy page.
// See docs/features/take-a-break-and-delete-requests.md.

import { ownWords } from "@/lib/db-words"; // Tells the database's own plain refusals apart from its built-in technical messages.

// A deletion request as the pages read it (never the kept email address).
export type DeletionRequest = {
  id: string; // its id,
  privacy_request_id: string | null; // the privacy request it belongs to,
  asked_by: string | null; // who asked (empty once their login is deleted),
  own_account: string | null; // the login to delete, when the asker ticked "My login",
  names: string | null; // who is being deleted, in words (cleared when done),
  reason: string | null; // why, if the asker said,
  status: string; // where it is up to,
  legal_due_on: string; // the date CLG must have finished by,
  approved_at: string | null; // when the owner approved it,
  delete_on: string | null; // when it will be carried out,
  objected_at: string | null; // when another parent objected,
  objected_by: string | null; // who objected,
  objection: string | null; // what they said,
  refund_cents: number; // prepaid sessions to refund,
  deposit_cents: number; // booking deposits still held,
  unpaid_cents: number; // invoices still owing,
  refund_done_at: string | null; // when the refund was marked done,
  answer: string | null; // the owner's words to the asker,
  done_at: string | null; // when it was carried out or closed,
  created_at: string; // when it was asked for.
}; // End of the shape.

// The columns to read for a deletion request (the same list as the shape above).
export const DELETION_REQUEST_COLUMNS =
  "id, privacy_request_id, asked_by, own_account, names, reason, status, legal_due_on, approved_at, delete_on, objected_at, objected_by, objection, refund_cents, deposit_cents, unpaid_cents, refund_done_at, answer, done_at, created_at"; // every column except the kept email

// Plain words for each stage of a deletion request.
export const DELETION_STATUS_LABELS: Record<string, string> = {
  waiting: "Waiting for CLG to check it", // the owner has not decided yet,
  cooling_off: "Approved: in the 14 days to change your mind", // approved, waiting the 14 days,
  objected: "Paused: another parent or carer does not agree, so CLG is deciding", // another parent objected,
  done: "Done", // carried out,
  cancelled: "Cancelled", // cancelled by the asker,
  refused: "Refused", // refused by the owner (with a reason).
}; // End of the labels.

// The statuses where a request is still open.
export const OPEN_DELETION_STATUSES = ["waiting", "cooling_off", "objected"]; // waiting, in the 14 days, or objected to

// True when a deletion request is still open.
export function deletionIsOpen(status: string): boolean {
  return OPEN_DELETION_STATUSES.includes(status); // one of the open statuses
} // End of deletionIsOpen.

// Database error codes whose messages are written for people to read (the
// database's own plain-English refusals), so the page can show them as they are.
const READABLE_CODES = new Set(["22023", "23514", "42501", "02000", "54000"]); // bad input, a rule, not allowed, not found, too many

// Turns a database error into a message for the person: the database's own
// words when they are written for people, otherwise a general message.
export function readableError(error: { code?: string; message: string } | null, fallback: string): string | null {
  if (!error) return null; // no error: nothing to show
  return ownWords(error, [...READABLE_CODES]) ? error.message : fallback; // the database's own plain words, or the general message (never a built-in technical message)
} // End of readableError.
