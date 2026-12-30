// Summary: makes the example profiles behave like real ones without
// changing anything (Carla, 30 Dec 2026). It wraps an example page and
// catches every tap inside it before it does anything:
// - a link to a real page goes to the matching example page instead (or,
//   where there is none, says so and stays put), so nothing real opens;
// - a button or form says "Example only: nothing was saved".
// The example pages never contain real save buttons anyway, so this is
// about making taps feel natural, not about keeping data safe.
//
"use client"; // Marks this file as code that runs in the browser.

import { useRouter } from "next/navigation"; // Moves to another page without a full reload.
import { useState, type MouseEvent, type ReactNode, type SyntheticEvent } from "react"; // React's tools: memory for what is on screen, and types.
import { exampleHref } from "@/lib/example-links"; // Turns a real address into its example page.

// Wraps an example page's contents. "role" is the example dashboard.
export function ExampleCatcher({ role, children }: { role: "parent" | "student" | "tutor"; children: ReactNode }) { // Takes the dashboard and the contents.
  const router = useRouter(); // The page mover.
  const [note, setNote] = useState<string | null>(null); // The message to show after a tap, if any.

  // Runs on every click inside, before the link or button itself reacts.
  function onClick(e: MouseEvent<HTMLDivElement>) { // Takes the click.
    const target = e.target as HTMLElement; // What was clicked.
    const link = target.closest("a"); // The link it is inside, if any.
    if (link) { // A link:
      const href = link.getAttribute("href") ?? ""; // where it would go,
      if (href.startsWith("#")) return; // a jump within the page is fine as it is,
      e.preventDefault(); // stops it opening the real page,
      const to = exampleHref(role, href); // the matching example page,
      if (to) { setNote(null); router.push(to); } // goes there if there is one,
      else setNote("Example only: that page is not part of the example profile."); // otherwise says so.
      return; // Done with the link.
    } // End of a link.
    const button = target.closest("button, input[type=submit], input[type=checkbox], input[type=radio]"); // A button or tick box it is inside, if any.
    if (button && !button.closest("details > summary")) { // A button (not a fold-out heading):
      e.preventDefault(); // stops it doing anything,
      setNote("Example only: nothing was saved."); // and says so.
    } // End of a button.
  } // End of onClick.

  // Stops any form being sent, just in case one is ever added.
  function onSubmit(e: SyntheticEvent) { // Takes the send.
    e.preventDefault(); // Stops it.
    setNote("Example only: nothing was saved."); // Says so.
  } // End of onSubmit.

  return ( // Shows:
    <div onClickCapture={onClick} onSubmitCapture={onSubmit}>{/* a wrapper that catches clicks and sends first: */}
      {note && ( // The message after a tap, if any:
        <p role="status" className="mb-4 rounded-xl border border-amber-300 bg-amber-50 px-4 py-2 text-sm text-amber-950">{note}</p> // an amber line screen readers announce.
      )}{/* End of the message. */}
      {children}{/* The example page's contents. */}
    </div> // End of the wrapper.
  ); // End of what is shown.
} // End of ExampleCatcher.
