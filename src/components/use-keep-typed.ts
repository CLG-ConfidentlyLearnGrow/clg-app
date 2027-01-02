// Summary: keeps what a person typed in a form when the server action
// refuses it. React's own form sending empties every box after each send,
// even when the action says something was wrong, so the person had to type
// everything again (test finding, 2 Jan 2027: a refused sign-up emptied every
// box). With this, a refusal keeps the boxes; anything else clears them, as
// before.
//
"use client"; // Runs in the browser, where the form is.

import { startTransition, useEffect, useRef, type FormEvent } from "react"; // Sending in the background, a step after each reply, holding the form, and the form event type.
import type { FormState } from "@/lib/forms"; // The shape of an action's reply.

// Gives the form a send step (onSubmit). Put it on the <form>, next to
// action={formAction} (which still works before the page's code has loaded).
export function useKeepTyped(state: FormState, formAction: (data: FormData) => void) {
  const ref = useRef<HTMLFormElement | null>(null); // Remembers the form last sent, so it can be cleared after a success.
  useEffect(() => { // After each reply:
    if (!state.error) ref.current?.reset(); // anything but a refusal clears the boxes, as before (a refusal keeps what was typed).
  }, [state]); // (runs whenever a new reply arrives)
  // Sends the form without the browser's own send, which would empty every box even when the action refuses.
  function onSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault(); // stops the browser's own send (and its automatic clearing),
    ref.current = event.currentTarget; // remembers this form, to clear it after a success,
    const data = new FormData(event.currentTarget, (event.nativeEvent as SubmitEvent).submitter); // reads what was typed and chosen, with the button pressed,
    startTransition(() => formAction(data)); // and sends it to the action in the background.
  } // End of onSubmit.
  return onSubmit; // The send step.
} // End of useKeepTyped.
