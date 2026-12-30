// Summary: records the time a person really spends on a training module
// (Carla, 29 Dec 2026). Once a minute, while the page is on screen and the
// person has done something in the last 5 minutes (moved the mouse,
// scrolled, typed, tapped, or has a lesson video playing), it adds a minute.
// When they leave the page or do nothing, the time pauses. It records only
// the minutes, nothing about what they click or type.
//
"use client"; // Runs in the browser, so it can notice when the person is active.

import { useEffect, useRef, useState } from "react"; // Runs code after showing, keeps values between minutes, and remembers the minutes shown.
import { recordTrainingTime } from "@/app/actions/training"; // The server action that adds a minute.

const MINUTE = 60_000; // One minute, in thousandths of a second.
const IDLE = 5 * MINUTE; // Doing nothing for 5 minutes counts as away.

// Shows the minutes recorded so far, and adds a minute each active minute.
export function TimeRecorder({ moduleId, startMinutes }: { moduleId: string; startMinutes: number }) { // Takes the module and the minutes recorded before this visit.
  const [minutes, setMinutes] = useState(startMinutes); // The minutes shown.
  const lastActive = useRef(0); // When the person last did something (set once the page is on screen).
  useEffect(() => { // Once the page is on screen:
    lastActive.current = Date.now(); // Opening the page counts as being active.
    const active = () => { lastActive.current = Date.now(); }; // Notes the time of anything they do.
    const events = ["mousemove", "keydown", "scroll", "touchstart", "click"] as const; // The things that count as being active.
    events.forEach((e) => window.addEventListener(e, active, { passive: true })); // Listens for each one.
    const timer = window.setInterval(async () => { // Every minute:
      const videoPlaying = Array.from(document.querySelectorAll("video")).some((v) => !v.paused && !v.ended); // Whether a lesson video is playing.
      const onScreen = document.visibilityState === "visible"; // Whether the page is on screen (not another tab or minimised).
      if (!onScreen || (!videoPlaying && Date.now() - lastActive.current > IDLE)) return; // Away or doing nothing: the time pauses.
      const now = await recordTrainingTime(moduleId); // Adds the minute.
      if (now !== null) setMinutes(now); // Shows the new total.
    }, MINUTE); // (once a minute)
    return () => { // When the page closes:
      window.clearInterval(timer); // Stops the minutes.
      events.forEach((e) => window.removeEventListener(e, active)); // Stops listening.
    }; // End of the clean-up.
  }, [moduleId]); // (runs again only for another module)
  return ( // Shows:
    <p className="text-sm text-zinc-600">{/* a short line: */}
      Time recorded so far: <span className="font-medium text-zinc-900">{minutes} min</span>. It pauses when you leave this page or do nothing for 5 minutes, and adds up over several visits. You are paid for this time once you finish.{/* the minutes and how it works. */}
    </p> // End of the line.
  ); // End of what's shown.
} // End of TimeRecorder.
