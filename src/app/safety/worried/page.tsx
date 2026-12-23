// Summary: the "Help, I am worried" page (Carla's notes, 21 Dec 2026; the
// Child Safe Policy, section 8, promises students a "Help, I am worried"
// button in the app at all times, with simple words and pictures). Learners
// reach it from the red button at the top of every page. It gives four
// simple ways to get help, biggest first: call 000, call Kids Helpline, tell
// a trusted adult, and tell CLG (the form on the Child safety page). It
// also links to "Your rights at CLG". Anyone signed in can open it.
//
import Link from "next/link"; // Next.js link tag (moves between pages without reloading).
import type { ReactNode } from "react"; // The type for "anything that can be shown".
import { RightsPictureIcon } from "@/components/rights-picture"; // The simple pictures beside each way to get help.
import { Page } from "@/components/ui"; // The page frame.
import { requireViewer } from "@/lib/auth"; // Makes sure someone is signed in.
import type { RightsPicture } from "@/lib/child-rights"; // The names of the pictures.
import { KIDS_HELPLINE } from "@/lib/child-rights"; // Kids Helpline's number and website.
import { telHref } from "@/lib/child-safety"; // Turns a phone number into a link that dials it.

// One way to get help, shown as a large box with a picture.
function Way({ picture, red, title, children }: { picture: RightsPicture; red?: boolean; title: string; children: ReactNode }) { // Takes the picture, whether it is urgent, the title and the words.
  return ( // Shows:
    <section className={`flex items-start gap-4 rounded-2xl border-2 p-5 ${red ? "border-red-700 bg-red-50 text-red-950" : "border-zinc-200 bg-white"}`}>{/* a box (thick red for the urgent one): */}
      <RightsPictureIcon name={picture} tone={red ? "red" : "teal"} />{/* its picture, */}
      <div className="space-y-2">{/* and its words: */}
        <h2 className="text-lg font-bold">{title}</h2>{/* the title, */}
        {children}{/* and what to do. */}
      </div>{/* End of the words. */}
    </section> // End of the box.
  ); // End of what is shown.
} // End of Way.

// The look of a big call button.
const callButton = "inline-flex items-center rounded-full px-6 py-3 text-xl font-bold text-white shadow-md transition"; // round, large and bold.

// Shows the page.
export default async function WorriedPage() { // No inputs.
  await requireViewer(); // Makes sure someone is signed in.
  return ( // Shows:
    <Page title="Help, I am worried" intro="If something does not feel right, you can get help. It is never your fault, and you will not be in trouble for telling.">{/* the page: */}
      <Way picture="phone" red title="In danger right now? Call 000.">{/* 1. the emergency box: */}
        <p className="text-base">If you or someone else could be hurt right now, call Triple Zero.</p>{/* when to call, */}
        <a href="tel:000" className={`${callButton} bg-red-700 hover:bg-red-800`}>Call 000</a>{/* the call button. */}
      </Way>{/* End of the emergency box. */}
      <Way picture="speech" title="Talk to someone now, free, any time">{/* 2. Kids Helpline: */}
        <p className="text-base">Kids Helpline is for anyone aged 5 to 25. You do not have to give your name.</p>{/* who it is for, */}
        <div className="flex flex-wrap items-center gap-3">{/* the two ways to reach it: */}
          <a href={telHref(KIDS_HELPLINE.number)} className={`${callButton} bg-teal-700 hover:bg-teal-800`}>Call {KIDS_HELPLINE.number}</a>{/* call, */}
          <a href={KIDS_HELPLINE.web} target="_blank" rel="noreferrer" className="font-medium text-teal-800 underline underline-offset-4">Or chat online at kidshelpline.com.au</a>{/* or chat online. */}
        </div>{/* End of the ways. */}
      </Way>{/* End of Kids Helpline. */}
      <Way picture="people" title="Tell a grown-up you trust">{/* 3. a trusted adult: */}
        <p className="text-base">A parent, carer, teacher or another adult you trust can help you and tell CLG for you.</p>{/* who, */}
      </Way>{/* End of the trusted adult box. */}
      <Way picture="shield" title="Tell CLG">{/* 4. CLG: */}
        <p className="text-base">{/* how: */}
          Use the form on the Child safety page. It goes to CLG&apos;s Child Safety Officer, who will help. If it is about
          someone who works for CLG, they will never see it.{/* where it goes and the promise, */}
        </p>{/* End of the words. */}
        <Link href="/safety" className="inline-flex items-center rounded-lg border border-brand bg-brand px-4 py-2 text-base font-medium text-white hover:opacity-90">Tell CLG</Link>{/* the button to the form. */}
      </Way>{/* End of the CLG box. */}
      <p className="text-sm">{/* a last line: */}
        <Link href="/safety/your-rights" className="font-medium text-teal-800 underline underline-offset-4">Read about your rights at CLG</Link>{/* a link to the rights page, */}
        {" "}and what your tutor should and should not do.{/* and what it covers. */}
      </p>{/* End of the line. */}
    </Page> // End of the page.
  ); // End of what is shown.
} // End of WorriedPage.
