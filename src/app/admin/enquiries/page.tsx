// Summary: the Tutoring enquiries page for front-desk admins (owner,
// Operations and Support; Carla, 12 Dec 2026): the list of enquiries from
// the public "Register tutoring interest" form (filtered by where they are
// up to), and one enquiry in full with its status and notes form.
// See docs/features/tutoring-enquiries.md.
//
import type { ReactNode } from "react"; // The type for "anything that can be shown".
import { DashboardFrame } from "@/components/dashboard-frame"; // The dashboard tabs and side menu around the page.
import { BackButton, Card, Empty, SubHeading, Table, TextLink } from "@/components/ui"; // Shared page parts: back button, card, empty note, small heading, table and text link.
import { FRONT_DESK, requireAdminLevel } from "@/lib/auth"; // The front-desk group, and the admin check.
import { STATE_NAMES, type AuState } from "@/lib/checks"; // State names.
import { shortDate } from "@/lib/scheduling"; // Shows a date in a short, friendly way.
import { YEAR_LEVEL_NAMES, type YearLevel } from "@/lib/students"; // Year level names.
import { createClient } from "@/lib/supabase/server"; // Connects to the database as the signed-in person.
import {
  ENQUIRER_NAMES, // Who asked, in words.
  ENQUIRY_STATUSES, // Where an enquiry can be up to.
  ENQUIRY_STATUS_NAMES, // Their words.
  HEARD_FROM_NAMES, // How they heard, in words.
  INTERESTED_IN_NAMES, // What kind of tutoring, in words.
  START_WHEN_NAMES, // When to start, in words.
  SUBJECT_NAMES, // Subject names.
  type Enquirer, // The enquirer type.
  type EnquiryStatus, // The status type.
  type HeardFrom, // The how-they-heard type.
  type InterestedIn, // The interest type.
  type StartWhen, // The start type.
  type Subject, // The subject type.
} from "@/lib/tutoring-enquiries"; // (shared words for enquiries)
import { EnquiryForm } from "./forms"; // The status and notes form.

// One learner, as saved on an enquiry.
type Learner = { first_name: string; year_level: YearLevel; subjects: Subject[]; other_subjects: string | null; goals: string | null };

// One enquiry, as read from the database.
type Enquiry = {
  id: string; // its id,
  created_at: string; // when it was sent,
  enquirer: Enquirer; // a parent or carer, or the learner,
  first_name: string; // first name,
  last_name: string; // last name,
  email: string; // email,
  phone: string; // phone,
  state: AuState; // state,
  suburb: string; // suburb or town,
  learners: Learner[]; // the learners,
  start_when: StartWhen; // when to start,
  interested_in: InterestedIn; // which program or kind of tutoring (enquiries before 30 Dec 2026 may hold a choice no longer offered),
  preferred_times: string | null; // days and times,
  message: string | null; // anything else,
  heard_from: string | null; // how they heard (a list code; older enquiries may hold their own words),
  referred_by: string | null; // who referred them (referrals only),
  source: string | null; // the advert tag from the link,
  marketing_ok: boolean; // whether they asked for news and offers,
  status: EnquiryStatus; // where it is up to,
  contacted_at: string | null; // when first contacted,
  admin_notes: string | null; // private notes.
}; // End of the shape.

// The filters along the top of the list: open enquiries (the default),
// each status on its own, or everything.
const FILTERS = [ // Each filter's id, words, and the statuses it shows:
  { id: "open", label: "Open", statuses: ["new", "contacted"] }, // still being followed up,
  ...ENQUIRY_STATUSES.map((s) => ({ id: s, label: ENQUIRY_STATUS_NAMES[s], statuses: [s] })), // one per status,
  { id: "all", label: "All", statuses: [...ENQUIRY_STATUSES] }, // and everything.
] as { id: string; label: string; statuses: EnquiryStatus[] }[]; // (the shape of each filter)

// A learner's subjects in words, with any other subjects they named.
function subjectWords(l: Learner): string {
  const named = l.subjects.filter((s) => s !== "other").map((s) => SUBJECT_NAMES[s]); // The listed subjects' names (leaving out "Something else"),
  if (l.other_subjects) named.push(l.other_subjects); // plus the other subjects they typed,
  else if (l.subjects.includes("other")) named.push("Something else (not named)"); // or a note that they ticked "Something else" without naming it.
  return named.join(", "); // Joined with commas.
} // End of subjectWords.

// One question and answer, shown as a small heading and the words.
function Answer({ label, children }: { label: string; children: ReactNode }) {
  return ( // Shows:
    <div>{/* a block: */}
      <p className="text-xs font-semibold tracking-wide text-zinc-500 uppercase">{label}</p>{/* the question, small and grey, */}
      <div className="mt-0.5 text-sm whitespace-pre-line">{children}</div>{/* and the answer (keeping line breaks). */}
    </div> // End of the block.
  ); // End of what's shown.
} // End of Answer.

// Shows the page (front-desk admins only).
export default async function TutoringEnquiriesPage({ searchParams }: PageProps<"/admin/enquiries">) {
  const viewer = await requireAdminLevel(FRONT_DESK); // Must be the owner, an Operations admin or a Support admin, with two-step login.
  const params = await searchParams; // Reads the address settings.
  const supabase = await createClient(); // Connects to the database.
  const filter = FILTERS.find((f) => f.id === params.status) ?? FILTERS[0]; // The filter chosen (open enquiries by default).
  const id = typeof params.id === "string" && /^[0-9a-f-]{36}$/.test(params.id) ? params.id : null; // The enquiry to open, if any.

  // One enquiry in full.
  if (id) { // An enquiry is open:
    const { data } = await supabase.from("tutoring_enquiries").select("*").eq("id", id).maybeSingle(); // reads it (only if this admin may),
    const enq = data as Enquiry | null; // (or nothing if not found).
    return ( // shows:
      <DashboardFrame role="admin" roles={viewer.roles} current="enquiries">{/* the dashboard frame, */}
        {!enq ? ( // Not found:
          <Card title="Enquiry not found">{/* a card saying so: */}
            <p className="text-sm">It may have been deleted at the end of its keeping period. <TextLink href="/admin/enquiries">Back to all enquiries</TextLink></p>{/* with a link back. */}
          </Card> // End of the card.
        ) : ( // Found:
          <>{/* (a group:) */}
            <p className="mb-4"><BackButton href="/admin/enquiries">Back to all enquiries</BackButton></p>{/* A button back to the list. */}
            <Card title={`${enq.first_name} ${enq.last_name}`} description={`Sent ${shortDate(enq.created_at)} · ${ENQUIRY_STATUS_NAMES[enq.status]}${enq.contacted_at ? ` · first contacted ${shortDate(enq.contacted_at)}` : ""}`}>{/* the enquiry card: */}
              <div className="grid gap-4 sm:grid-cols-2">{/* two columns on wider screens: */}
                <Answer label="Who asked">{ENQUIRER_NAMES[enq.enquirer]}</Answer>{/* a parent or the learner, */}
                <Answer label="Lives in">{enq.suburb}, {STATE_NAMES[enq.state]}</Answer>{/* where they live, */}
                <Answer label="Email"><a href={`mailto:${enq.email}`} className="text-teal-700 underline">{enq.email}</a></Answer>{/* email (tap to write), */}
                <Answer label="Phone"><a href={`tel:${enq.phone.replace(/\s/g, "")}`} className="text-teal-700 underline">{enq.phone}</a></Answer>{/* phone (tap to call), */}
                <Answer label="News and offers">{enq.marketing_ok ? "Yes, they asked for them" : "No"}</Answer>{/* whether they asked for marketing emails, */}
                <Answer label="Came from">{[enq.heard_from && (HEARD_FROM_NAMES[enq.heard_from as HeardFrom] ?? enq.heard_from), enq.referred_by && `referred by ${enq.referred_by}`, enq.source && `link tag "${enq.source}"`].filter(Boolean).join(" · ") || "Not given"}</Answer>{/* how they heard, who referred them, and the link tag. */}
              </div>{/* End of the columns. */}
              <SubHeading>{enq.learners.length === 1 ? "Learner" : `Learners (${enq.learners.length})`}</SubHeading>{/* A heading: */}
              <div className="grid gap-4 sm:grid-cols-2">{/* the learners, two columns on wider screens: */}
                {enq.learners.map((l, i) => ( // for each learner:
                  <Answer key={i} label={`${l.first_name}, ${YEAR_LEVEL_NAMES[l.year_level] ?? l.year_level}`}>{/* their name and year level as the heading, */}
                    {subjectWords(l)}{l.goals ? `\nGoal: ${l.goals}` : ""}{/* their subjects and educational goal. */}
                  </Answer> // End of the learner.
                ))}{/* End of the learners. */}
              </div>{/* End of the learners. */}
              <SubHeading>When and what</SubHeading>{/* A heading: */}
              <div className="grid gap-4 sm:grid-cols-2">{/* two columns on wider screens: */}
                <Answer label="Start">{START_WHEN_NAMES[enq.start_when] ?? enq.start_when}</Answer>{/* when, */}
                <Answer label="Interested in">{INTERESTED_IN_NAMES[enq.interested_in] ?? enq.interested_in}</Answer>{/* which program or kind of tutoring. */}
              </div>{/* End of the columns. */}
              <div className="mt-4 space-y-3">{/* the optional answers: */}
                {enq.preferred_times && <Answer label="Days and times that suit">{enq.preferred_times}</Answer>}{/* days and times (if given), */}
                {enq.message && <Answer label="Anything else">{enq.message}</Answer>}{/* their message (if given). */}
              </div>{/* End of the optional answers. */}
            </Card>{/* End of the enquiry card. */}
            <Card title="Follow-up" description="Set Contacted once you have been in touch, Joined once they create a profile, or Closed if they do not go ahead. Enquiries are deleted 12 months after they were last saved.">{/* the follow-up card: */}
              <EnquiryForm id={enq.id} status={enq.status} notes={enq.admin_notes} />{/* the form. */}
            </Card>{/* End of the follow-up card. */}
          </> // End of the group.
        )}{/* End of the choice. */}
      </DashboardFrame> // End of the frame.
    ); // End of what's shown.
  } // End of the open enquiry.

  // The list.
  const { data } = await supabase // Reads the enquiries:
    .from("tutoring_enquiries") // from the enquiries table,
    .select("id, created_at, first_name, last_name, suburb, learners, start_when, status") // with what the list needs,
    .in("status", filter.statuses) // in the chosen statuses,
    .order("created_at", { ascending: false }) // newest first,
    .limit(200); // at most 200.
  const list = (data ?? []) as Pick<Enquiry, "id" | "created_at" | "first_name" | "last_name" | "suburb" | "learners" | "start_when" | "status">[]; // The enquiries listed.

  return ( // Shows:
    <DashboardFrame role="admin" roles={viewer.roles} current="enquiries">{/* the dashboard frame, */}
      <Card title="Tutoring enquiries" description="Enquiries from the public Register tutoring interest form. Open one to see the details, contact the family, and record where it is up to.">{/* the list card: */}
        <div className="mb-4 flex flex-wrap gap-2">{/* the filter buttons (wrap on small screens): */}
          {FILTERS.map((f) => ( // for each filter:
            <TextLink // a link:
              key={f.id} // (its id)
              href={f.id === "open" ? "/admin/enquiries" : `/admin/enquiries?status=${f.id}`} // to the list with that filter,
              aria-current={f.id === filter.id ? "page" : undefined} // marked as current when chosen,
              className={`rounded-full border px-3 py-1 text-sm ${f.id === filter.id ? "border-brand bg-brand text-white" : "border-zinc-300 text-zinc-700 hover:border-brand"}`} // filled in when chosen.
            >{/* (end of the link's settings) */}
              {f.label}{/* its words. */}
            </TextLink> // End of the link.
          ))}{/* End of the filters loop. */}
        </div>{/* End of the filters. */}
        {list.length === 0 ? ( // None:
          <Empty>No enquiries here.</Empty> // says so.
        ) : ( // Otherwise:
          <Table headings={["Sent", "Name", "Suburb", "Learners", "Start", "Status", ""]}>{/* a table: */}
            {list.map((e) => ( // for each enquiry:
              <tr key={e.id}>{/* a row: */}
                <td className="whitespace-nowrap">{shortDate(e.created_at)}</td>{/* when it was sent, */}
                <td>{e.first_name} {e.last_name}</td>{/* the contact's name, */}
                <td>{e.suburb}</td>{/* their suburb, */}
                <td>{e.learners.map((l) => `${l.first_name} (${l.year_level})`).join(", ")}</td>{/* each learner and year level, */}
                <td className="whitespace-nowrap">{START_WHEN_NAMES[e.start_when] ?? e.start_when}</td>{/* when they would like to start, */}
                <td className="whitespace-nowrap">{ENQUIRY_STATUS_NAMES[e.status]}</td>{/* where it is up to, */}
                <td className="text-right"><TextLink href={`/admin/enquiries?id=${e.id}`}>Open</TextLink></td>{/* and a link to open it. */}
              </tr> // End of the row.
            ))}{/* End of the enquiries loop. */}
          </Table> // End of the table.
        )}{/* End of the choice. */}
        <p className="mt-4 text-xs text-zinc-500">Share the public form with families: <span className="font-medium">app.clgtutoring.com/interest</span> (add <span className="font-medium">?from=facebook</span> or a similar tag to see which post people came from). Enquiries are deleted 12 months after they were last saved.</p>{/* Where to send families, the tag tip, and the keeping period. */}
      </Card>{/* End of the list card. */}
    </DashboardFrame> // End of the frame.
  ); // End of what's shown.
} // End of TutoringEnquiriesPage.
