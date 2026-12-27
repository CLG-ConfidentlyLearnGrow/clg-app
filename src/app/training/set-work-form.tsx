// Summary: the tutor's form to mark a piece of set work done, saying what
// they did (Carla, 27 Dec 2026).
//
"use client"; // Runs in the browser, so the form can react straight away.

import { finishSetWork } from "@/app/actions/set-work"; // The server action this form sends to.
import { ActionForm } from "@/components/action-form"; // The form that sends to a server action and shows its reply.
import { TextArea } from "@/components/ui"; // The larger text box.

// The "mark done" form for one piece of set work.
export function FinishSetWorkForm({ id }: { id: string }) { // Takes the set work's id.
  return ( // Shows:
    <ActionForm action={finishSetWork} submitLabel="Mark done">{/* a form that marks it done: */}
      <input type="hidden" name="id" value={id} />{/* the set work's id (hidden), */}
      <TextArea label="What you did" name="note" rows={2} maxLength={1000} required hint="One or two lines, for example where you saved it." />{/* and what they did. */}
    </ActionForm> // End of the form.
  ); // End of what's shown.
} // End of FinishSetWorkForm.
