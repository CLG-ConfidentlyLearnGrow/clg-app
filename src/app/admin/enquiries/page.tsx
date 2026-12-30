// Summary: the Tutoring enquiries page for front-desk admins (owner,
// Operations and Support; Carla, 12 Dec 2026): the list of enquiries from
// the public "Register tutoring interest" form, together with new profiles
// made without an enquiry (Carla, 30 Dec 2026), filtered by where they are
// up to; one enquiry in full with its status, its connected profile and
// each learner's matching stage, and learner notes that move onto the
// profile; and one new profile in full with its status and learners.
// See docs/features/tutoring-enquiries.md and docs/features/enquiry-to-profile.md.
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
  STAGE_NAMES, // Matching stages, in words.
  START_WHEN_NAMES, // When to start, in words.
  SUBJECT_NAMES, // Subject names.
  type LearnerNote, // A learner note.
  type Enquirer, // The enquirer type.
  type EnquiryStatus, // The status type.
  type HeardFrom, // The how-they-heard type.
  type InterestedIn, // The interest type.
  type StartWhen, // The start type.
  type Subject, // The subject type.
} from "@/lib/tutoring-enquiries"; // (shared words for enquiries)
import { LearnerNotes } from "@/components/learner-notes"; // The list of learner notes.
import { LearnerNoteForm } from "@/components/learner-notes-form"; // The form for adding a learner note.
import { ConnectProfileForm, DisconnectProfileForm, EnquiryForm, FollowUpForm, LearnerConnectForm } from "./forms"; // The status, profile and learner forms.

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
  account_id: string | null; // the profile it is connected to (if any).
}; // End of the shape.

// A child (or learner) in a connected profile, with their matching stage.
type ProfileStudent = { id: string; name: string; year_level: string | null; stage: string };

// The profile details the enquiry page reads (from tutoring_enquiry_profile).
type EnquiryProfile = {
  account: { id: string; name: string; email: string | null } | null; // the connected profile (or nothing),
  suggest?: { name: string; email: string } | null; // a profile with the same email, when not connected,
  students?: ProfileStudent[]; // the profile's learners and their stages,
  learners?: { index: number; student_id: string }[]; // which learner on the enquiry is which child.
}; // End of the shape.

// A new profile made without an enquiry, as the list reads it.
type FollowUpRow = { account_id: string; created_at: string; full_name: string; learners: string | null; status: EnquiryStatus; stage: string | null };

// One new profile in full (from profile_follow_up_detail).
type FollowUpDetail = { account_id: string; created_at: string; status: EnquiryStatus; contacted_at: string | null; name: string; email: string; phone: string | null; kind: "family" | "learner"; students: ProfileStudent[] };

// A status in words, with the matching stage once they have a profile.
function statusWords(status: EnquiryStatus, stage: string | null | undefined): string {
  const words = ENQUIRY_STATUS_NAMES[status]; // The status in words.
  return stage && status !== "closed" ? `${words}: ${STAGE_NAMES[stage] ?? stage}` : words; // Adds the stage when there is one (and it is not closed).
} // End of statusWords.

// A learner's name, year level and stage, as one line.
function studentLine(s: ProfileStudent): string {
  return `${s.name}${s.year_level ? ` (${s.year_level})` : ""}: ${STAGE_NAMES[s.stage] ?? s.stage}`; // For example "Mia Smith (Year 5): Waitlist".
} // End of studentLine.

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
    const profileRes = enq ? await supabase.rpc("tutoring_enquiry_profile", { p_id: id }) : null; // Reads its profile details (if found).
    const profile = (profileRes?.data ?? { account: null }) as EnquiryProfile; // (or no profile).
    const linked = profile.learners ?? []; // Which learner on the enquiry is which child.
    const linkedIds = linked.map((l) => l.student_id); // The connected children's ids.
    const notesRes = enq // Reads the learner notes:
      ? await supabase.from("learner_notes").select("id, student_id, enquiry_id, learner_index, seen_by, body, written_by, written_at") // with what the list needs,
          .or(linkedIds.length ? `enquiry_id.eq.${id},student_id.in.(${linkedIds.join(",")})` : `enquiry_id.eq.${id}`) // still on this enquiry, or on its connected children,
          .order("written_at", { ascending: false }) // newest first,
          .limit(200) // at most 200.
      : null; // (none when not found)
    const notes = (notesRes?.data ?? []) as LearnerNote[]; // The notes.
    const learnerLabels = (enq?.learners ?? []).map((l, i) => ({ index: i, label: `${l.first_name}, ${YEAR_LEVEL_NAMES[l.year_level] ?? l.year_level}` })); // Each learner's name and year level, for the note form.
    // Which learner (in words) a note is about.
    const noteLearner = (n: LearnerNote): string => { // Takes a note:
      const index = n.learner_index ?? linked.find((l) => l.student_id === n.student_id)?.index; // its learner on the enquiry,
      const student = profile.students?.find((s) => s.id === n.student_id); // or its child in the profile,
      return index != null ? learnerLabels[index]?.label ?? "Learner" : student?.name ?? "Learner"; // in words.
    }; // End of noteLearner.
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
            <Card title="Follow-up" description="Set Contacted once you have been in touch, or Closed if they do not go ahead. When they create a profile with the same email, the status changes to Has a profile by itself. Enquiries are deleted 12 months after they were last saved.">{/* the follow-up card: */}
              <EnquiryForm id={enq.id} status={enq.status} connected={Boolean(profile.account)} />{/* the status form. */}
            </Card>{/* End of the follow-up card. */}
            <Card title="Their profile" description={profile.account ? "Each learner's stage comes from Matching and updates by itself." : "When they create a profile with the same email and confirm it, it connects here by itself."}>{/* the profile card: */}
              {profile.account ? ( // Connected:
                <div className="space-y-4">{/* (a group:) */}
                  <p className="text-sm">Connected to <span className="font-medium">{profile.account.name}</span>{profile.account.email ? ` (${profile.account.email})` : ""}.</p>{/* who it is connected to, */}
                  <ul className="space-y-1 text-sm">{/* the profile's learners and stages: */}
                    {(profile.students ?? []).map((st) => <li key={st.id}><TextLink href={`/students/${st.id}/progress`}>{studentLine(st)}</TextLink></li>)}{/* each one, opening their page. */}
                    {(profile.students ?? []).length === 0 && <li className="text-zinc-500">No learners added to the profile yet.</li>}{/* or a note that there are none yet. */}
                  </ul>{/* End of the learners. */}
                  {(profile.students ?? []).length > 0 && enq.learners.map((l, i) => ( // For each learner on the enquiry:
                    <LearnerConnectForm key={i} id={enq.id} learner={i} label={`${l.first_name} on this enquiry is`} studentId={linked.find((x) => x.index === i)?.student_id ?? null} students={(profile.students ?? []).map((st) => ({ id: st.id, name: st.name }))} /> // which child they are.
                  ))}{/* End of the learners. */}
                  <DisconnectProfileForm id={enq.id} />{/* a button to disconnect a wrong profile. */}
                </div> // End of the group.
              ) : ( // Not connected:
                <div className="space-y-3">{/* (a group:) */}
                  {profile.suggest && <p className="text-sm">A profile with this email already exists: <span className="font-medium">{profile.suggest.name}</span>. It did not connect by itself because it was made before the enquiry, or it was disconnected. Choose Connect profile to connect it.</p>}{/* a suggestion, if a profile has the same email, */}
                  <ConnectProfileForm id={enq.id} email={profile.suggest?.email} />{/* and the connect form. */}
                </div> // End of the group.
              )}{/* End of the choice. */}
            </Card>{/* End of the profile card. */}
            <Card title="Learner notes" description="Notes about each learner. They move onto the learner's profile once connected, so goals and details are not written twice. Choose Admins only, or Tutors and admins so their tutor sees them once matched. Families do not see these notes in the app.">{/* the notes card: */}
              <div className="space-y-4">{/* (a group:) */}
                <LearnerNoteForm enquiryId={enq.id} learners={learnerLabels} />{/* the add form, */}
                <LearnerNotes notes={notes.map((n) => ({ ...n, body: `${noteLearner(n)}: ${n.body}` }))} canRemove={() => true} back={`/admin/enquiries?id=${enq.id}`} />{/* and the notes, each starting with the learner's name. */}
              </div>{/* End of the group. */}
            </Card>{/* End of the notes card. */}
          </> // End of the group.
        )}{/* End of the choice. */}
      </DashboardFrame> // End of the frame.
    ); // End of what's shown.
  } // End of the open enquiry.

  // One new profile (made without an enquiry) in full.
  const profileId = typeof params.profile === "string" && /^[0-9a-f-]{36}$/.test(params.profile) ? params.profile : null; // The profile to open, if any.
  if (profileId) { // A profile is open:
    const { data } = await supabase.rpc("profile_follow_up_detail", { p_account: profileId }); // reads it (only if this admin may),
    const fu = data as FollowUpDetail | null; // (or nothing if not on the list).
    const studentIds = (fu?.students ?? []).map((st) => st.id); // Its learners' ids.
    const notesRes = studentIds.length // Reads their learner notes:
      ? await supabase.from("learner_notes").select("id, student_id, enquiry_id, learner_index, seen_by, body, written_by, written_at").in("student_id", studentIds).order("written_at", { ascending: false }).limit(200) // newest first, at most 200,
      : null; // (none without learners)
    const notes = (notesRes?.data ?? []) as LearnerNote[]; // The notes.
    const nameOf = (sid: string | null) => fu?.students.find((st) => st.id === sid)?.name ?? "Learner"; // A learner's name, from their id.
    return ( // shows:
      <DashboardFrame role="admin" roles={viewer.roles} current="enquiries">{/* the dashboard frame, */}
        {!fu ? ( // Not found:
          <Card title="Profile not found">{/* a card saying so: */}
            <p className="text-sm">It may have been connected to an enquiry, or removed from the list. <TextLink href="/admin/enquiries">Back to all enquiries</TextLink></p>{/* with a link back. */}
          </Card> // End of the card.
        ) : ( // Found:
          <>{/* (a group:) */}
            <p className="mb-4"><BackButton href="/admin/enquiries">Back to all enquiries</BackButton></p>{/* A button back to the list. */}
            <Card title={fu.name} description={`New ${fu.kind === "family" ? "family" : "learner"} profile, made ${shortDate(fu.created_at)} without an interest form · ${ENQUIRY_STATUS_NAMES[fu.status]}${fu.contacted_at ? ` · first contacted ${shortDate(fu.contacted_at)}` : ""}`}>{/* the profile card: */}
              <div className="grid gap-4 sm:grid-cols-2">{/* two columns on wider screens: */}
                <Answer label="Email"><a href={`mailto:${fu.email}`} className="text-teal-700 underline">{fu.email}</a></Answer>{/* email (tap to write), */}
                <Answer label="Phone">{fu.phone ? <a href={`tel:${fu.phone.replace(/\s/g, "")}`} className="text-teal-700 underline">{fu.phone}</a> : "Not given yet"}</Answer>{/* phone (tap to call), if given. */}
              </div>{/* End of the columns. */}
              <SubHeading>{fu.kind === "family" ? "Learners" : "Learner"}</SubHeading>{/* A heading: */}
              <ul className="space-y-1 text-sm">{/* the learners and their stages: */}
                {fu.students.map((st) => <li key={st.id}><TextLink href={`/students/${st.id}/progress`}>{studentLine(st)}</TextLink></li>)}{/* each one, opening their page, */}
                {fu.students.length === 0 && <li className="text-zinc-500">No learners added yet. You may like to help them add each learner when you call.</li>}{/* or a note that there are none yet. */}
              </ul>{/* End of the learners. */}
            </Card>{/* End of the profile card. */}
            <Card title="Follow-up" description="Set Contacted once you have been in touch, or Closed if they do not go ahead. Followed-up profiles leave this list 12 months after they were last saved.">{/* the follow-up card: */}
              <FollowUpForm accountId={fu.account_id} status={fu.status} />{/* the status form. */}
            </Card>{/* End of the follow-up card. */}
            {fu.students.length > 0 && ( // With learners:
              <Card title="Learner notes" description="Notes about each learner, kept on their profile. Choose Admins only, or Tutors and admins so their tutor sees them once matched. Families do not see these notes in the app.">{/* the notes card: */}
                <div className="space-y-4">{/* (a group:) */}
                  {fu.students.map((st) => ( // For each learner:
                    <details key={st.id} className="rounded-lg border border-zinc-200 p-3">{/* a fold-out box: */}
                      <summary className="cursor-pointer text-sm font-medium">Add a note about {st.name}</summary>{/* its title, */}
                      <div className="mt-3"><LearnerNoteForm studentId={st.id} /></div>{/* and the add form. */}
                    </details> // End of the box.
                  ))}{/* End of the learners. */}
                  <LearnerNotes notes={notes.map((n) => ({ ...n, body: `${nameOf(n.student_id)}: ${n.body}` }))} canRemove={() => true} back={`/admin/enquiries?profile=${fu.account_id}`} />{/* the notes, each starting with the learner's name. */}
                </div>{/* End of the group. */}
              </Card> // End of the notes card.
            )}{/* End of the notes part. */}
          </> // End of the group.
        )}{/* End of the choice. */}
      </DashboardFrame> // End of the frame.
    ); // End of what's shown.
  } // End of the open profile.

  // The list.
  const { data } = await supabase // Reads the enquiries:
    .from("tutoring_enquiries") // from the enquiries table,
    .select("id, created_at, first_name, last_name, suburb, learners, start_when, status") // with what the list needs,
    .in("status", filter.statuses) // in the chosen statuses,
    .order("created_at", { ascending: false }) // newest first,
    .limit(200); // at most 200.
  const enquiries = (data ?? []) as Pick<Enquiry, "id" | "created_at" | "first_name" | "last_name" | "suburb" | "learners" | "start_when" | "status">[]; // The enquiries listed.
  const linkedIds = enquiries.filter((e) => e.status === "joined" || e.status === "closed").map((e) => e.id); // The ones that may have a profile.
  const [stagesRes, profilesRes] = await Promise.all([ // Reads, at the same time:
    linkedIds.length ? supabase.rpc("tutoring_enquiry_stages", { p_ids: linkedIds }) : null, // the matching stage of each connected enquiry,
    supabase.rpc("profile_follow_ups_list", { p_statuses: filter.statuses.filter((st) => st !== "joined") }), // and new profiles made without an enquiry, in the chosen statuses.
  ]); // End of the reads.
  const stageOf = new Map(((stagesRes?.data ?? []) as { enquiry_id: string; stage: string }[]).map((r) => [r.enquiry_id, r.stage])); // Each connected enquiry's stage.
  const profiles = (profilesRes.data ?? []) as FollowUpRow[]; // The new profiles.
  // One list of rows, enquiries and new profiles together, newest first.
  const list = [ // The rows:
    ...enquiries.map((e) => ({ key: e.id, href: `/admin/enquiries?id=${e.id}`, when: e.created_at, name: `${e.first_name} ${e.last_name}`, suburb: e.suburb, learners: e.learners.map((l) => `${l.first_name} (${l.year_level})`).join(", "), start: START_WHEN_NAMES[e.start_when] ?? e.start_when, status: statusWords(e.status, stageOf.get(e.id)) })), // each enquiry,
    ...profiles.map((f) => ({ key: f.account_id, href: `/admin/enquiries?profile=${f.account_id}`, when: f.created_at, name: f.full_name, suburb: "Profile, no form", learners: f.learners ?? "None added yet", start: "", status: statusWords(f.status, f.stage) })), // and each new profile.
  ].sort((a, b) => b.when.localeCompare(a.when)); // Newest first.

  return ( // Shows:
    <DashboardFrame role="admin" roles={viewer.roles} current="enquiries">{/* the dashboard frame, */}
      <Card title="Tutoring enquiries" description="Enquiries from the public Register tutoring interest form, and new profiles made without one. Open one to see the details, contact the family, and record where it is up to. Once they have a profile, the status shows their matching stage by itself.">{/* the list card: */}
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
            {list.map((e) => ( // for each enquiry or new profile:
              <tr key={e.key}>{/* a row: */}
                <td className="whitespace-nowrap">{shortDate(e.when)}</td>{/* when it was sent (or the profile made), */}
                <td>{e.name}</td>{/* the contact's name, */}
                <td>{e.suburb}</td>{/* their suburb (or that it is a profile with no form), */}
                <td>{e.learners}</td>{/* each learner and year level, */}
                <td className="whitespace-nowrap">{e.start}</td>{/* when they would like to start, */}
                <td>{e.status}</td>{/* where it is up to (with the matching stage once they have a profile), */}
                <td className="text-right"><TextLink href={e.href}>Open</TextLink></td>{/* and a link to open it. */}
              </tr> // End of the row.
            ))}{/* End of the rows loop. */}
          </Table> // End of the table.
        )}{/* End of the choice. */}
        <p className="mt-4 text-xs text-zinc-500">Share the public form with families: <span className="font-medium">app.clgtutoring.com/interest</span> (add <span className="font-medium">?from=facebook</span> or a similar tag to see which post people came from). Enquiries are deleted 12 months after they were last saved.</p>{/* Where to send families, the tag tip, and the keeping period. */}
      </Card>{/* End of the list card. */}
    </DashboardFrame> // End of the frame.
  ); // End of what's shown.
} // End of TutoringEnquiriesPage.
