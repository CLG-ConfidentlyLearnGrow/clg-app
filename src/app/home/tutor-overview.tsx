// Summary: the tutor Overview: what needs the tutor now (notes, reviews,
// session times to answer, checks, training), their week at a glance, the
// next sessions with whether each has a plan, and each child safety check that is missing, expired or
// due to renew. Only the tutor's own sessions, students and checks are
// shown (need-to-know: no family billing or contact details).
//
// Like the family Overviews, it is in two parts: one reads the tutor's own
// information, and one shows it. The example Tutor profile (src/app/example)
// uses the showing part with made-up information (Carla, 30 Dec 2026).
//
import { Card, TextLink } from "@/components/ui"; // Shared page parts: a card and a text link.
import type { Role } from "@/lib/auth"; // The role type (for type checking only).
import { getDashboardMenu, sessionsHref } from "@/lib/dashboard-menu"; // The side menu (shared with the page frame), and the Sessions page address.
import { getToDoCounts } from "@/lib/to-do-counts"; // The to-do numbers.
import { attentionLines, comingUp, plural, totalMinutes, weekOfSessions, type AttentionLine, type OverviewSession } from "@/lib/home-overview"; // Overview helpers, and the shapes of an attention line and a session.
import { checkName } from "@/lib/checks"; // A check's name in words.
import { currentTime, lengthLabel, sessionWhen, shortDate } from "@/lib/scheduling"; // The time now, lengths in hours, session times and short dates in words.
import { createClient } from "@/lib/supabase/server"; // Connects to the database as the signed-in person.
import { AttentionCard, ComingUpCard, Tiles, type Tile } from "./overview-parts"; // The Overview building blocks.

export type CheckStatus = { kind: string; expires_on: string | null; status: string }; // One of the tutor's checks: which, when it expires, and its standing.

// The words for each check standing.
const STANDING: Record<string, string> = { expired: "Expired", expiring_soon: "Renew soon", missing: "Missing", current: "Current" }; // standing -> words.

// Everything the tutor Overview shows, already read (from the database, or
// example information in the example Tutor profile).
export type TutorOverviewData = { // It has:
  next: OverviewSession[]; // their own sessions still to come in the next 7 days, soonest first,
  studentCount: number; // how many students they are matched with,
  checks: CheckStatus[]; // their checks' standing,
  attention: AttentionLine[]; // the "Needs your attention" lines,
  focusBySession: Map<string, string>; // and the plan focus of each of the next sessions (by session id).
}; // End of TutorOverviewData.

// Reads and shows the tutor Overview.
export async function TutorOverview({ viewerId, roles }: { viewerId: string; roles: Role[] }) { // Takes the tutor's id and all of their roles.
  const supabase = await createClient(); // Connects to the database.
  const [menu, todo, sessions, checksRes, studentsRes] = await Promise.all([ // Reads, at once:
    getDashboardMenu("tutor", roles), // their tutor side menu (already built for the page frame),
    getToDoCounts(roles), // the to-do numbers,
    weekOfSessions(), // the coming week's sessions,
    supabase.from("tutor_check_status").select("kind, expires_on, status").eq("tutor_id", viewerId), // their own checks' standing,
    supabase.from("tutor_assignments").select("student_id").eq("tutor_id", viewerId), // and which students they are matched with.
  ]); // End of the reads.
  const mine = sessions.filter((s) => s.tutor_id === viewerId); // Only their own sessions (an admin who also tutors can see others).
  const next = comingUp(mine, currentTime()); // Their sessions still to come in the next 7 days.
  // Which of the coming sessions already have a plan (Carla, 21 Nov 2026),
  // read for at most the 5 shown, using the index on the plan's session.
  const shown = next.slice(0, 5); // The next 5 sessions at most.
  const plansRes = shown.length > 0 // If there are any:
    ? await supabase.from("session_plans").select("next_session_id, focus").in("next_session_id", shown.map((s) => s.id)) // reads their plans' focus,
    : null; // otherwise nothing.
  return ( // Shows the Overview, from:
    <TutorOverviewView data={{ // the information read:
      next, // their coming sessions,
      studentCount: new Set((studentsRes.data ?? []).map((r) => r.student_id)).size, // how many students they are matched with,
      checks: (checksRes.data ?? []) as CheckStatus[], // their checks,
      attention: attentionLines("tutor", menu, todo), // what needs them now,
      focusBySession: new Map((plansRes?.data ?? []).map((p) => [p.next_session_id as string, p.focus as string])), // and each coming session's plan focus.
    }} /> // End of the Overview.
  ); // End of what is shown.
} // End of TutorOverview.

// Shows the tutor Overview from information already read.
export function TutorOverviewView({ data }: { data: TutorOverviewData }) { // Takes the information.
  const { next, checks, focusBySession } = data; // The parts used most below.
  const minutes = totalMinutes(next); // How long the coming sessions add up to.
  const needsAction = checks.filter((c) => c.status !== "current").sort((a, b) => (a.expires_on ?? "").localeCompare(b.expires_on ?? "")); // Checks missing, expired or due within 60 days, soonest first.
  const nextExpiry = checks.filter((c) => c.expires_on).sort((a, b) => a.expires_on!.localeCompare(b.expires_on!))[0]; // The check that expires soonest.
  const shown = next.slice(0, 5); // The next 5 sessions at most.

  const tiles: Tile[] = [ // The quick-look tiles:
    { label: "Next 7 days", value: plural(next.length, "session"), note: minutes ? lengthLabel(minutes) : undefined, href: "/dashboard/tutor/calendar" }, // sessions and hours in the coming week,
    { label: "Next session", value: next[0] ? sessionWhen(next[0].starts_at) : "None booked", note: next[0] ? `${next[0].student_name}, ${next[0].subject}` : undefined, href: sessionsHref("tutor") }, // the next session,
    { label: "Your students", value: String(data.studentCount), href: "/dashboard/tutor?section=students" }, // how many students,
    { label: "Child safety checks", value: needsAction.length ? `${needsAction.length} to fix` : "All current", note: !needsAction.length && nextExpiry?.expires_on ? `Next expiry ${shortDate(nextExpiry.expires_on)}` : undefined, href: "/dashboard/tutor?section=checks", warn: needsAction.length > 0 }, // and their checks.
  ]; // End of the tiles.

  return ( // Shows:
    <>{/* (a group) */}
      <Tiles tiles={tiles} role="tutor" />{/* the quick-look tiles, */}
      <AttentionCard lines={data.attention} />{/* what needs them now, */}
      <ComingUpCard sessions={next} show="student" sessionsHref={sessionsHref("tutor")} empty="No sessions in the coming week." />{/* their next sessions, */}
      {shown.length > 0 && ( // If they have sessions coming up:
        <Card title="Plans for your coming sessions" description="Your plan from the last session summary, with its materials, is on each student's Progress page.">{/* a card: */}
          <ul className="divide-y divide-zinc-100 text-sm">{/* a list: */}
            {shown.map((s) => ( // for each session:
              <li key={s.id} className="flex flex-wrap items-baseline justify-between gap-2 py-2 first:pt-0 last:pb-0">{/* a row: */}
                <span>{/* (a group) */}
                  <span className="font-medium">{s.student_name}</span>{/* the student's name, */}
                  <span className="text-zinc-600"> · {sessionWhen(s.starts_at)}</span>{/* when it is, */}
                  <span className="block text-zinc-700">{focusBySession.get(s.id) ? `Focus: ${focusBySession.get(s.id)}` : "No plan linked yet"}</span>{/* and the plan's focus, or that there is none yet. */}
                </span>{/* End of the group. */}
                <TextLink href={`/students/${s.student_id}/progress`}>{focusBySession.get(s.id) ? "Open plan" : "Open Progress"}</TextLink>{/* a link to the plan on the Progress page. */}
              </li> // End of the row.
            ))}{/* End of the sessions. */}
          </ul>{/* End of the list. */}
        </Card> // End of the card.
      )}{/* End of the plans card. */}
      {needsAction.length > 0 && ( // If any check needs action:
        <Card title="Child safety checks to sort out" description="You cannot be matched with students in a state until your checks for it are current.">{/* a card, saying why it matters: */}
          <ul className="divide-y divide-zinc-100 text-sm">{/* a list: */}
            {needsAction.map((c) => ( // for each check:
              <li key={c.kind} className="flex flex-wrap items-baseline justify-between gap-2 py-2 first:pt-0 last:pb-0">{/* a row: */}
                <span className="font-medium">{checkName(c.kind)}</span>{/* the check's name, */}
                <span className={c.status === "expiring_soon" ? "text-amber-800" : "font-medium text-red-700"}>{/* its standing (amber when due soon, red when expired or missing): */}
                  {STANDING[c.status] ?? c.status}{c.expires_on ? `, ${shortDate(c.expires_on)}` : ""}{/* the words, and the expiry date (if any). */}
                </span>{/* End of the standing. */}
              </li> // End of the row.
            ))}{/* End of the checks. */}
          </ul>{/* End of the list. */}
          <p className="mt-4 text-sm"><TextLink href="/dashboard/tutor?section=checks">Add or renew a check</TextLink></p>{/* A link to add or renew them. */}
        </Card> // End of the card.
      )}{/* End of the checks card. */}
    </> // End of the group.
  ); // End of what is shown.
} // End of TutorOverviewView.
