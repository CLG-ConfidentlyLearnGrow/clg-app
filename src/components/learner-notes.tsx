// Summary: shows a list of learner notes (Carla, 30 Dec 2026), each with who
// can see it, when it was written, and a Remove button for people who may
// remove it. The database already decides which notes the viewer can read.
//
import { removeLearnerNote } from "@/app/actions/tutoring-enquiries"; // The server action that removes a note.
import { BusyButton } from "@/components/busy-button"; // A button that shows it is busy while it sends.
import { Empty } from "@/components/ui"; // The "nothing here" line.
import { shortDate } from "@/lib/scheduling"; // Shows a date in a short, friendly way.
import { NOTE_AUDIENCE_NAMES, type LearnerNote } from "@/lib/tutoring-enquiries"; // Who can see a note in words, and the note's shape.

// The list. canRemove says, for each note, whether the viewer may remove it;
// back is the page to refresh afterwards.
export function LearnerNotes({ notes, canRemove, back }: { notes: LearnerNote[]; canRemove: (n: LearnerNote) => boolean; back: string }) {
  if (notes.length === 0) return <Empty>No notes yet.</Empty>; // None: says so.
  return ( // Shows:
    <ul className="space-y-3 text-sm">{/* a list: */}
      {notes.map((n) => ( // for each note:
        <li key={n.id} className="rounded-lg border border-zinc-200 p-3">{/* a box: */}
          <p className="text-xs text-zinc-500">{shortDate(n.written_at)} · {NOTE_AUDIENCE_NAMES[n.seen_by]}</p>{/* when, and who can see it, */}
          <p className="mt-1 whitespace-pre-line">{n.body}</p>{/* the note (keeping line breaks), */}
          {canRemove(n) && ( // if the viewer may remove it:
            <form action={removeLearnerNote} className="mt-1">{/* a small form: */}
              <input type="hidden" name="id" value={n.id} />{/* the note (hidden), */}
              <input type="hidden" name="back" value={back} />{/* the page to refresh (hidden), */}
              <BusyButton type="submit" className="text-xs text-zinc-500 underline hover:text-red-700">Remove</BusyButton>{/* and a "Remove" button. */}
            </form> // End of the form.
          )}{/* End of the remove part. */}
        </li> // End of the note.
      ))}{/* End of the notes. */}
    </ul> // End of the list.
  ); // End of what's shown.
} // End of LearnerNotes.
