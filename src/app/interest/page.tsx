// Summary: the public "Register tutoring interest" page (Carla, 12 Dec 2026).
// Anyone can open it without signing in or creating an account. It replaces
// the old Typeform enquiry form: it says what happens next and how the
// information is handled (the APP 5 collection notice), then shows the
// short form. Adverts can add "?from=facebook" (or similar) to the link so
// CLG can see which post people came from. See docs/features/tutoring-enquiries.md.
//
import type { Metadata } from "next"; // The type for the page's title settings.
import { connection } from "next/server"; // Makes the page build fresh for each visit (so the form's time stamp is current).
import { Card, Page, TextLink } from "@/components/ui"; // The page frame, cards and link style.
import { makeFormStamp } from "@/lib/apply-token"; // Makes the signed "form opened at" stamp (spam check).
import { InterestForm } from "./interest-form"; // The form itself.

// The browser tab's title.
export const metadata: Metadata = { title: "Register tutoring interest with CLG" };

// Shows the page.
export default async function InterestPage({ searchParams }: PageProps<"/interest">) {
  await connection(); // Waits for a real visit, so the stamp below is made now (not when the app was built).
  const started = makeFormStamp(); // The signed "form opened at" stamp.
  const { from } = await searchParams; // Reads the advert tag from the address, if any.
  const source = typeof from === "string" && /^[a-z0-9_-]{1,40}$/i.test(from) ? from.toLowerCase() : ""; // Keeps it only if it is a short plain tag.
  return ( // Shows:
    <Page // the page:
      title="Register tutoring interest" // its heading,
      intro="Tell us a little about who would like tutoring, and the CLG team will be in touch to talk about what would help most. It takes about 3 minutes, and you do not need an account." // and its introduction.
    >{/* (end of the page settings) */}
      <Card title="What happens next">{/* A card on the steps: */}
        <ol className="list-decimal space-y-1 pl-5 text-sm text-zinc-700">{/* numbered steps: */}
          <li>You send this short form.</li>{/* step 1, */}
          <li>A member of the CLG team contacts you, usually within two business days, to talk about goals, times and the options that suit.</li>{/* step 2, */}
          <li>When you are ready, you create your profile in the CLG app, and we match each learner with a suitable tutor.</li>{/* step 3. */}
        </ol>{/* End of the steps. */}
        <p className="mt-3 text-sm text-zinc-600">{/* A line: */}
          Already decided? You can <TextLink href="/signup">create your profile</TextLink> straight away instead.{/* the profile link for people who are ready. */}
        </p>{/* End of the line. */}
      </Card>{/* End of the card. */}
      <Card title="Your information">{/* A card with the collection notice (APP 5): */}
        <p className="text-sm text-zinc-700">{/* a paragraph: */}
          CLG Tutoring collects these details to reply to your enquiry and talk with you about tutoring. We ask only for what we need now: your contact details, your suburb, each learner&apos;s first name, year level, subjects and educational goal, and, if someone referred you, their name (only to thank them). Only CLG&apos;s admin team can see your enquiry. The app stores it in Sydney, Australia. We do not sell it or share it outside CLG, except with the services that run the app and send its emails (listed in our privacy policy). If you do not go ahead, we delete it 12 months after we last update it. We only email you news and offers if you tick the box to ask for them. You can ask to see or correct your information at any time. Read our <TextLink href="/privacy">privacy policy</TextLink> for more, including how to make a complaint.{/* why it is collected, what, who sees it, where it is stored, how long, marketing, and the policy link. */}
        </p>{/* End of the paragraph. */}
      </Card>{/* End of the card. */}
      <Card title="Your enquiry">{/* The form's card: */}
        <InterestForm started={started} source={source} />{/* the form. */}
      </Card>{/* End of the card. */}
    </Page> // End of the page.
  ); // End of what's shown.
} // End of InterestPage.
