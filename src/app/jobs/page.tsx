// Summary: the short, public "Apply for a job" link (app.clgtutoring.com/jobs,
// Carla 12 Dec 2026). Adverts point here, so the link never has to change.
// It opens the "Apply to work with CLG" page, where people choose tutoring,
// admin, or both (Carla, 27 Dec 2026). See docs/features/tutoring-enquiries.md.
//
import { redirect } from "next/navigation"; // Sends the browser to another page.

// Sends visitors straight to the job application page.
export default function JobsPage() {
  redirect("/apply"); // Opens the "Apply to work with CLG" page.
} // End of JobsPage.
