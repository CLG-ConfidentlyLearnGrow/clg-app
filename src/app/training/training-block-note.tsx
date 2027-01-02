// Summary: the note a new casual tutor sees about their 2-hour training block
// (Carla, 30 Dec 2026). When their first student is confirmed, the app books
// 2 hours in their available times before their first session, on the same
// day (straight before it whenever their times allow). Before they start, it
// shows them they must keep the whole 2 hours free: 30 minutes to prepare
// for their first student, and the rest for the compulsory training modules.
//
import { tightTime } from "@/lib/adelaide-day"; // Writes times as "3:01am" (no space), like the rest of the app.

// The block as read from the database (start and end times).
export type TrainingBlock = { starts_at: string; ends_at: string }; // the two times, as text

// Writes a time as "Monday 4 January, 2:00pm" in Adelaide time.
function dayAndTime(at: string) { // takes the time
  return tightTime(new Date(at).toLocaleString("en-AU", { timeZone: "Australia/Adelaide", weekday: "long", day: "numeric", month: "long", hour: "numeric", minute: "2-digit" })); // the day, date and time in Adelaide ("2:00pm")
} // end of dayAndTime

// Writes only the time, as "4:00pm", in Adelaide time.
function timeOnly(at: string) { // takes the time
  return tightTime(new Date(at).toLocaleString("en-AU", { timeZone: "Australia/Adelaide", hour: "numeric", minute: "2-digit" })); // the time in Adelaide ("4:00pm")
} // end of timeOnly

// Shows the note, or nothing when there is no block still to come or on now.
export function TrainingBlockNote({ block, now }: { block: TrainingBlock | null; now: number }) { // takes the block and the time now
  if (!block || Date.parse(block.ends_at) <= now) return null; // no block, or it has finished: nothing to show
  const started = Date.parse(block.starts_at) <= now; // whether the block is on now
  return ( // Shows:
    <div className="space-y-1 rounded-lg bg-amber-50 px-3 py-2 text-sm text-amber-900">{/* an amber box: */}
      <p className="font-semibold">{/* the heading line: */}
        {started ? `Your 2-hour training block is on now, until ${timeOnly(block.ends_at)} (Adelaide time).` : `Your 2-hour training block: ${dayAndTime(block.starts_at)} to ${timeOnly(block.ends_at)} (Adelaide time), before your first session that day.`}{/* on now, or when it is */}
      </p>{/* End of the heading line. */}
      <p>Before you start, please make sure you are free for the whole 2 hours. This includes 30 minutes to prepare for your first student. The rest is for the compulsory child safety, conduct and privacy modules. All of it is paid.</p>{/* what the 2 hours are for */}
      {!started && <p>These modules are due in this block, so they are not due before then. If they are not finished in time, your first session still goes ahead, but they must be done at least 24 hours before your next session, or CLG cancels that session. The rest of the starting course is due 4 weeks later, on your working days. If your first session moves, the block moves with it.</p>}{/* when training starts, before the block */}
    </div> // End of the box.
  ); // End of what is shown.
} // end of TrainingBlockNote
