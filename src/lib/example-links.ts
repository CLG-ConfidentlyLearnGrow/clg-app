// Summary: turns the addresses inside the real Family, Student and Tutor
// pages into the matching example pages, so the example profiles can be
// clicked through like real ones (Carla, 30 Dec 2026). An address with no
// example page gives null, and the link does nothing except say so. This
// file has no secrets and no database access, so the browser can use it.
//

// The dashboards that have an example profile (the same list as
// src/lib/example-access.ts, repeated here so the browser does not load that
// server-only file).
type ExampleRole = "parent" | "student" | "tutor"; // Family (role id "parent"), Student and Tutor.

// The example page for a real address, seen from one example dashboard, or
// null when there is no example page for it.
export function exampleHref(role: ExampleRole, href: string): string | null { // Takes the example dashboard and the real address.
  const url = new URL(href, "https://example.invalid"); // Reads the address into its parts (the made-up site only fills in a full address).
  if (url.origin !== "https://example.invalid") return null; // A link to another site: no example page.
  const path = url.pathname; // The page part, for example "/dashboard/parent".
  const q = url.searchParams; // The settings part, for example "section=children".
  if (path.startsWith("/example/")) return path + url.search; // Already an example page: kept as it is.
  const base = `/example/${role}`; // The start of every example page for this dashboard.
  if (path === "/home") return base; // Home and the dashboard tab: the example Overview.
  if (path === "/schedule") return `${base}/sessions`; // Sessions (any part of it): the example Sessions page.
  if (path === "/dashboard/calendar" || path === "/dashboard/tutor/calendar") return `${base}/calendar`; // The weekly calendar.
  if (path === "/guide") return `${base}/guide`; // The App guide.
  const child = q.get("child") ?? path.match(/^\/students\/(example-[a-z]+)\//)?.[1] ?? null; // The example child the link is about, if any.
  if (role === "parent") { // Family links:
    if (path === "/dashboard/parent/learning" || path.startsWith("/students/")) return child ? `${base}/learning?child=${child}` : `${base}/children`; // a child's learning or progress page,
    if (path === "/dashboard/parent") return q.get("section") === "add" ? `${base}/add` : `${base}/children`; // the children list or Add a child,
    if (path === "/billing") return `${base}/billing`; // Billing.
  } // End of Family links.
  if (role === "student") { // Student links:
    if (path === "/dashboard/student" || path.startsWith("/students/")) return `${base}/learning`; // their learning or progress page.
  } // End of Student links.
  if (role === "tutor") { // Tutor links:
    if (path.startsWith("/students/")) return `${base}/students`; // a student's progress page: Your students,
    if (path === "/dashboard/tutor") { // a section of the tutor page:
      const section = q.get("section") ?? "students"; // which one (Your students if none),
      return ["students", "teaching", "checks", "hours"].includes(section) ? `${base}/${section}` : null; // the example page for it, if there is one.
    } // End of the tutor page.
    if (path === "/pay") return `${base}/pay`; // My Pay.
  } // End of Tutor links.
  return null; // Anything else: no example page.
} // End of exampleHref.
