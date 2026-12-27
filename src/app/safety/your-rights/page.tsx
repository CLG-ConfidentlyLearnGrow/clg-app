// Summary: the "Your rights at CLG" page (Carla's notes, 21 Dec 2026; the
// Child Safe Policy, section 8, promises each student a short,
// age-appropriate explanation of their rights, what a tutor should and
// should not do, and how to ask for help). It shows two versions from
// src/lib/child-rights.ts: one for children under 16, to read with a parent
// or carer, and one for students 16 and over. Students see their own
// version first; everyone else sees the younger version first. Anyone signed
// in can open it, and nothing personal is shown.
//
import Link from "next/link"; // Next.js link tag (moves between pages without reloading).
import { RightsPictureIcon } from "@/components/rights-picture"; // The simple pictures beside each part.
import { Card, Page } from "@/components/ui"; // The card and page frame.
import { requireViewer } from "@/lib/auth"; // Makes sure someone is signed in.
import { RIGHTS_VERSIONS, type RightsVersion } from "@/lib/child-rights"; // The two versions' words.

// Shows one version as a card: its title, who it is for, and each part with its picture.
function Version({ v }: { v: RightsVersion }) { // Takes the version.
  const big = v.key === "younger"; // The younger version uses bigger words.
  return ( // Shows:
    <Card title={v.ages}>{/* a card headed with who it is for: */}
      <section id={v.key} aria-label={v.ages} className="space-y-5">{/* the version (its id lets a link jump straight to it): */}
        <p className={big ? "text-lg font-medium" : "text-base"}>{v.intro}</p>{/* its first line, */}
        {v.parts.map((part) => ( // for each part:
          <div key={part.heading} className="flex items-start gap-4">{/* a row: */}
            <RightsPictureIcon name={part.picture} tone={part.picture === "stop" || part.picture === "phone" ? "red" : "teal"} />{/* its picture (red for "never" and "call"), */}
            <div>{/* and its words: */}
              <h3 className={big ? "text-lg font-semibold" : "text-base font-semibold"}>{part.heading}</h3>{/* the heading, */}
              <ul className={`mt-1 list-disc space-y-1 pl-5 ${big ? "text-base" : "text-sm"}`}>{/* the points: */}
                {part.points.map((p) => <li key={p}>{p}</li>)}{/* one per line. */}
              </ul>{/* End of the points. */}
            </div>{/* End of the words. */}
          </div> // End of the row.
        ))}{/* End of the parts. */}
      </section>{/* End of the version. */}
    </Card> // End of the card.
  ); // End of what is shown.
} // End of Version.

// Shows the page.
export default async function YourRightsPage() { // No inputs.
  const viewer = await requireViewer(); // Makes sure someone is signed in, and gets who they are.
  const learner = viewer.roles.includes("student") && !viewer.roles.includes("parent"); // True for a student with their own login (16 or over) who is not also a parent.
  const ordered = learner ? [...RIGHTS_VERSIONS].reverse() : RIGHTS_VERSIONS; // Their own version first.
  return ( // Shows:
    <Page title="Your rights at CLG" intro="What every child and young person at CLG can expect, and how to get help.">{/* the page: */}
      <p className="text-sm">{/* quick links: */}
        <Link href="/safety/worried" className="font-medium text-red-800 underline underline-offset-4">Help, I am worried</Link>{/* to the worried page, */}
        {" · "}{/* a separator, */}
        {ordered.map((v, i) => ( // to each version:
          <span key={v.key}>{i > 0 && " · "}<a href={`#${v.key}`} className="font-medium text-teal-800 underline underline-offset-4">{v.key === "younger" ? "Under 16" : "16 and over"}</a></span> // a jump link.
        ))}{/* End of the jump links. */}
      </p>{/* End of the quick links. */}
      {ordered.map((v) => <Version key={v.key} v={v} />)}{/* Each version, in order. */}
    </Page> // End of the page.
  ); // End of what is shown.
} // End of YourRightsPage.
