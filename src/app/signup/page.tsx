// Summary: the sign-up page for parents and students aged 16 or over.
//
import { Card, Page, TextLink } from "@/components/ui"; // The page frame, card and link styles.
import { SignupForm } from "./signup-form"; // The sign-up form itself.

// Shows the sign-up page.
export default function SignupPage() {
  return ( // Shows:
    <Page title="Create a profile">{/* a page titled "Create a profile" (Carla, 12 Dec 2026), */}
      <Card>{/* with a card: */}
        <p className="mb-4 text-sm text-zinc-600">{/* a short note: */}
          Families (parents and carers), and students aged 16 or over, can create a profile here straight away. Not ready yet? <TextLink href="/interest">Register tutoring interest</TextLink> instead, with no account needed. Students under 16 use CLG through a family account. Tutors and admins join using the invitation link CLG emails them. Want to work with CLG? <TextLink href="/jobs">Apply for a job</TextLink>.{/* who can sign up here, the interest form for people not ready yet, how others join, and where to apply for a job. */}
        </p>{/* End of the note. */}
        <SignupForm />{/* The sign-up form. */}
        <p className="mt-4 text-sm">{/* A small line: */}
          Already have a profile? <TextLink href="/login">Sign in</TextLink>{/* with a link to sign in instead. */}
        </p>{/* End of the line. */}
      </Card>{/* End of the card. */}
    </Page> // End of the page.
  ); // End of what's shown.
} // End of SignupPage.
