// Summary: the admin forms for one tutoring enquiry or new profile (Carla,
// 12 and 30 Dec 2026): its status, connecting it to the family's profile
// (and each learner to their child), and the status of a new profile made
// without an enquiry. Learner notes have their own form in
// src/components/learner-notes-form.tsx.
//
"use client"; // Runs in the browser, so each form can show its result straight away.

import {
  connectEnquiryLearner, // Connects one learner to a child in the profile.
  connectTutoringEnquiry, // Connects the enquiry to a profile by email.
  disconnectTutoringEnquiry, // Disconnects the enquiry from its profile.
  saveProfileFollowUp, // Saves a new profile's follow-up status.
  saveTutoringEnquiry, // Saves the enquiry's status.
} from "@/app/actions/tutoring-enquiries"; // (the server actions)
import { ActionForm } from "@/components/action-form"; // The form that sends to a server action and shows its reply.
import { Field, Select } from "@/components/ui"; // A text box and a list.
import { ENQUIRY_STATUS_NAMES, MANUAL_STATUSES } from "@/lib/tutoring-enquiries"; // The status words, and the statuses chosen by hand.

// The status form. Before a profile is connected: New, Contacted or Closed.
// Once connected, the status is "Has a profile" by itself, and can only be
// closed (for example if they leave).
export function EnquiryForm({ id, status, connected }: { id: string; status: string; connected: boolean }) {
  const choices = connected ? (["joined", "closed"] as const) : MANUAL_STATUSES; // The statuses offered.
  return ( // Shows:
    <ActionForm action={saveTutoringEnquiry} submitLabel="Save status">{/* a form that saves the status: */}
      <input type="hidden" name="id" value={id} />{/* the enquiry's id, hidden, */}
      <Select label="Status" name="status" defaultValue={status}>{/* the status list: */}
        {choices.map((s) => <option key={s} value={s}>{ENQUIRY_STATUS_NAMES[s]}</option>)}{/* each status offered. */}
      </Select>{/* End of the list. */}
    </ActionForm> // End of the form.
  ); // End of what's shown.
} // End of EnquiryForm.

// Connects the enquiry to a profile by its email. The box starts with the
// suggested email when a profile with the enquiry's email already exists.
export function ConnectProfileForm({ id, email }: { id: string; email?: string }) {
  return ( // Shows:
    <ActionForm action={connectTutoringEnquiry} submitLabel="Connect profile">{/* a form that connects the profile: */}
      <input type="hidden" name="id" value={id} />{/* the enquiry's id, hidden, */}
      <Field label="Email of their CLG profile" name="email" type="email" required defaultValue={email ?? ""} hint="Use this when they signed up with a different email, or already had a profile before they sent the form. The email must be confirmed." />{/* the profile's email. */}
    </ActionForm> // End of the form.
  ); // End of what's shown.
} // End of ConnectProfileForm.

// Disconnects the enquiry from its profile.
export function DisconnectProfileForm({ id }: { id: string }) {
  return ( // Shows:
    <ActionForm action={disconnectTutoringEnquiry} submitLabel="Disconnect profile">{/* a form that disconnects it: */}
      <input type="hidden" name="id" value={id} />{/* the enquiry's id, hidden. */}
    </ActionForm> // End of the form.
  ); // End of what's shown.
} // End of DisconnectProfileForm.

// Chooses which child in the profile one learner on the enquiry is.
export function LearnerConnectForm({ id, learner, label, studentId, students }: { id: string; learner: number; label: string; studentId: string | null; students: { id: string; name: string }[] }) {
  return ( // Shows:
    <ActionForm action={connectEnquiryLearner} submitLabel="Save">{/* a form that saves the choice: */}
      <input type="hidden" name="id" value={id} />{/* the enquiry's id, hidden, */}
      <input type="hidden" name="learner" value={learner} />{/* which learner on it, hidden, */}
      <Select label={label} name="student_id" defaultValue={studentId ?? ""}>{/* the list of children: */}
        <option value="">Not connected</option>{/* no child, */}
        {students.map((s) => <option key={s.id} value={s.id}>{s.name}</option>)}{/* each child in the profile. */}
      </Select>{/* End of the list. */}
    </ActionForm> // End of the form.
  ); // End of what's shown.
} // End of LearnerConnectForm.

// The status of a new profile made without an enquiry.
export function FollowUpForm({ accountId, status }: { accountId: string; status: string }) {
  return ( // Shows:
    <ActionForm action={saveProfileFollowUp} submitLabel="Save status">{/* a form that saves the status: */}
      <input type="hidden" name="account_id" value={accountId} />{/* the profile's id, hidden, */}
      <Select label="Status" name="status" defaultValue={status}>{/* the status list: */}
        {MANUAL_STATUSES.map((s) => <option key={s} value={s}>{ENQUIRY_STATUS_NAMES[s]}</option>)}{/* New, Contacted or Closed. */}
      </Select>{/* End of the list. */}
    </ActionForm> // End of the form.
  ); // End of what's shown.
} // End of FollowUpForm.
