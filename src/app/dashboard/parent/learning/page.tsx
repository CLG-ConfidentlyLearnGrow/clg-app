// Summary: one child's learning page on the Family dashboard (Carla, 21 Dec
// 2026). Children under 16 do not have their own login, so the Family side
// menu has one item per child, such as "John's learning" and "Maddie's
// learning". Each opens this page for that child: new updates from their
// tutors, their steps for this week, their tutors, and links to their
// progress page and the Student Success Program. It is the same view a
// student with their own login sees on "Your learning", but for the child.
// Only a parent or carer linked to the child can open it; the database's
// access rules check this again on every read.
//
import { notFound, redirect } from "next/navigation"; // Shows "not found", or sends the person to another page.
import { Card, Empty, TextLink } from "@/components/ui"; // Shared page parts: a card, an empty-state line and a text link.
import { DashboardFrame } from "@/components/dashboard-frame"; // The dashboard tabs and side menu around the page.
import { childLearningId } from "@/lib/dashboard-menu"; // The side-menu id of a child's learning item (so the right item shows as open).
import { requireFamilyAgreement } from "@/lib/consent"; // Sends the person to agree to the family terms first if they have not.
import { requireViewer } from "@/lib/auth"; // Gets the signed-in person (or sends them to sign in).
import { createClient } from "@/lib/supabase/server"; // Connects to the database as the signed-in person.
import { addDays, localToday } from "@/lib/scheduling"; // Date helpers: add days, and today's date.
import { StepRow, type Step } from "@/app/students/[id]/progress/roadmap"; // One roadmap step row, and the step type.
import { SspFamilyBox } from "../../ssp-family"; // The Student Success Program box for the child.
import { NewUpdates, TutorList, type Assignment } from "../../shared"; // Shared dashboard parts: new updates, the tutor list, and a tutor assignment's shape.

// A child id must look like a database id before it is used in a read.
const ID_PATTERN = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i; // The shape of an id.

export default async function ChildLearningPage({ searchParams }: PageProps<"/dashboard/parent/learning">) { // The page itself (reads the address's settings).
  const viewer = await requireViewer(); // The signed-in person.
  await requireFamilyAgreement(viewer); // Makes sure they have agreed to the family terms.
  if (!viewer.roles.includes("parent")) redirect("/dashboard"); // Not on a Family profile: sends them to their main dashboard.
  const params = await searchParams; // The address's settings.
  const childId = typeof params.child === "string" && ID_PATTERN.test(params.child) ? params.child : null; // The child's id, if it looks right.
  if (!childId) redirect("/dashboard/parent?section=children"); // No child chosen: sends them to Your children.

  const supabase = await createClient(); // Connects to the database.
  const today = localToday(); // Today's date.
  const [link, child, tutors, stepsRes, onHold] = await Promise.all([ // Reads five things at once:
    supabase.from("parent_student_links").select("can_manage, verified_at").eq("parent_id", viewer.id).eq("student_id", childId).maybeSingle(), // this person's own link to the child (only their own children, even for an admin or tutor),
    supabase.from("students").select("id, full_name").eq("id", childId).maybeSingle(), // the child's name,
    supabase.from("tutor_assignments").select("id, subject, student_id, tutor:tutor_profiles(bio, account:accounts(full_name))").eq("student_id", childId), // the child's tutors (just this child),
    supabase // the child's steps:
      .from("roadmap_steps") // from roadmap_steps,
      .select("id, target_id, title, due_on, source, done_at, created_by") // these details,
      .eq("student_id", childId) // for this child,
      .is("done_at", null) // not yet done,
      .lte("due_on", addDays(today, 7)) // due within a week (or overdue),
      .order("due_on") // soonest first,
      .limit(10), // up to 10.
    supabase.rpc("my_support_on_hold"), // and whether the family's sessions are on hold (billing).
  ]); // End of the reads.
  if (!link.data || !child.data) notFound(); // Not their own child (or no such child): shows "not found", giving nothing away.

  const firstName = child.data.full_name.split(" ")[0]; // The child's first name, for friendlier wording (the page heading comes from the side menu, e.g. "John's learning").
  const steps = (stepsRes.data ?? []) as Step[]; // The steps due soon.
  const assignments = (tutors.data ?? []) as unknown as Assignment[]; // The tutors.
  const canPlan = link.data.can_manage === true; // Whether this parent may tick the child's steps (a parent who manages the child, as on the progress page).

  return ( // Shows:
    <DashboardFrame role="parent" roles={viewer.roles} current={childLearningId(childId)}>{/* the dashboard tabs and Family menu, on this child's learning item: */}
      {onHold.data === true && ( // If the family's sessions are on hold:
        <Card title="Sessions on hold">{/* a card: */}
          <p className="text-sm">Your family&apos;s sessions are on hold because an invoice is overdue. They start again as soon as it is paid. The person who pays can do this in Billing, or contact CLG.</p>{/* saying why, and who can fix it. */}
        </Card> // End of the card.
      )}{/* End of the on-hold card. */}
      {!link.data.verified_at ? ( // If CLG has not checked the child's details yet:
        <Card title="CLG is checking the details">{/* a card: */}
          <p className="text-sm">CLG is checking {firstName}&apos;s details. Once that is done and a tutor is matched, {firstName}&apos;s updates, steps and progress show here.</p>{/* saying what happens next. */}
        </Card> // End of the card.
      ) : ( // Otherwise, the child's learning:
        <>{/* (a group) */}
          <NewUpdates studentIds={[childId]} />{/* New updates from the child's tutors, */}
          {steps.length > 0 && ( // if they have steps this week:
            <Card title={`${firstName}'s steps this week`}>{/* a card: */}
              <ul className="space-y-1.5">{/* a list: */}
                {steps.map((s) => ( // for each step:
                  <StepRow key={s.id} step={s} studentId={childId} today={today} canPlan={canPlan} canRemove={false} /> // its row (a managing parent can tick it, nobody here can remove it).
                ))}{/* End of the loop. */}
              </ul>{/* End of the list. */}
            </Card> // End of the card.
          )}{/* End of this part. */}
          <Card title={`${firstName}'s tutors`}>{/* the tutors card: */}
            {assignments.length === 0 ? <Empty>No tutor yet.</Empty> : <TutorList assignments={assignments} />}{/* none yet, or the list of tutors. */}
          </Card>{/* End of the card. */}
          <Card title="Next step and progress">{/* the progress card: */}
            <TextLink href={`/students/${childId}/progress?view=family`}>Open {firstName}&apos;s progress page</TextLink>{/* a link to the child's progress page. */}
          </Card>{/* End of the card. */}
          <SspFamilyBox studentId={childId} name={firstName} inCard />{/* The Student Success Program card (shown only when the family may ask, or already asked). */}
        </> // End of the group.
      )}{/* End of the child's learning. */}
    </DashboardFrame> // End of the dashboard frame.
  ); // End of what's shown.
} // End of ChildLearningPage.
