// Summary: the example Family, Student and Tutor profiles (Carla, 30 Dec
// 2026: "Please make a mock family and student profile on my account. And
// please do the same for Emma's (also include a mock tutor account on
// Emma's as well)"). Addresses are /example/<dashboard>/<page>, for example
// /example/parent/children. Each one looks and clicks like the real
// dashboard, with its side menu, but every person, session, invoice and
// check in it is made up (src/lib/example-profiles.ts), nothing is read
// from or written to the database, and buttons save nothing.
//
// Who can open which example is decided in src/lib/example-access.ts: the
// owner (Family and Student), and Operations admins and the Deputy Child
// Safety Officer (Family, Student and Tutor). Anyone else is sent home. Opening an example gives no
// real role.
//
import { notFound, redirect } from "next/navigation"; // Shows "page not found", or sends the person to another page.
import { RoleTabs } from "@/components/role-tabs"; // The dashboard tabs across the top.
import { SectionShell, type Section } from "@/components/section-shell"; // The page frame with a side menu.
import { needsTwoStep, requireViewer } from "@/lib/auth"; // Whether two-step sign-in is still needed, and the signed-in person.
import { getExampleRoles, type ExampleRole } from "@/lib/example-access"; // Which examples this person may open.
import { EXAMPLE_CHILDREN } from "@/lib/example-profiles"; // The example children (for the Family menu).
import { ROLE_TABS } from "@/lib/roles"; // Each dashboard's name.
import { ExampleCatcher } from "../../example-catcher"; // Turns taps on real links and buttons into example ones.
import * as P from "../../example-pages"; // The example pages.

// Each example dashboard's side menu: the same items, in the same order, as
// the real menus in src/lib/dashboard-menu.ts (update both together).
function exampleMenu(role: ExampleRole): Section[] { // Takes the example dashboard.
  const base = `/example/${role}`; // The start of its addresses.
  const item = (id: string, label: string) => ({ id, label, href: id === "overview" ? base : `${base}/${id}` }); // One menu item, opening its example page.
  if (role === "parent") return [ // The Family menu:
    item("overview", "Overview"), item("children", "Your children"), // Overview and Your children,
    ...EXAMPLE_CHILDREN.map((c) => ({ id: `learning-${c.id}`, label: `${c.first}'s learning`, href: `${base}/learning?child=${c.id}` })), // one learning item per child,
    item("sessions", "Sessions"), item("calendar", "Weekly calendar"), item("add", "Add a child"), item("billing", "Billing"), item("guide", "App guide"), // and the rest.
  ]; // End of the Family menu.
  if (role === "student") return [ // The Student menu:
    item("overview", "Overview"), item("learning", "Your learning"), item("sessions", "Sessions"), item("calendar", "Weekly calendar"), item("guide", "App guide"), // (a student whose parent pays has no Billing)
  ]; // End of the Student menu.
  return [ // The Tutor menu (the tutor's own work pages; training, handbooks and the rest are the same as on every staff dashboard):
    item("overview", "Overview"), item("students", "Your students"), item("sessions", "Sessions"), item("calendar", "Weekly calendar"), item("teaching", "What you teach"), item("checks", "Child safety checks"), item("hours", "Hours and availability"), item("pay", "My Pay"), item("guide", "App guide"), // (the items)
  ]; // End of the Tutor menu.
} // End of exampleMenu.

// Shows one example page.
export default async function ExamplePage({ params, searchParams }: PageProps<"/example/[role]/[[...page]]">) { // The page itself (reads the address).
  const viewer = await requireViewer(); // Makes sure someone is signed in.
  if (needsTwoStep(viewer)) redirect("/mfa"); // Staff without two-step sign-in this time set it up first.
  const { role: asked, page: parts } = await params; // The dashboard and page in the address.
  const allowed = await getExampleRoles(); // The examples this person may open.
  const role = allowed.find((r) => r === asked); // The asked-for dashboard, if they may open it.
  if (!role) redirect("/home"); // Not one of theirs: back to their own Home.
  const page = parts?.[0] ?? "overview"; // The page asked for (the Overview if none).
  const child = (await searchParams).child; // The child asked for on a Family learning page, if any.
  const childId = typeof child === "string" ? child : EXAMPLE_CHILDREN[0].id; // That child (the first if none).

  // The pages each example dashboard has, and what each one shows.
  const pages: Record<ExampleRole, Record<string, () => React.ReactNode>> = { // dashboard -> page -> contents:
    parent: { overview: P.ParentHome, children: P.ParentChildren, learning: () => <P.ParentLearning child={childId} />, sessions: () => <P.Sessions role="parent" />, calendar: () => <P.Calendar role="parent" />, add: P.ParentAdd, billing: P.ParentBilling, guide: () => <P.Guide role="parent" /> }, // Family pages,
    student: { overview: P.StudentHome, learning: P.StudentLearning, sessions: () => <P.Sessions role="student" />, calendar: () => <P.Calendar role="student" />, guide: () => <P.Guide role="student" /> }, // Student pages,
    tutor: { overview: P.TutorHome, students: P.TutorStudents, sessions: () => <P.Sessions role="tutor" />, calendar: () => <P.Calendar role="tutor" />, teaching: P.TutorTeaching, checks: P.TutorChecks, hours: P.TutorHours, pay: P.TutorPay, guide: () => <P.Guide role="tutor" /> }, // and Tutor pages.
  }; // End of the pages.
  const show = pages[role][page]; // This page's contents.
  if (!show || (parts?.length ?? 0) > 1) notFound(); // An address that is not an example page: "page not found".
  const section = page === "learning" && role === "parent" ? `learning-${childId}` : page; // The open menu item (each child's learning has its own).

  return ( // Shows:
    <>{/* (a group) */}
      <RoleTabs roles={viewer.roles} exampleActive={role} />{/* the dashboard tabs, with this example open, */}
      <SectionShell basePath={`/example/${role}`} label={`${ROLE_TABS[role].label} (example)`} role={role} section={section} sections={exampleMenu(role)}>{/* the page frame with the example side menu: */}
        <div className="mb-6 rounded-2xl border-2 border-dashed border-amber-400 bg-amber-50 p-4 text-sm text-amber-950" role="note">{/* a dashed amber note at the top of every example page: */}
          <p className="font-medium">Example profile: made-up information</p>{/* its heading, */}
          <p className="mt-1">This is what a {role === "parent" ? "family" : role} sees. Nobody here is a real person, and nothing you do here is saved or sent to anyone. To test anything that saves, use a test profile.</p>{/* and what it means. */}
        </div>{/* End of the note. */}
        <ExampleCatcher role={role}>{/* everything below catches taps, so links stay in the example and buttons save nothing: */}
          <div className="space-y-6">{show()}</div>{/* the page's contents, with space between cards. */}
        </ExampleCatcher>{/* End of the catcher. */}
      </SectionShell>{/* End of the frame. */}
    </> // End of the group.
  ); // End of what is shown.
} // End of ExamplePage.
