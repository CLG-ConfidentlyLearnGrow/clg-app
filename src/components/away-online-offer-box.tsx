// Summary: the "Your tutor is away: online instead?" box on Sessions >
// Overview for families (Carla, 30 Dec 2026). When a tutor takes time off
// but is still tutoring online, each in-person session on those days whose
// time fits is listed here. The family first chooses whether to have it
// online with the same tutor. Only if they say no do they see the second
// step: accept the cancellation (no charge), with a space to ask for a
// different time. Not answered by the answer-by time (24 hr before the
// session), the session is cancelled with no charge.
//
"use client"; // Marks this file as code that runs in the browser (the "No" step opens in place).

import { useState } from "react"; // React's remembered value (which sessions have "No" open).
import { answerAwayOnlineOffer } from "@/app/actions/scheduling"; // The server action that saves the answer.
import { ActionForm } from "@/components/action-form"; // The form that sends to a server action and shows its reply.
import { FreeTimePicker } from "@/components/free-time-picker"; // Picks up to three of the tutor's free times.
import { Card, Field } from "@/components/ui"; // The card and the text box.
import { placeLabel, sessionWhen } from "@/lib/scheduling"; // A place and a session's time in words.

// One question, as the database gives it.
export type AwayOnlineOffer = { session_id: string; student_name: string; subject: string; starts_at: string; ends_at: string; delivery: string; tutor_name: string | null; answer_by: string }; // the session, student, subject, times, place, tutor and the answer-by time.

// Shows the box (nothing when there are no questions).
export function AwayOnlineOfferBox({ rows }: { rows: AwayOnlineOffer[] }) { // Takes the questions.
  const [saidNo, setSaidNo] = useState<string[]>([]); // The sessions the family has said "No" to (their second step is open).
  if (rows.length === 0) return null; // None: shows nothing.
  return ( // Shows:
    <Card title="Your tutor is away: online instead?" description="Your tutor has time off but can still tutor online at the same time. Please choose for each session.">{/* a card: */}
      <ul className="space-y-6">{/* the list: */}
        {rows.map((r) => ( // for each session:
          <li key={r.session_id} className="rounded-xl border border-amber-200 bg-amber-50 p-4 text-sm">{/* an amber box: */}
            <p className="font-semibold">{r.student_name}: {r.subject}, {sessionWhen(r.starts_at)}</p>{/* which session, */}
            <p className="mt-1">{/* what is happening: */}
              This session is booked {placeLabel(r.delivery, null).toLowerCase()} with {r.tutor_name ?? "your tutor"}, who is away that day but can tutor
              online at the same time. Please answer by {sessionWhen(r.answer_by)}. If we do not hear from you by then, the session is cancelled with no charge.{/* why, and the deadline. */}
            </p>{/* End of the explanation. */}
            {!saidNo.includes(r.session_id) ? ( // Step 1: online or not?
              <div className="mt-3 grid gap-4 sm:grid-cols-2">{/* the two answers side by side: */}
                <ActionForm action={answerAwayOnlineOffer} submitLabel="Yes, online with the same tutor">{/* yes: */}
                  <input type="hidden" name="session" value={r.session_id} />{/* (which session) */}
                  <input type="hidden" name="choice" value="online" />{/* (online) */}
                  <p className="text-xs text-neutral-600">Same day, time and tutor, on Teams. The link shows on the session.</p>{/* what happens. */}
                </ActionForm>{/* End of yes. */}
                <div className="space-y-2">{/* no: */}
                  <button type="button" onClick={() => setSaidNo([...saidNo, r.session_id])} className="rounded-lg border border-zinc-300 bg-white px-4 py-2.5 text-sm font-medium">{/* a button that opens step 2: */}
                    No, not online{/* its words. */}
                  </button>{/* End of the button. */}
                </div>{/* End of no. */}
              </div> // End of step 1.
            ) : ( // Step 2 (after "No"): accept the cancellation, and maybe ask for a different time.
              <div className="mt-3 space-y-2">{/* the second step: */}
                <ActionForm action={answerAwayOnlineOffer} submitLabel="Cancel this session">{/* the cancel form: */}
                  <input type="hidden" name="session" value={r.session_id} />{/* (which session) */}
                  <input type="hidden" name="choice" value="cancel" />{/* (cancel) */}
                  <p className="text-xs text-neutral-600">The session is cancelled with no charge.</p>{/* what happens, */}
                  <p className="text-sm font-medium text-zinc-800">Would you like a different time instead? (optional)</p>{/* the question, */}
                  <FreeTimePicker source={{ kind: "session", session: r.session_id, use: "same_tutor" }} />{/* up to three of the tutor's free times (Carla, 30 Dec 2026), */}
                  <Field label="Or write the days and times that suit (optional)" name="note" maxLength={1000} placeholder="For example: Tuesday after 4pm that week" hint="CLG will contact you to arrange it." />{/* the different time box. */}
                </ActionForm>{/* End of the cancel form. */}
                <button type="button" onClick={() => setSaidNo(saidNo.filter((id) => id !== r.session_id))} className="text-xs text-brand underline">{/* a button to go back: */}
                  Go back{/* its words. */}
                </button>{/* End of the button. */}
              </div> // End of step 2.
            )}{/* End of the steps. */}
          </li> // End of the box.
        ))}{/* End of the loop. */}
      </ul>{/* End of the list. */}
    </Card> // End of the card.
  ); // End of what's shown.
} // End of AwayOnlineOfferBox.
