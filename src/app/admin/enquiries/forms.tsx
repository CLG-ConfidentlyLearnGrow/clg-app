// Summary: the admin form for one tutoring enquiry: its status (new,
// contacted, joined or closed) and private notes (Carla, 12 Dec 2026).
//
"use client"; // Runs in the browser, so the form can show its result straight away.

import { saveTutoringEnquiry } from "@/app/actions/tutoring-enquiries"; // The server action that saves the update.
import { ActionForm } from "@/components/action-form"; // The form that sends to a server action and shows its reply.
import { Select, TextArea } from "@/components/ui"; // A list and a multi-line box.
import { ENQUIRY_STATUSES, ENQUIRY_STATUS_NAMES } from "@/lib/tutoring-enquiries"; // Where an enquiry can be up to, and the words.

// The status and notes form.
export function EnquiryForm({ id, status, notes }: { id: string; status: string; notes: string | null }) {
  return ( // Shows:
    <ActionForm action={saveTutoringEnquiry} submitLabel="Save">{/* a form that saves the update: */}
      <input type="hidden" name="id" value={id} />{/* the enquiry's id, hidden, */}
      <Select label="Status" name="status" defaultValue={status}>{/* the status list: */}
        {ENQUIRY_STATUSES.map((s) => <option key={s} value={s}>{ENQUIRY_STATUS_NAMES[s]}</option>)}{/* each status. */}
      </Select>{/* End of the list. */}
      <TextArea label="Private notes" name="admin_notes" rows={4} maxLength={4000} defaultValue={notes ?? ""} hint="For example: when you called, what they would like, and what happens next. Only front-desk admins see these." />{/* the notes. */}
    </ActionForm> // End of the form.
  ); // End of what's shown.
} // End of EnquiryForm.
