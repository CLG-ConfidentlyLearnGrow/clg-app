// Summary: the Check queue page for the owner and operations admins (Carla,
// 3 Dec 2026: "your check queue for term reviews and end-of-year reports").
// It shows, in one place:
//   * every term review and end-of-year report waiting to be checked,
//     oldest first, with how long it has waited, the goals, the words and
//     the approve or send back form;
//   * reviews sent back and waiting for the tutor to change them.
// Families see a review only once it is approved; the database enforces
// that. See docs/features/term-reviews.md.
//
import { DashboardFrame } from "@/components/dashboard-frame"; // The dashboard tabs and side menu around the page.
import { Card, Empty, TextLink } from "@/components/ui"; // Shared page parts: card, empty note and link.
import { FULL_ADMIN, requireAdminLevel } from "@/lib/auth"; // The owner-and-operations group, and the admin check.
import { shortDate } from "@/lib/scheduling"; // Dates in short form.
import { createClient } from "@/lib/supabase/server"; // Connects to the database as the signed-in person.
import { CheckTermReviewForm } from "@/app/students/[id]/progress/forms"; // The approve or send back form.
import { REVIEW_FIELDS, ReviewGoals, ReviewText, reviewTitle, type Review } from "@/app/students/[id]/progress/term-review"; // The review fields, goals table, words, name and type.

// A review with the student's and tutor's names, and when it was sent.
type QueueReview = Review & { student_id: string; submitted_at: string | null; student: { full_name: string } | null; tutor: { account: { full_name: string } | null } | null }; // (the shape)

// How long ago something was sent, in plain words ("today", "1 day", "3 days").
function waited(sentAt: string | null): string { // Takes when it was sent.
  if (!sentAt) return "not known"; // No time recorded: says so.
  const days = Math.floor((Date.now() - Date.parse(sentAt)) / 86400000); // Whole days since then.
  return days <= 0 ? "sent today" : days === 1 ? "waiting 1 day" : `waiting ${days} days`; // The words.
} // End of waited.

// The page itself.
export default async function CheckQueuePage() { // No inputs.
  const viewer = await requireAdminLevel(FULL_ADMIN); // Must be the owner or an operations admin.
  const supabase = await createClient(); // Connects to the database.
  const fields = `${REVIEW_FIELDS}, student_id, submitted_at, student:students(full_name), tutor:tutor_profiles(account:accounts(full_name))`; // The fields to read, with names.
  const [waitingRes, returnedRes] = await Promise.all([ // Reads two lists at once:
    supabase.from("term_reviews").select(fields).eq("status", "submitted").order("submitted_at", { ascending: true }).limit(100), // reviews waiting to be checked, oldest first,
    supabase.from("term_reviews").select(fields).eq("status", "returned").order("term_ends_on", { ascending: true }).limit(100), // and reviews sent back to the tutor.
  ]); // End of the reads.
  const waiting = (waitingRes.data ?? []) as unknown as QueueReview[]; // The reviews waiting.
  const returned = (returnedRes.data ?? []) as unknown as QueueReview[]; // The reviews sent back.

  return ( // Shows:
    <DashboardFrame role="admin" roles={viewer.roles} current="check-queue">{/* the dashboard frame, with Check queue open: */}
      <p className="text-sm text-zinc-600">{/* a short explanation: */}
        Term reviews and end-of-year reports waiting for you, oldest first. Check each one before the family sees it: is it
        written to the family, honest about progress, and clear about what comes next? Approve it, or send it back with what
        to change.{/* what the page is for, and what to check. */}
      </p>{/* End of the explanation. */}

      <Card title={`Waiting to be checked (${waiting.length})`}>{/* the queue: */}
        {waiting.length === 0 ? ( // If none are waiting:
          <Empty>Nothing to check right now.</Empty> // says so.
        ) : ( // Otherwise:
          <ul className="space-y-10">{/* a list: */}
            {waiting.map((r) => ( // for each review:
              <li key={r.id}>{/* a list item: */}
                <p className="mb-3 font-medium">{/* a line: */}
                  <TextLink href={`/students/${r.student_id}/progress`}>{r.student?.full_name ?? "Student"}</TextLink>{/* a link to the student's progress, */}
                  <span className="font-normal text-zinc-600">{/* grey details: */}
                    {" "}· {reviewTitle(r)}{/* what it is (term review or end-of-year report), */}
                    {r.tutor?.account?.full_name && ` · ${r.tutor.account.full_name}`}{/* the tutor, */}
                    {" "}· {waited(r.submitted_at)}{/* and how long it has waited. */}
                  </span>{/* End of the details. */}
                </p>{/* End of the line. */}
                <ReviewGoals reviewId={r.id} />{/* The goals table, */}
                <div className="my-4">{/* a block: */}
                  <ReviewText review={r} />{/* the review's words. */}
                </div>{/* End of the block. */}
                <CheckTermReviewForm reviewId={r.id} />{/* The approve or send back form. */}
              </li> // End of the list item.
            ))}{/* End of the loop. */}
          </ul> // End of the list.
        )}{/* End of the choice. */}
      </Card>{/* End of the card. */}

      <Card collapsible defaultOpen={returned.length > 0} title={`Sent back, waiting for the tutor (${returned.length})`}>{/* reviews sent back: */}
        {returned.length === 0 ? ( // If none:
          <Empty>None.</Empty> // says so.
        ) : ( // Otherwise:
          <ul className="divide-y divide-zinc-100 text-sm">{/* a list: */}
            {returned.map((r) => ( // for each review:
              <li key={r.id} className="py-3 first:pt-0">{/* a list item: */}
                <p className="font-medium">{/* a line: */}
                  <TextLink href={`/students/${r.student_id}/progress`}>{r.student?.full_name ?? "Student"}</TextLink>{/* a link to the student's progress, */}
                  <span className="font-normal text-zinc-600">{/* grey details: */}
                    {" "}· {reviewTitle(r)}{r.tutor?.account?.full_name && ` · ${r.tutor.account.full_name}`} · term ends {shortDate(r.term_ends_on)}{/* what it is, the tutor and when the term ends. */}
                  </span>{/* End of the details. */}
                </p>{/* End of the line. */}
                {r.returned_reason && <p className="mt-1 text-zinc-700">What to change: {r.returned_reason}</p>}{/* What CLG asked for. */}
              </li> // End of the list item.
            ))}{/* End of the loop. */}
          </ul> // End of the list.
        )}{/* End of the choice. */}
      </Card>{/* End of the card. */}
    </DashboardFrame> // End of the frame.
  ); // End of what is shown.
} // End of CheckQueuePage.
