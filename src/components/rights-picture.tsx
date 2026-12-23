// Summary: the simple pictures used on the "Help, I am worried" and "Your
// rights" pages (Carla's notes, 21 Dec 2026: simple words and pictures for
// younger children). Each is a plain line drawing in one colour, drawn in
// the page itself (no image files to load), and hidden from screen readers
// because the words beside it say the same thing.
//
import type { RightsPicture } from "@/lib/child-rights"; // The names of the pictures.

// The lines of each picture, drawn on a 24 by 24 grid.
const PATHS: Record<RightsPicture, string> = { // Each picture's lines:
  shield: "M12 3l7 3v5c0 4.5-3 8.3-7 10-4-1.7-7-5.5-7-10V6l7-3z M9 12l2 2 4-4", // a shield with a tick (safe),
  speech: "M4 5h16v10H9l-5 4V5z", // a speech bubble (being heard),
  heart: "M12 20s-7-4.4-7-10a4 4 0 017-2.6A4 4 0 0119 10c0 5.6-7 10-7 10z", // a heart (kindness),
  lock: "M7 11V8a5 5 0 0110 0v3 M5 11h14v9H5z", // a padlock (privacy),
  book: "M4 5h7v14H4z M13 5h7v14h-7z", // an open book (learning),
  stop: "M12 3a9 9 0 100 18 9 9 0 000-18z M6 6l12 12", // a circle with a line through it (never),
  phone: "M6 3h4l2 5-3 2a11 11 0 005 5l2-3 5 2v4a2 2 0 01-2 2A17 17 0 014 5a2 2 0 012-2z", // a phone (call someone),
  people: "M8 11a3 3 0 100-6 3 3 0 000 6z M16 11a3 3 0 100-6 3 3 0 000 6z M2 20c0-3 3-5 6-5s6 2 6 5 M12 20c0-3 2-5 4-5 3 0 6 2 6 5", // two people (tell someone you trust).
}; // End of the pictures.

// Shows one picture in a soft round badge.
export function RightsPictureIcon({ name, tone = "teal" }: { name: RightsPicture; tone?: "teal" | "red" }) { // Takes which picture and its colour.
  const colours = tone === "red" ? "bg-red-50 text-red-700" : "bg-teal-50 text-teal-800"; // red for urgent parts, CLG's teal otherwise.
  return ( // Shows:
    <span aria-hidden="true" className={`inline-flex h-12 w-12 shrink-0 items-center justify-center rounded-full ${colours}`}>{/* a round badge, */}
      <svg viewBox="0 0 24 24" className="h-7 w-7" fill="none" stroke="currentColor" strokeWidth={1.8} strokeLinecap="round" strokeLinejoin="round">{/* holding the drawing: */}
        <path d={PATHS[name]} />{/* the picture's lines. */}
      </svg>{/* End of the drawing. */}
    </span> // End of the badge.
  ); // End of what is shown.
} // End of RightsPictureIcon.
