// Summary: after finishing a paid training module, the person checks the
// time the app recorded, or changes it with a reason (for example reading
// offline, or a connection fault). Pay uses this time. It can be checked
// once, until the end of the day they finish (Carla, 29 and 30 Dec 2026).
//
"use client"; // Runs in the browser, so the form can show its reply straight away.

import { useActionState } from "react"; // Lets a form run a server action and remember its reply.
import { confirmTrainingTime } from "@/app/actions/training"; // The server action that saves the time.
import { Button, Field, FormMessage, TextArea } from "@/components/ui"; // The button, input box, reply message and larger text box.
import { initialFormState } from "@/lib/forms"; // The starting (empty) form reply.

// Shows the recorded time with a form to keep or change it.
export function TimeCheck({ completionId, offered, recorded }: { completionId: string; offered: number; recorded: number }) { // Takes the completion, the time offered, and the time recorded.
  const [state, action, pending] = useActionState(confirmTrainingTime, initialFormState); // The reply, the form's sender, and whether it is busy.
  if (state.message) return <p className="rounded-lg bg-emerald-50 px-3 py-2 text-sm text-emerald-900">{state.message}</p>; // Saved: says so.
  return ( // Otherwise shows:
    <form action={action} className="space-y-4">{/* the form: */}
      <input type="hidden" name="completion_id" value={completionId} />{/* the completion's id (hidden), */}
      <p className="text-sm text-zinc-700">{/* what was recorded: */}
        {recorded > 0 ? `The app recorded ${recorded} min on this module.` : "The app did not record any time on this module (for example you started it before times were recorded), so its guide time is shown."}{" "}
        If you spent longer or shorter, for example reading part of it offline, change the minutes and say why. Please check it today: if you do nothing, this time is used at the end of the day.
      </p>{/* End of the explanation. */}
      <Field label="Minutes you spent" name="minutes" type="number" min={1} max={480} required defaultValue={offered} />{/* the minutes, */}
      <TextArea label="Why it is different (only if you changed it)" name="reason" rows={2} maxLength={300} hint="For example: I read the lessons offline first, or the page lost its connection." />{/* the reason, */}
      <FormMessage state={state} />{/* the reply, */}
      <Button type="submit" disabled={pending}>{pending ? "Saving…" : "Save my time"}</Button>{/* and the button. */}
    </form> // End of the form.
  ); // End of what's shown.
} // End of TimeCheck.
