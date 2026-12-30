// Summary: CLG's privacy policy page.
//
import { Card, Page, TextLink } from "@/components/ui"; // The card, page frame and link style.
import { POLICY_VERSION } from "@/lib/forms"; // The current version of the policies.
import { BackLink } from "@/components/back-link"; // A link back to the page the person came from.

// CLG's privacy notice, written to meet the notice rules of Australia (APP 1
// and APP 5), New Zealand (IPP 3 and 3A), the UK and EU (GDPR Articles 13
// and 14), Canada (PIPEDA, Quebec Law 25) and the US (COPPA). Draft until a
// lawyer has reviewed it. Bump POLICY_VERSION in src/lib/forms.ts when the
// wording changes: everyone is then asked to agree again.
// See docs/features/privacy-laws-baseline.md.

// CLG's privacy email, set in Vercel as NEXT_PUBLIC_PRIVACY_EMAIL.
const PRIVACY_EMAIL = process.env.NEXT_PUBLIC_PRIVACY_EMAIL?.trim() || null; // The privacy email, if set.

const SERVICES = [ // The outside services CLG uses, what each does and where:
  { name: "Supabase", does: "Stores the app's information and files", where: "Sydney, Australia" }, // Supabase,
  { name: "Vercel", does: "Runs the app's web pages", where: "Sydney, Australia (company in the United States)" }, // Vercel,
  { name: "Resend", does: "Sends the app's emails (your email address and the short message only)", where: "United States" }, // Resend,
  { name: "Stripe", does: "Takes payments (card or bank details go straight to Stripe; CLG never sees them)", where: "Australia and the United States" }, // Stripe,
  { name: "Xero", does: "Invoices and accounts (names, emails, invoice lines)", where: "Australia, New Zealand and the United States" }, // Xero,
  { name: "Microsoft 365", does: "Teams links for online sessions, and CLG's email", where: "Australia" }, // Microsoft 365,
  { name: "Pop-up notification services (Apple, Google, Microsoft or Mozilla)", does: "Only if you turn on pop-up notifications: your browser's own notification service delivers each pop-up to your device. Each pop-up is encrypted so only your device can read it, and pop-ups never include names or details, only the kind of notice", where: "May be outside Australia (mostly the United States)" }, // Pop-up notifications (Carla approved 20 Nov 2026): the browser maker's push service carries encrypted pop-ups with no personal details.
  { name: "OpenStreetMap", does: "Finds the map point of an address you save for travel distances (only the address is sent, never your name or contact details), and shows the map pictures on CLG staff's travel map (no personal details are sent)", where: "Run by the OpenStreetMap Foundation, outside Australia (United Kingdom and Europe)" }, // OpenStreetMap (Carla, 16 Nov 2026): address search and map pictures, no contract, so only the address is sent.
]; // End of the list.

// Shows the privacy policy.
export default function PrivacyPage() {
  return ( // Shows:
    <Page title="Privacy policy" intro="How CLG Tutoring looks after information about you and your children.">{/* a page titled "Privacy policy": */}
      <div className="official-doc">{/* justified text, as for every official document (Carla, 21 Dec 2026; tables stay left-aligned): */}
      <p className="mb-4 text-sm">{/* a line: */}
        <BackLink />{/* with a back link. */}
      </p>{/* End of the line. */}
      <Card>{/* A card: */}
        <p className="text-sm text-zinc-500">{/* a grey line: */}
          Draft version {POLICY_VERSION}. This draft is being reviewed by a lawyer before CLG works with families outside
          Australia.{/* the draft version and lawyer review. */}
        </p>{/* End of the line. */}
      </Card>{/* End of the card. */}

      <Card title="For children and teenagers">{/* A card for children and teenagers: */}
        <ul className="list-disc space-y-2 pl-5 text-sm">{/* a bulleted list: */}
          <li>CLG keeps your name, school, year level and notes about your learning, so your tutor can help you.</li>{/* what CLG keeps, */}
          <li>Your parent or carer usually gives us this information and agrees for you. We ask them again every year.</li>{/* who gives it, */}
          <li>Only you, your parent or carer, your tutor and a few CLG staff can see it.</li>{/* who can see it, */}
          <li>We never sell it, never use it for ads and never share it to make money.</li>{/* what CLG never does, */}
          <li>You can ask us to show you, fix or delete it, whatever your age. Ask your parent or carer, ask us in the help chat, or email us. If you are 15 or over and have your own login, you can ask on your Your privacy page.</li>{/* how to ask about it (any age can ask, Carla 30 Dec 2026), */}
          <li>If something worries you, tell a parent, a teacher or CLG. You can also call Kids Helpline on 1800 55 1800.</li>{/* and where to get help. */}
        </ul>{/* End of the list. */}
      </Card>{/* End of the card. */}

      <Card title="Who we are and how to reach us">{/* A card on who CLG is: */}
        <p className="text-sm">{/* a line: */}
          CLG Tutoring, South Australia. CLG&apos;s privacy officer is the owner, Carla. Contact
          her through <TextLink href="/my-privacy">Your privacy</TextLink> in the app{/* how to contact the privacy officer, */}
          {PRIVACY_EMAIL ? ( // if there's a privacy email:
            <>{/* (a group:) */}
              , or by email at <a href={`mailto:${PRIVACY_EMAIL}`} className="underline">{PRIVACY_EMAIL}</a>{/* the email address as a link, */}
            </> // (end of the group)
          ) : null}{/* otherwise nothing. */}
          . CLG follows the Australian Privacy Act in full, even though small businesses can be exempt.{/* and that CLG follows the Privacy Act in full. */}
        </p>{/* End of the line. */}
      </Card>{/* End of the card. */}

      <Card title="What we collect, and why">{/* A card on what's collected and why: */}
        <ul className="list-disc space-y-2 pl-5 text-sm">{/* a bulleted list: */}
          <li>{/* point: */}
            <strong>Parents and adult learners:</strong> name, email, phone, address for in-person sessions, payment
            arrangements and invoices. To provide and bill for support.{/* parents and adult learners. */}
          </li>{/* (end of point) */}
          <li>{/* Point: */}
            <strong>Students:</strong> name, date of birth, state, school, year level, subjects, goals, session notes,
            progress and work samples, and any learning needs you choose to share. To match a suitable tutor and teach well.{/* students. */}
          </li>{/* (end of point) */}
          <li>{/* Point: */}
            <strong>Tutors and staff:</strong> contact details, child safety checks and their expiry dates, subjects,
            availability, pay rates and hours, and training records, including how many minutes each paid training module took (only the minutes, recorded while the module is open). To meet child safety law, keep training current and pay staff.{/* tutors and staff. */}
          </li>{/* (end of point) */}
          <li>{/* Point (Carla, 16 Nov 2026): */}
            <strong>People applying to tutor:</strong> contact details, state and suburb, subjects, availability,
            qualifications, experience, child safety check details, two referees&apos; contact details, a short statement
            and an optional CV. To decide whether to offer a tutoring role, including contacting referees and verifying
            checks. Only CLG&apos;s owner and operations staff can see applications.{/* people applying to tutor. */}
          </li>{/* (end of point) */}
          <li>{/* Point (Carla, 12 Dec 2026): */}
            <strong>People who register interest in tutoring:</strong> the contact person&apos;s name, email, phone, state and
            suburb; each learner&apos;s first name, year level, subjects and educational goal; when they would like to start
            and what they are interested in; and how they heard about CLG, including the name of the person who referred
            them if they choose to give it (only to thank that person). To reply to the enquiry and talk about tutoring. No
            account is needed, and only CLG&apos;s admin team can see enquiries. News and offers are emailed only to people
            who ask for them. If you later create a profile with the same email address, your enquiry is connected to it,
            and notes CLG staff wrote about each learner move onto that learner&apos;s record, so you do not have to tell us
            the same things twice. Those notes are seen only by CLG&apos;s admin team and, where marked, the learner&apos;s
            current tutors. You can ask to see them at any time.{/* people who register interest (form changes, Carla 30 Dec 2026; enquiries connect to profiles, Carla 30 Dec 2026). */}
          </li>{/* (end of point) */}
          <li>{/* Point (Carla, 16 Nov 2026; who can read chats made plain, 21 Dec 2026): */}
            <strong>Help chat:</strong> the questions you ask CLG and CLG&apos;s answers, with who wrote them and when. To
            answer your questions, keep a record of what was agreed, and keep children safe. The people in the chat and the
            CLG staff who answer that kind of question can read it, and CLG&apos;s owner and operations staff can read every
            chat, including chats with tutors and chats with students aged 18 and over. Every message is also checked
            for words that may point to a risk to a child (see below). Emails about a chat only say there is a new
            message.{/* the help chat. */}
          </li>{/* (end of point) */}
          <li>{/* Point: */}
            <strong>Security records:</strong> sign-in times, failed sign-ins and an activity log of who changed what (not
            the content). To keep accounts safe and investigate problems.{/* security records. */}
          </li>{/* (end of point) */}
          <li>{/* Point: */}
            <strong>Location:</strong> only tutors, only when signing on to an in-person session, asked each time. Only the
            result (at the session or not) is kept. Students&apos; location is never tracked.{/* location. */}
          </li>{/* (end of point) */}
        </ul>{/* End of the list. */}
        <p className="mt-3 text-sm">{/* A line: */}
          The legal reasons: to carry out our agreement with you, to meet legal duties (such as child safety, tax and pay
          law), and your consent (for children&apos;s information, for news emails, and for quoting what you write without your name). Where a parent gives us a
          child&apos;s information, we tell the child through this notice and through their parent.{/* the legal reasons, and how children are told. */}
        </p>{/* End of the line. */}
      </Card>{/* End of the card. */}

      <Card title="What we never do">{/* A card on what CLG never does: */}
        <ul className="list-disc space-y-2 pl-5 text-sm">{/* a bulleted list: */}
          <li>Sell or rent information, or use it for profiling.</li>{/* sell or profile, */}
          <li>{/* advertising (Carla, 16 Nov 2026): */}
            Use what you write in advertising, unless you turn on &quot;Quoting what you write&quot; in Your privacy. Even
            then, quotes never show your name or anything that could identify you or your child, and you can turn it off
            any time. Learners under 18 are never quoted.{/* quotes only with permission, without names. */}
          </li>{/* (end of point) */}
          <li>Send news or offers unless you turn them on in Your privacy. Session, invoice and safety messages always come.</li>{/* send news unless turned on, */}
          <li>Let tutors see students they do not teach, or parents see other families.</li>{/* show other people's children, */}
          <li>Let tutors and children message each other privately. Contact goes through CLG and the family.</li>{/* allow private tutor-child messages. */}
        </ul>{/* End of the list. */}
      </Card>{/* End of the card. */}

      {/* Automatic decisions card (Carla, 9 Dec 2026): meets APP 1.7 to 1.9 of the Privacy Act, in force from */}
      {/* 10 Dec 2026. It names the kinds of information the app uses, then lists decisions the app makes by itself */}
      {/* separately from decisions where it only helps a person, as the law requires. See docs/features/privacy-laws-baseline.md. */}
      <Card title="Decisions made by computer programs">{/* A card on decisions the app makes or helps make: */}
        <p className="mb-3 text-sm">{/* an opening line: */}
          Some decisions about you or your child are made, or helped, by the CLG app. To make them, it uses: session
          bookings, times and changes; invoices, payments and payment plans; year level, school, subjects, state and
          address (for travel distance); tutors&apos; subjects, availability, hours, child safety checks and expiry dates;
          tutor start dates and pay rates; and what is written in the app.{/* the kinds of information the app uses. */}
        </p>{/* End of the opening line. */}
        <p className="mb-2 text-sm font-semibold">Decisions the app makes by itself</p>{/* A heading for decisions made with no person involved. */}
        <ul className="list-disc space-y-2 pl-5 text-sm">{/* a bulleted list: */}
          <li>{/* Point: */}
            Pausing a family&apos;s sessions when a payment is overdue, and restarting them once it is paid. CLG&apos;s
            owner can review and override a pause.{/* pausing for overdue payments (by default only the owner can override). */}
          </li>{/* (end of point) */}
          <li>{/* Point (change waiting cancels a session, 23 Nov 2026): */}
            Cancelling a session, at no charge, when a change to it still has not been confirmed 24 hours before it
            starts.{/* cancelling while a change waits. */}
          </li>{/* (end of point) */}
          <li>{/* Point (cancellation credits and the once-a-year waiver): */}
            Working out the credit or charge when a session is cancelled, based on how much notice was given, and
            applying the once-a-year illness or emergency waiver.{/* cancellation credits and charges. */}
          </li>{/* (end of point) */}
          <li>{/* Point (plan fees and automatic payments): */}
            Adding payment plan fees and taking payments from your saved card or bank account on the due date.{/* plan fees and payments. */}
          </li>{/* (end of point) */}
          <li>{/* Point (Student Success Program forfeits): */}
            Ending a Student Success Program place, after warnings, if the deposit or a later payment is not paid and no
            payment agreement is in place.{/* ending a program place. */}
          </li>{/* (end of point) */}
          <li>{/* Point (tutor checks): */}
            Hiding a tutor&apos;s sessions while a required child safety check has expired.{/* hiding sessions when a check expires. */}
          </li>{/* (end of point) */}
          <li>{/* Point (tutor pay rules): */}
            Working out tutor pay: award level, penalty rates and late-cancellation pay.{/* tutor pay. */}
          </li>{/* (end of point) */}
          <li>{/* Point: */}
            Deleting old records on the timetable below, only after an email warning 30 days and 7 days before.{/* deleting old records, after warnings (Carla, 30 Dec 2026). */}
          </li>{/* (end of point) */}
        </ul>{/* End of the list. */}
        <p className="mb-2 mt-4 text-sm font-semibold">Decisions the app helps a person make</p>{/* A heading for decisions a person makes with the app's help. */}
        <ul className="list-disc space-y-2 pl-5 text-sm">{/* a bulleted list: */}
          <li>{/* Point: */}
            Matching: the app lists suitable tutors (right child safety checks, subjects, year levels, times, travel
            distance and hours left, and never the tutor&apos;s own family). A CLG staff member always chooses the tutor.{/* matching. */}
          </li>{/* (end of point) */}
          <li>{/* Point (Carla, 13 Nov 2026): */}
            Child safety: the app flags writing that may point to a risk to a child. CLG&apos;s Child Safety Officer or
            deputy reads it in context and decides whether any action is needed. The app never acts on a flag by itself.{/* the child safety writing check. */}
          </li>{/* (end of point) */}
        </ul>{/* End of the list. */}
        <p className="mt-3 text-sm">{/* a closing line: */}
          If you think an automatic decision is wrong, ask through <TextLink href="/my-privacy">Your privacy</TextLink> and a
          person at CLG will review it.{/* how to ask a person to review a decision. */}
        </p>{/* End of the closing line. */}
      </Card>{/* End of the card. */}

      <Card title="Where it is kept and who helps us">{/* A card on where it's kept: */}
        <p className="mb-3 text-sm">{/* a line: */}
          The app&apos;s information is stored in Sydney, Australia, encrypted while stored and while travelling. Some
          services CLG uses are based overseas. Each has a contract that requires it to protect the information, except
          OpenStreetMap, which receives only an address and never a name or contact details. If you turn on pop-up
          notifications, your browser&apos;s notification service (for example Apple, Google, Microsoft or Mozilla) delivers
          them to your device. These services may be outside Australia. Each pop-up is encrypted so only your device can
          read it, and pop-ups never include names or details, only the kind of notice.{/* stored in Sydney, encrypted, overseas services under contract, OpenStreetMap gets only an address, and pop-ups go through the browser's own encrypted notification service with no details (Carla approved 20 Nov 2026). */}
        </p>{/* End of the line. */}
        <ul className="list-disc space-y-1 pl-5 text-sm">{/* A bulleted list: */}
          {SERVICES.map((s) => ( // for each service:
            <li key={s.name}>{/* a list item: */}
              <strong>{s.name}</strong>: {s.does}. {s.where}.{/* its name, what it does, and where. */}
            </li> // (end of the item)
          ))}{/* End of the loop. */}
        </ul>{/* End of the list. */}
        <p className="mt-3 text-sm">{/* A line: */}
          For families in the UK or EU, information sent outside those places is protected by the services&apos; standard
          contract clauses. CLG will tell you before any new overseas service is used for your information.{/* protection for UK and EU families. */}
        </p>{/* End of the line. */}
      </Card>{/* End of the card. */}

      <Card title="How long we keep it">{/* A card on how long it's kept: */}
        <ul className="list-disc space-y-1 pl-5 text-sm">{/* a bulleted list: */}
          <li>Student records: 2 years after the last session or enrolment, then deleted automatically.</li>{/* student records, */}
          <li>Accounts never used: 12 months after the last sign-in.</li>{/* unused accounts, */}
          <li>{/* warnings and keeping (Carla, 30 Dec 2026): */}
            Before student records or an unused account are deleted automatically, we email you 30 days and 7 days before.
            Choose Keep my account to keep them; the keeping period then starts again.{/* the warning emails. */}
          </li>{/* (end of point) */}
          <li>Taking a break: nothing is deleted when a family takes a break, and there is no time limit. The 2-year rule for student records still counts from the last session.</li>{/* breaks (Carla, 30 Dec 2026), */}
          <li>Child safety records: kept as long as the law and child safety guidance require (at least 45 years, as the Royal Commission into Institutional Responses to Child Sexual Abuse recommends), even if you ask us to delete your other information.</li>{/* child safety records (Carla, 30 Dec 2026), */}
          <li>Invoices and payment records: 7 years (tax law).</li>{/* invoices, */}
          <li>Tutor records and child safety checks: 7 years after the tutor leaves.</li>{/* tutor records, */}
          <li>Job applications not offered a role (or withdrawn): 12 months after the decision. Successful applications: 7 years.</li>{/* tutor applications, */}
          <li>Tutoring enquiries: 12 months after CLG last updates them, then deleted automatically. Notes that moved onto a learner&apos;s record are kept with that record.</li>{/* tutoring enquiries (Carla, 12 Dec 2026; notes follow the learner, 30 Dec 2026), */}
          <li>{/* help chats (Carla, 16 Nov 2026): */}
            Help chats: 2 years after the last message, then deleted automatically. Chats that may hold a child safety
            concern are kept as safety records. CLG may also keep a chat for staff training or to follow a concern, and,
            only if everyone who wrote in it agreed to be quoted, as a testimonial.{/* help chats. */}
          </li>{/* (end of point) */}
          <li>The activity log, privacy requests and breach records: 7 years.</li>{/* activity log and privacy records, */}
          <li>Failed sign-in records: 90 days.</li>{/* failed sign-ins. */}
        </ul>{/* End of the list. */}
      </Card>{/* End of the card. */}

      <Card title="Your rights">{/* A card on your rights: */}
        <p className="mb-3 text-sm">Wherever you live, you can:</p>{/* "Wherever you live, you can:", */}
        <ul className="list-disc space-y-1 pl-5 text-sm">{/* a bulleted list: */}
          <li>download your information, and your children&apos;s, at any time from Your privacy;</li>{/* download, */}
          <li>ask to see anything else we hold, and to fix anything that is wrong;</li>{/* see and fix, */}
          <li>ask us to delete your login or a learner&apos;s records (CLG checks each request, any other parent or carer is told, and you then have 14 days to change your mind; sessions paid in advance and not yet held are refunded; some records must be kept by law, such as invoices and child safety records);</li>{/* delete (Carla, 30 Dec 2026), */}
          <li>take a break instead, with nothing deleted, and come back whenever you like;</li>{/* take a break (Carla, 30 Dec 2026), */}
          <li>object to, or ask us to limit, a use of your information;</li>{/* object or limit, */}
          <li>withdraw a consent at any time (this does not undo what was done before);</li>{/* withdraw consent, */}
          <li>ask a person at CLG to review a decision the app made by itself;</li>{/* ask for a person to review an automatic decision (APP 1.7, 9 Dec 2026). */}
          <li>complain to CLG, and then to a privacy regulator.</li>{/* complain. */}
        </ul>{/* End of the list. */}
        <p className="mt-3 text-sm">{/* A line: */}
          Send any of these through <TextLink href="/my-privacy">Your privacy</TextLink>. CLG replies within 28 days. If a
          request is complex we may need longer; we will tell you why before the 28 days end.{/* how to send a request, and the 28-day reply time. */}
        </p>{/* End of the line. */}
      </Card>{/* End of the card. */}

      <Card title="If something goes wrong">{/* A card on breaches: */}
        <p className="text-sm">{/* a line: */}
          If information is lost or seen by someone who should not see it, CLG acts straight away to contain it, decides
          within 72 hr whether serious harm is likely, and if so tells the people affected and the privacy regulator.{/* what CLG does if information is lost or seen. */}
        </p>{/* End of the line. */}
      </Card>{/* End of the card. */}

      <Card title="Complaints to a regulator">{/* A card on regulators: */}
        <ul className="list-disc space-y-1 pl-5 text-sm">{/* a bulleted list: */}
          <li>{/* point: */}
            Australia: <TextLink href="https://www.oaic.gov.au/privacy/privacy-complaints">Office of the Australian Information Commissioner</TextLink>{/* Australia's OAIC. */}
          </li>{/* (end of point) */}
          <li>{/* Point: */}
            New Zealand: <TextLink href="https://privacy.org.nz/your-rights/making-a-complaint/">Office of the Privacy Commissioner</TextLink>{/* New Zealand's commissioner. */}
          </li>{/* (end of point) */}
          <li>{/* Point: */}
            United Kingdom: <TextLink href="https://ico.org.uk/make-a-complaint/">Information Commissioner&apos;s Office</TextLink>{/* the UK's ICO. */}
          </li>{/* (end of point) */}
          <li>European Union: the data protection authority in your country</li>{/* The EU's authorities. */}
          <li>{/* Point: */}
            Canada: <TextLink href="https://www.priv.gc.ca/en/report-a-concern/">Office of the Privacy Commissioner of Canada</TextLink>{/* Canada's commissioner. */}
          </li>{/* (end of point) */}
          <li>{/* Point: */}
            United States: <TextLink href="https://reportfraud.ftc.gov/">Federal Trade Commission</TextLink> or your state attorney general{/* the US FTC or state attorney general. */}
          </li>{/* (end of point) */}
        </ul>{/* End of the list. */}
      </Card>{/* End of the card. */}
      <p className="mt-6 text-sm">{/* A line: */}
        <BackLink label="Back to where I was" />{/* with a back link. */}
      </p>{/* End of the line. */}
      </div>{/* End of the justified text. */}
    </Page> // End of the page.
  ); // End of what's shown.
} // End of PrivacyPage.
