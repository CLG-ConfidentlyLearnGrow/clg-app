// Summary: the owner's view-only preview of the Family and Student
// dashboards (Carla, 27 Dec 2026: "I still want visibility of these types
// of profiles even though I don't have them"). The owner no longer has a
// Family or Student profile, so this page shows the real Overview layout
// filled with made-up example information from src/lib/profile-preview.ts.
//
// Privacy: no real family's or student's details are read or shown, and
// nothing is written to the database, so the example family never counts
// as a real person anywhere (lists, billing, matching, reports or emails).
// Everything inside the preview is switched off ("inert"), so nothing can
// be tapped, ticked or changed. Owner only, with two-step sign-in.
// "?as=parent" (the default) shows the Family dashboard, "?as=student" the
// Student dashboard.
//
import Link from "next/link"; // Links between pages without a full reload.
import { DashboardFrame } from "@/components/dashboard-frame"; // The admin dashboard tabs and side menu around the page.
import { Card, TextLink } from "@/components/ui"; // Shared page parts: a card and a text link.
import { requireAdminLevel } from "@/lib/auth"; // Makes sure the person is the owner.
import { ROLE_THEME } from "@/lib/role-theme"; // Each dashboard's colours.
import { BillingSummary, ParentOverviewView, StudentOverviewView } from "@/app/home/family-overview"; // The same Overview parts families and students see.
import { exampleDueDates, exampleParentOverview, exampleStudentOverview, PREVIEW_MENUS } from "@/lib/profile-preview"; // The made-up example information.

// The two dashboards that can be previewed, with their names.
const KINDS = [ // Each one:
  { as: "parent", label: "Family dashboard", guide: "parent" }, // the Family dashboard (its role id is still "parent"),
  { as: "student", label: "Student dashboard", guide: "student" }, // and the Student dashboard.
] as const; // End of the list.

// Shows the preview page (owner only).
export default async function PreviewPage({ searchParams }: PageProps<"/preview">) { // The page itself (reads the address's settings).
  const viewer = await requireAdminLevel(["owner"]); // Must be the owner, with two-step sign-in.
  const params = await searchParams; // The address's settings.
  const kind = KINDS.find((k) => k.as === params.as) ?? KINDS[0]; // The dashboard asked for (the Family dashboard if none).
  const theme = ROLE_THEME[kind.as]; // That dashboard's colours.

  return ( // Shows:
    <DashboardFrame role="admin" roles={viewer.roles} current="preview">{/* the admin dashboard frame, with Profile previews open, */}
      <div className="space-y-6">{/* the parts, with space between: */}
        <div className="rounded-2xl border border-amber-300 bg-amber-50 p-4 text-sm text-amber-950" role="note">{/* an amber note: */}
          <p className="font-medium">Example only</p>{/* its heading, */}
          <p className="mt-1">This shows what a family or a student sees when they open the app, filled with made-up example information. Nothing here is a real person, nothing is saved, and nothing can be tapped or changed.</p>{/* and what this page is. */}
        </div>{/* End of the note. */}
        <nav aria-label="Choose a dashboard to preview" className="flex flex-wrap gap-2">{/* the two choices: */}
          {KINDS.map((k) => ( // for each dashboard:
            <Link key={k.as} href={`/preview?as=${k.as}`} aria-current={k.as === kind.as ? "page" : undefined} // a link to its preview (marked when open),
              className={`rounded-full border px-4 py-1.5 text-sm font-medium ${k.as === kind.as ? "border-zinc-800 bg-zinc-800 text-white" : "border-zinc-300 bg-white text-zinc-800 hover:bg-zinc-50"}`}>{/* filled when open, outlined otherwise, */}
              {k.label}{/* with its name. */}
            </Link> // End of the link.
          ))}{/* End of the choices. */}
        </nav>{/* End of the choices. */}
        <div className="grid gap-6 lg:grid-cols-[16rem_1fr]">{/* the menu beside the Overview on wider screens: */}
          <Card title="Side menu" description={`What is in the ${kind.label}'s side menu.`}>{/* the side menu in words: */}
            <ul className="space-y-2 text-sm">{/* a list: */}
              {PREVIEW_MENUS[kind.as].map((m) => ( // for each menu item:
                <li key={m.label}><span className="font-medium">{m.label}</span><span className="block text-zinc-600">{m.what}</span></li> // its name and what it is for.
              ))}{/* End of the items. */}
            </ul>{/* End of the list. */}
            <p className="mt-4 text-sm"><TextLink href={`/guide?as=admin&g=${kind.guide}`}>Read the {kind.label === "Family dashboard" ? "Family" : "Student"} App guide</TextLink></p>{/* A link to that dashboard's App guide, for every step. */}
          </Card>{/* End of the menu card. */}
          <section aria-label={`${kind.label} Overview, example only`} className={`rounded-2xl border-t-4 ${theme.accentTopBorder} bg-zinc-50 p-4`}>{/* the Overview, edged in that dashboard's colour: */}
            <p className={`mb-4 text-sm font-semibold ${theme.strongText}`}>{kind.label}: Overview</p>{/* its name, */}
            <div inert className="space-y-6">{/* everything inside switched off, so nothing can be tapped or changed: */}
              {kind.as === "parent" ? ( // The Family dashboard:
                <ParentOverviewView data={{ ...exampleParentOverview(), billing: <BillingSummary dueDates={exampleDueDates()} setUp={0} /> }} /> // the example family, as a parent who pays,
              ) : ( // The Student dashboard:
                <StudentOverviewView canTick={false} data={{ ...exampleStudentOverview(), billing: null }} /> // the example student (her parent pays, so no Billing).
              )}{/* End of the Overview. */}
            </div>{/* End of the switched-off part. */}
          </section>{/* End of the Overview. */}
        </div>{/* End of the menu and Overview. */}
      </div>{/* End of the parts. */}
    </DashboardFrame> // End of the frame.
  ); // End of what is shown.
} // End of PreviewPage.
