// Summary: the admin forms for "set work" (Carla, 27 Dec 2026): set admin
// work for a tutor, and cancel set work that is no longer needed.
//
"use client"; // Runs in the browser, so the forms can react straight away.

import { useActionState } from "react"; // Runs a server action from a form and keeps its reply.
import { addSetWork, cancelSetWork } from "@/app/actions/set-work"; // The server actions these forms send to.
import { ActionForm } from "@/components/action-form"; // The form that sends to a server action and shows its reply.
import { BusyButton, Field, FormMessage, Select, TextArea } from "@/components/ui"; // The busy button, input box, reply message, drop-down and larger text box.
import { initialFormState } from "@/lib/forms"; // The starting (empty) form reply.

// The form to set work for a tutor.
export function AddSetWorkForm({ tutors, tutorId }: { tutors: { id: string; name: string }[]; tutorId?: string }) { // Takes the tutors to choose from, and one to start on (if any).
  return ( // Shows:
    <ActionForm action={addSetWork} submitLabel="Set this work">{/* a form that sets the work: */}
      <div className="grid gap-4 sm:grid-cols-2">{/* two columns on wider screens: */}
        <Select label="Tutor" name="account_id" defaultValue={tutorId ?? ""} required>{/* the tutor: */}
          <option value="" disabled>Choose a tutor</option>{/* a prompt, */}
          {tutors.map((t) => <option key={t.id} value={t.id}>{t.name}</option>)}{/* each tutor. */}
        </Select>{/* End of the choice. */}
        <Field label="Minutes it takes" name="minutes" type="number" min={5} max={480} step={5} defaultValue={30} required />{/* about how long it takes, */}
      </div>{/* End of the columns. */}
      <Field label="What it is" name="title" required minLength={2} maxLength={150} hint="For example: Make 10 fraction flash cards for Year 5." />{/* a short name, */}
      <TextArea label="Details (optional)" name="details" rows={3} maxLength={2000} hint="What to do, where to save it, and anything they need to know." />{/* more detail, */}
      <Field label="Due by (optional)" name="due_on" type="date" hint="Leave blank if it can be done whenever there is time, such as when a student does not come." />{/* and an optional due date. */}
    </ActionForm> // End of the form.
  ); // End of what's shown.
} // End of AddSetWorkForm.

// A small button to cancel set work.
export function CancelSetWorkButton({ id }: { id: string }) { // Takes the set work's id.
  const [state, formAction] = useActionState(cancelSetWork, initialFormState); // The reply and the form's sender.
  return ( // Shows:
    <form action={formAction} className="inline">{/* a small form: */}
      <input type="hidden" name="id" value={id} />{/* the set work's id (hidden), */}
      <BusyButton type="submit" className="text-sm font-medium text-red-700 hover:underline">Cancel</BusyButton>{/* the button, */}
      <FormMessage state={state} />{/* and the reply. */}
    </form> // End of the form.
  ); // End of what's shown.
} // End of CancelSetWorkButton.
