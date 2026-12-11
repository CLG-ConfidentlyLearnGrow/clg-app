// Summary: the short, public "Apply for a job" link (app.clgtutoring.com/jobs,
// Carla 12 Dec 2026). Adverts point here, so the link never has to change.
// For now every job application is a tutoring application, so it opens the
// "Apply to tutor" page. When admin job applications are added (thread "Add
// employee applications for admin and tutoring"), this page can let people
// choose the kind of job instead. See docs/features/tutoring-enquiries.md.
//
import { redirect } from "next/navigation"; // Sends the browser to another page.

// Sends visitors straight to the job application page.
export default function JobsPage() {
  redirect("/apply"); // Opens the "Apply to tutor" page.
} // End of JobsPage.
