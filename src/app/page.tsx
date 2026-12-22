// Summary: the app's front page, with the three ways in (register tutoring
// interest, create a profile, apply for a job; Carla 12 Dec 2026) and sign in.
//
import Image from "next/image"; // Shows images at the right size.
import Link from "next/link"; // Links between pages without a full reload.
import { TextLink } from "@/components/ui"; // The link style.

// Shows the front page.
export default function Home() {
  return ( // Shows:
    <main className="mx-auto flex w-full max-w-3xl flex-col items-center px-4 py-12 text-center sm:py-20">{/* a centred column: */}
      <Image // the logo:
        src="/brand/clg-logo-book.png" // its file,
        alt="CLG Tutoring" // its description for screen readers,
        width={453} // its width,
        height={256} // its height,
        priority // loaded first,
        className="h-auto w-72 sm:w-96" // sized for phones and bigger screens.
      />{/* (end of the logo) */}
      <p className="mt-4 text-lg text-zinc-600">Confidently Learn &amp; Grow</p>{/* The tagline, */}
      <p className="mt-6 max-w-xl text-zinc-700">{/* a short line: */}
        Tutoring, homework and learning support, all in one place for students, families and tutors.{/* about what CLG offers. */}
      </p>{/* End of the line. */}
      <div className="mt-8 grid w-full max-w-xl gap-3 sm:grid-cols-3">{/* The three ways in (Carla, 12 Dec 2026), side by side on wider screens: */}
        <Link // a link:
          href="/interest" // to register tutoring interest (no account needed),
          className="rounded-2xl bg-teal-700 px-4 py-4 text-sm font-medium text-white shadow-sm transition hover:bg-teal-800" // styled as a filled tile.
        >{/* (end of its settings) */}
          Register tutoring interest{/* its words, */}
          <span className="mt-1 block text-xs font-normal text-teal-50">Short form, no account needed</span>{/* and a small line under them. */}
        </Link>{/* End of the link. */}
        <Link // A link:
          href="/signup" // to create a profile,
          className="rounded-2xl border border-teal-700 bg-white px-4 py-4 text-sm font-medium text-teal-800 transition hover:bg-teal-50" // styled as an outlined tile.
        >{/* (end of its settings) */}
          Create a profile{/* its words, */}
          <span className="mt-1 block text-xs font-normal text-zinc-600">For families and learners 16 or over</span>{/* and a small line under them. */}
        </Link>{/* End of the link. */}
        <Link // A link:
          href="/jobs" // to apply for a job,
          className="rounded-2xl border border-teal-700 bg-white px-4 py-4 text-sm font-medium text-teal-800 transition hover:bg-teal-50" // styled as an outlined tile.
        >{/* (end of its settings) */}
          Apply for a job{/* its words, */}
          <span className="mt-1 block text-xs font-normal text-zinc-600">Tutor with CLG</span>{/* and a small line under them. */}
        </Link>{/* End of the link. */}
      </div>{/* End of the three ways in. */}
      <p className="mt-8 text-sm text-zinc-600">Already have a profile?</p>{/* A line for people who already use CLG, */}
      <Link // and a link:
        href="/login" // to sign in,
        className="mt-2 rounded-full bg-zinc-800 px-6 py-3 text-sm font-medium text-white shadow-sm transition hover:bg-zinc-900" // styled as a dark filled button.
      >{/* (end of its settings) */}
        Sign in{/* "Sign in". */}
      </Link>{/* End of the link. */}
      <p className="mt-3 text-sm">{/* A small line: */}
        <TextLink href="/install">Add CLG to your home screen</TextLink>{/* with a link to install the app. */}
      </p>{/* End of the line. */}
    </main> // End of the column.
  ); // End of what's shown.
} // End of Home.
