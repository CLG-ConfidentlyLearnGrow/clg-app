// Summary: the "Pick from your tutor's free times" part of a family's
// request for a different time (Carla, 30 Dec 2026: "when a family requests
// a different time, they can choose from the tutors availability - if they
// are wanting to reschedule in-person then the tutor availability will need
// to show if it is online only or in-person availability").
//
// The family chooses online or in person, then up to three of the tutor's
// free times. Each time says whether it is "online or in person", "online
// only" or "in person only"; times that do not fit the place chosen are
// shown but cannot be picked. Only free times are shown, never why a tutor
// is busy. The picked times travel in hidden form values ("wanted_times"
// and "wanted_minutes") with the form they sit in. Picking a time is still
// a request: the tutor or CLG offers a time and the family approves it.
//
"use client"; // Marks this file as code that runs in the browser (it loads the times and remembers the picks).

import { useEffect, useState, useTransition } from "react"; // React tools: run a step after showing, remember values, and load in the background.
import { requestFreeTimes, sessionFreeTimes, type FreeTime } from "@/app/actions/scheduling-extra"; // The server actions that give the tutor's free times.
import { Select } from "@/components/ui"; // The shared drop-down.
import { sessionWhen } from "@/lib/scheduling"; // A time in words, e.g. "Thu 20 Nov, 4:00pm".

// Where the times come from: a new request (student and subject), or a cancelled session.
type Source = // One of:
  | { kind: "request"; student: string; subject: string; lastDay: string | null } // a new request: the student, subject and last day (if any),
  | { kind: "session"; session: string; use: "same_tutor" | "new_tutor" }; // or a cancelled session, with the same tutor or the new one.

type Place = "online" | "in_person"; // Online or in person.

// The words beside each time: which places it can be.
function placesText(t: FreeTime): string { // Takes one free time.
  if (t.online && t.in_person) return "online or in person"; // Both.
  return t.online ? "online only" : "in person only"; // Only one.
} // End of placesText.

// Shows the picker.
export function FreeTimePicker({ source, defaultPlace = "in_person" }: { source: Source; defaultPlace?: Place }) { // Takes where the times come from, and the place to start with.
  const [place, setPlace] = useState<Place>(defaultPlace); // Online or in person.
  const [length, setLength] = useState(60); // The session length for a new request (1 hr to start).
  const [times, setTimes] = useState<FreeTime[] | null>(null); // The free times (none until loaded).
  const [minutes, setMinutes] = useState(60); // The length the times were found for.
  const [picks, setPicks] = useState<string[]>(["", "", ""]); // The three picks (blank when not picked).
  const [loading, startLoading] = useTransition(); // Whether the times are loading.
  const key = source.kind === "request" ? `${source.student}|${source.subject}|${source.lastDay ?? ""}|${length}` : `${source.session}|${source.use}`; // What the times depend on (they reload when it changes).

  useEffect(() => { // After showing, and whenever what the times depend on changes:
    startLoading(async () => { // in the background:
      if (source.kind === "request") { // for a new request:
        const found = source.subject ? await requestFreeTimes(source.student, source.subject, length, source.lastDay) : []; // the current tutor's free times (none without a subject),
        setTimes(found); // keeps them,
        setMinutes(length); // with the length chosen.
      } else { // for a cancelled session:
        const found = await sessionFreeTimes(source.session, source.use); // the tutor's free times and the session's length,
        setTimes(found.times); // keeps the times,
        setMinutes(found.minutes); // and the length.
      } // End of the two kinds.
      setPicks(["", "", ""]); // Clears the picks (the list changed).
    }); // End of the background step.
    // The key holds every value the step uses, so it is the only thing to watch.
  }, [key]); // eslint-disable-line react-hooks/exhaustive-deps

  const fits = (t: FreeTime) => (place === "online" ? t.online : t.in_person); // Whether a time can be in the place chosen.
  const byTime = new Map((times ?? []).map((t) => [t.starts_at, t])); // The times, found by their start.
  const chosen = picks.filter((p) => p && byTime.has(p) && fits(byTime.get(p) as FreeTime)); // The picks that still fit.
  const wanted = JSON.stringify(chosen.map((p) => ({ starts_at: p, place }))); // The picks to send (with the place).

  const changePlace = (next: Place) => { // When the place changes:
    setPlace(next); // keeps it,
    setPicks(picks.map((p) => (p && byTime.get(p) && (next === "online" ? byTime.get(p)?.online : byTime.get(p)?.in_person) ? p : ""))); // and clears picks that no longer fit.
  }; // End of changePlace.

  return ( // Shows:
    <fieldset className="space-y-3 rounded-xl border border-zinc-200 bg-white p-3">{/* a bordered group: */}
      <legend className="px-1 text-sm font-medium text-zinc-800">Pick from your tutor&apos;s free times (optional)</legend>{/* the heading, */}
      <input type="hidden" name="wanted_times" value={chosen.length > 0 ? wanted : ""} />{/* the picks (hidden), */}
      <input type="hidden" name="wanted_minutes" value={minutes} />{/* and the length (hidden). */}
      <div className="flex flex-wrap gap-4 text-sm">{/* the place choice: */}
        <label className="flex items-center gap-2">{/* in person: */}
          <input type="radio" checked={place === "in_person"} onChange={() => changePlace("in_person")} />{/* its button, */}
          In person{/* its words. */}
        </label>{/* End of in person. */}
        <label className="flex items-center gap-2">{/* online: */}
          <input type="radio" checked={place === "online"} onChange={() => changePlace("online")} />{/* its button, */}
          Online{/* its words. */}
        </label>{/* End of online. */}
      </div>{/* End of the place choice. */}
      {source.kind === "request" && ( // For a new request, the length:
        <Select label="Length" value={length} onChange={(e) => setLength(Number(e.target.value))}>{/* the length drop-down: */}
          {[60, 90, 120].map((m) => ( // 1, 1.5 and 2 hr:
            <option key={m} value={m}>{/* an option: */}
              {m === 60 ? "1 hr" : `${m / 60} hr`}{/* its length in hours. */}
            </option> // End of the option.
          ))}{/* End of the lengths. */}
        </Select> // End of the length.
      )}{/* End of this part. */}
      {(loading || times === null) && <p className="text-xs text-zinc-600">Finding your tutor&apos;s free times…</p>}{/* While the times load. */}
      {!loading && times !== null && times.length === 0 && ( // No free times:
        <p className="text-xs text-zinc-600">Your tutor has no free times showing in the next 4 weeks. Please write the days and times that suit instead.</p> // says what to do.
      )}{/* End of this part. */}
      {!loading && times !== null && times.length > 0 && ( // Free times to pick from:
        <>{/* (a group) */}
          <p className="text-xs text-zinc-600">{/* a help line: */}
            {place === "in_person" // which times can be picked:
              ? "Times marked online only cannot be picked for in person. Choose Online above to pick them." // in person,
              : "Times marked in person only cannot be picked for online. Choose In person above to pick them."}{" "}{/* or online, */}
            Your tutor or CLG will offer one of these times (or another) for you to approve.{/* and what happens next. */}
          </p>{/* End of the help line. */}
          {[0, 1, 2].map((n) => ( // three picks:
            <Select // one drop-down:
              key={n} // (its number)
              label={n === 0 ? "First choice" : n === 1 ? "Second choice (optional)" : "Third choice (optional)"} // its words,
              value={picks[n]} // the pick,
              onChange={(e) => setPicks(picks.map((p, i) => (i === n ? e.target.value : p)))} // keeps a new pick.
            >{/* The choices: */}
              <option value="">No time picked</option>{/* none, */}
              {times.map((t) => ( // each free time:
                <option key={t.starts_at} value={t.starts_at} disabled={!fits(t) || (picks.includes(t.starts_at) && picks[n] !== t.starts_at)}>{/* a choice (greyed out if it does not fit the place, or is already picked): */}
                  {sessionWhen(t.starts_at)} ({placesText(t)}){/* e.g. "Thu 20 Nov, 4:00pm (online only)". */}
                </option> // End of the choice.
              ))}{/* End of the times. */}
            </Select> // End of the drop-down.
          ))}{/* End of the picks. */}
        </> // End of the group.
      )}{/* End of this part. */}
    </fieldset> // End of the group.
  ); // End of what is shown.
} // End of FreeTimePicker.
