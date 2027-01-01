// Summary: the tabs across the top for each dashboard a person can use.
// The owner, Operations admins and the Deputy Child Safety Officer also get "(example)" tabs
// after their own, for the example Family, Student and Tutor profiles
// (Carla, 30 Dec 2026). Example tabs have a dashed underline, so they never
// look like a real profile.
//
import Link from "next/link"; // Links between pages without a full reload.
import type { Role } from "@/lib/auth"; // The type for a role (for type checking).
import { ROLE_ORDER, ROLE_TABS } from "@/lib/roles"; // The order of the tabs, and each tab's name and address.
import { ROLE_THEME } from "@/lib/role-theme"; // Each role's colours.
import { getToDoCounts } from "@/lib/to-do-counts"; // Reads the to-do numbers.
import { CountBadge } from "@/components/count-badge"; // The small number badge.
import { getExampleRoles, type ExampleRole } from "@/lib/example-access"; // Which example profiles this person may open.

// Tabs across the top for each dashboard this person can use. Hidden when
// they have only one. Each tab has its dashboard's colour; the open one is
// shaded in that colour. A number on a tab shows how many things need doing
// in that dashboard.
// "exampleActive" is set instead of "active" on an example profile's pages.
export async function RoleTabs({ roles, active, exampleActive }: { roles: Role[]; active?: Role; exampleActive?: ExampleRole }) { // The tabs: takes the person's roles and the open dashboard (real or example).
  const mine = ROLE_ORDER.filter((r) => roles.includes(r)); // The person's roles, in tab order.
  const examples = await getExampleRoles(); // The example profiles they may open (none for most people).
  if (mine.length + examples.length < 2) return null; // Only one dashboard: shows no tabs.
  const todo = await getToDoCounts(roles); // The to-do numbers for this person (real dashboards only: examples have none).
  return ( // Shows:
    <div className="border-b border-zinc-200 bg-white/60">{/* a band with a line underneath, */}
      {/* Carla, 16 Nov 2026: on a phone the four tabs used to be forced to the
          same width, which crammed them together and could push the row past
          the edge of the screen. Now each tab is only as wide as its words
          need, with tighter spacing on phones, so the row fits. If it ever
          still does not fit (for example on a very narrow phone or with very
          large text), only this row scrolls sideways, never the whole page. */}
      <nav aria-label="Your dashboards" className="mx-auto flex w-full max-w-6xl overflow-x-auto px-1 sm:gap-1 sm:px-4">{/* the row of tabs (read aloud as "Your dashboards"), scrolling on its own only if it cannot fit: */}
        {mine.map((r) => { // for each of the person's roles:
          const isActive = r === active; // true if it is the open dashboard,
          const theme = ROLE_THEME[r]; // its colours,
          return ( // shows:
            <Link // a link:
              key={r} // (one per role)
              href={ROLE_TABS[r].href} // to that dashboard,
              aria-current={isActive ? "page" : undefined} // marked as the current page if open,
              className={`flex flex-auto shrink-0 items-center justify-center gap-1.5 border-b-4 px-1.5 py-3 text-sm font-medium whitespace-nowrap transition sm:flex-none sm:gap-2 sm:rounded-t-lg sm:px-4 ${ // styled as a tab: on phones it shares out spare room but never squeezes its words; on bigger screens it is just as wide as its words; with:
                isActive // if it's open,
                  ? `${theme.accentBorder} ${theme.tintBg} ${theme.strongText}` // its colour underline, shading and text,
                  : "border-transparent text-zinc-600 hover:border-zinc-300 hover:text-zinc-800" // otherwise a plain tab that darkens on hover.
              }`} // (end of the style)
            >{/* (end of the settings) */}
              <span className={`h-2 w-2 shrink-0 rounded-full ${theme.accent}`} aria-hidden />{/* A small coloured dot (hidden from screen readers), */}
              {ROLE_TABS[r].label}{/* the tab's name, */}
              <CountBadge n={todo.forRole(r)} className={`${theme.strongBg} text-white`} />{/* and its to-do number in the role's colour. */}
            </Link> // End of the link.
          ); // End of what's shown.
        })}{/* End of the tabs. */}
        {examples.map((r) => { // Then, for each example profile they may open:
          const isActive = r === exampleActive; // true if it is the open one,
          const theme = ROLE_THEME[r]; // its dashboard's colours,
          return ( // shows:
            <Link // a link:
              key={`example-${r}`} // (one per example)
              href={`/example/${r}`} // to the example's Overview,
              aria-current={isActive ? "page" : undefined} // marked as the current page if open,
              className={`flex flex-auto shrink-0 items-center justify-center gap-1.5 border-b-4 border-dashed px-1.5 py-3 text-sm font-medium whitespace-nowrap transition sm:flex-none sm:gap-2 sm:rounded-t-lg sm:px-4 ${ // styled like a tab but with a dashed underline, with:
                isActive // if it is open,
                  ? `${theme.accentBorder} ${theme.tintBg} ${theme.strongText}` // its colour underline, shading and text,
                  : "border-transparent text-zinc-500 hover:border-zinc-300 hover:text-zinc-800" // otherwise a paler plain tab that darkens on hover.
              }`} // (end of the style)
            >{/* (end of the settings) */}
              <span className={`h-2 w-2 shrink-0 rounded-full border-2 ${theme.accentBorder}`} aria-hidden />{/* A small hollow dot in its colour (hidden from screen readers), */}
              {ROLE_TABS[r].label} (example){/* and the tab's name, marked as an example. No to-do number: nothing in an example needs doing. */}
            </Link> // End of the link.
          ); // End of what's shown.
        })}{/* End of the example tabs. */}
      </nav>{/* End of the row. */}
    </div> // End of the band.
  ); // End of what's shown.
} // End of RoleTabs.
