// Summary: the families' Billing page: plan choice, automatic payment, payment terms and invoices.
//
import { payInvoiceNow, setUpAutomaticPayment } from "@/app/actions/billing"; // The server actions to pay an invoice and set up automatic payment.
import { Button, Card, Empty, Page, Table } from "@/components/ui"; // The button, card, "nothing yet" note, page frame and table.
import type { ReactNode } from "react"; // The type for "anything that can be shown".
import { DashboardFrame } from "@/components/dashboard-frame"; // The dashboard tabs and side menu around the page.
import { requireViewer } from "@/lib/auth"; // Makes sure someone is signed in.
import { METHOD_LABELS, PLAN_LABELS, PLAN_SCOPE_NOTE, STATUS_LABELS, dollars, plainDate, type BillingMethod, type BillingPlan } from "@/lib/billing/money"; // Billing words and helpers: methods, plans, statuses, dollars, dates, and their types.
import { createClient } from "@/lib/supabase/server"; // Connects to the database as the signed-in person.
import { CancelPlanChangeForm, ChoosePlanForm } from "./plan-form"; // The forms for choosing a plan and cancelling a booked change.
import { AcceptTermsForm } from "./terms-form"; // The form for agreeing to the payment terms.
import { BuyAddOnForm, CancelAddOnForm, type ShopItem } from "./shop-form"; // The add-ons shop forms (Carla, 4 Dec 2026), and the shape of an add-on on offer.
import { requireFamilyAgreement } from "@/lib/consent"; // Sends a family to agree to the terms first if they have not.

// A family's billing account as the database gives it.
type Account = {
  family_id: string; // the family,
  bill_payer_id: string | null; // the bill payer (if chosen),
  plan: BillingPlan; // the plan,
  pending_plan: BillingPlan | null; // a plan change booked for the next invoice (if any),
  method: BillingMethod; // card or bank debit,
  payment_ready: boolean; // whether automatic payment is set up,
  terms_accepted_at: string | null; // when the terms were agreed (if they were),
  paused: boolean; // and whether support is paused.
}; // End of the shape.
// An invoice as the database gives it.
type Invoice = {
  id: string; // its id,
  number: string; // its number,
  family_id: string; // the family,
  status: keyof typeof STATUS_LABELS; // its status,
  due_on: string; // when it's due,
  charge_on: string; // when it will be charged,
  subtotal_cents: number; // total before GST,
  gst_cents: number; // the GST,
  discount_cents: number; // any discount,
  credit_applied_cents: number; // any credit used,
  total_cents: number; // the total,
  amended_at: string | null; // when it was last updated after an hourly rate change (if ever),
  billing_invoice_lines: { id: string; description: string; amount_cents: number; line_date: string; active: boolean }[]; // its lines,
  billing_payments: { status: string }[]; // and its payments' statuses.
}; // End of the shape.
// An add-on order as the database gives it (add-ons shop, Carla, 4 Dec 2026).
type Order = {
  id: string; // its id,
  family_id: string; // the family,
  pay_every: "once" | "week" | "term" | "year"; // one-off, or how often it is paid,
  subject: string | null; // the subject (materials only),
  status: string; // where it is up to,
  paid_until: string | null; // the last day paid for (ongoing),
  end_note: string | null; // why it ended,
  created_at: string; // when it was bought,
  item: { name: string } | null; // what was bought,
  student: { full_name: string } | null; // and who it is for.
}; // End of the shape.

// Where an add-on order is up to, in the family's words.
function orderStatus(o: Order): string { // Takes the order.
  if (o.status === "waiting") return "waiting for the first payment"; // not paid yet,
  if (o.status === "to_deliver") return "paid, CLG is arranging it"; // a paid one-off,
  if (o.status === "delivered") return "delivered"; // a delivered one-off,
  if (o.status === "active") return `paid until ${plainDate(o.paid_until)}, renews by itself`; // running,
  if (o.status === "cancelling") return `cancelled, runs until ${plainDate(o.paid_until)}`; // cancelled, still running,
  return o.end_note ? `ended (${o.end_note.toLowerCase()})` : "ended"; // ended, and why.
} // End of orderStatus.

// How often an add-on is paid, in the family's words.
const EVERY_LABELS = { once: "one-off", week: "weekly", term: "per term", year: "yearly" } as const; // (each choice)

const NOTES: Record<string, string> = { // Messages for each note in the address:
  "setup=done": "Thanks. Your payment details are saved with Stripe. It can take a minute to show here.", // payment details saved,
  "setup=cancelled": "Payment set-up was cancelled. You can try again any time.", // set-up cancelled,
  "setup=not-connected": "Online payment is not switched on yet. CLG will let you know when it is.", // online payment not on yet,
  "setup=missing": "We could not find your billing details. Please contact CLG.", // billing details not found,
  "paid=processing": "A payment for this invoice is already on its way.", // a payment already on its way.
}; // End of the list.

// Billing for families: plan, invoices, credit, and setting up automatic
// payment. Students under 18 only see whether support is on hold.
export default async function BillingPage({ searchParams }: PageProps<"/billing">) {
  const viewer = await requireViewer(); // Makes sure someone is signed in, and gets who they are.
  const params = await searchParams; // Reads the address settings.
  const note = Object.entries(params) // The message to show:
    .map(([k, v]) => NOTES[`${k}=${v}`] ?? (k === "paid" ? `Thanks for paying invoice ${v}. It can take a minute to show here.` : null)) // a known note, or thanks for paying an invoice,
    .find(Boolean); // the first one found.
  const supabase = await createClient(); // Connects to the database.

  // This page is only ever about the person's own families. Someone who is
  // also an admin can see every family's billing in the admin screens, so the
  // reads below are limited to the families they pay for themselves.
  const [choices, myShares] = await Promise.all([ // Reads two things at once:
    supabase.rpc("billing_my_plan_choices"), // the families this person pays for (as a parent or adult learner), and their plan choice,
    supabase.from("billing_payers").select("family_id").eq("account_id", viewer.id), // and any family where they pay a split share.
  ]); // End of the reads.
  const myFamilies = [ // The ids of this person's own families:
    ...new Set([ // (each once)
      ...((choices.data ?? []) as { family_id: string }[]).map((c) => c.family_id), // the families they pay for,
      ...(myShares.data ?? []).map((r) => r.family_id), // plus the families where they pay a share.
    ]), // (end of the set)
  ]; // End of the list.

  const [accounts, families, invoices, onHold, splits, fees, deposits, offer, students, orders] = await Promise.all([ // Reads ten things at once:
    supabase.from("billing_accounts").select("family_id, bill_payer_id, plan, pending_plan, method, payment_ready, terms_accepted_at, paused").in("family_id", myFamilies), // their own families' billing accounts,
    supabase.from("families").select("id, name").in("id", myFamilies), // their own families' names,
    supabase // the invoices:
      .from("billing_invoices") // (from the invoices table)
      .select( // (with these fields:)
        "id, number, family_id, status, due_on, charge_on, subtotal_cents, gst_cents, discount_cents, credit_applied_cents, total_cents, amended_at, billing_invoice_lines(id, description, amount_cents, line_date, active), billing_payments(status)", // totals, when it was last updated, lines and payments,
      ) // (end of the fields)
      .in("family_id", myFamilies) // for their own families only,
      .neq("status", "void") // not cancelled,
      .order("due_on", { ascending: false }) // newest due date first,
      .limit(24), // at most 24;
    supabase.rpc("my_support_on_hold"), // whether this person's support is on hold,
    // Split payments: a payer sees their own row; the main payer sees the split.
    supabase.from("billing_payers").select("family_id, account_id, share_percent, method, payment_ready").in("family_id", myFamilies), // split payment shares in their own families,
    supabase.from("billing_price_items").select("code, amount_cents").in("code", ["plan_fee_monthly", "plan_fee_weekly"]).eq("active", true), // the monthly and weekly plan fees in use (Carla, 22 Nov 2026),
    supabase.from("billing_booking_deposits").select("family_id, amount_cents, status, student:students(full_name)").in("family_id", myFamilies).in("status", ["invoiced", "held"]), // booking deposits waiting to be paid or held (Carla, 3 Dec 2026),
    supabase.rpc("shop_offer"), // whether the add-ons shop is open, and what it offers (Carla, 4 Dec 2026),
    supabase.from("students").select("id, full_name, family_id").in("family_id", myFamilies).order("full_name"), // the students in their own families (to buy add-ons for),
    supabase // and their add-on orders:
      .from("billing_shop_orders") // (from the orders table)
      .select("id, family_id, pay_every, subject, status, paid_until, end_note, created_at, item:billing_shop_items(name), student:students(full_name)") // with what, who, how often and where each is up to,
      .in("family_id", myFamilies) // for their own families only,
      .order("created_at", { ascending: false }) // newest first,
      .limit(30), // at most 30.
  ]); // End of the reads.
  const shop = (offer.data ?? { open: false, items: [] }) as { open: boolean; items: ShopItem[] }; // The shop: open or not, and its add-ons.
  const orderRows = (orders.data ?? []) as unknown as Order[]; // The add-on orders.
  // Drafting feedback time left this year for each student (Carla, 9 Dec
  // 2026), kept only for students who have some this year.
  const drafting = new Map<string, { total: number; used: number; left: number }>(); // Each student's drafting time, by student.
  await Promise.all( // Reads every student's balance at once:
    (students.data ?? []).map(async (st) => { // for each student:
      const { data } = await supabase.rpc("drafting_balance", { p_student: st.id }); // asks the database,
      const b = ((data ?? []) as { program_minutes: number; extra_minutes: number; used_minutes: number; left_minutes: number }[])[0]; // (one row, or none)
      if (b && b.program_minutes + b.extra_minutes > 0) drafting.set(st.id, { total: b.program_minutes + b.extra_minutes, used: b.used_minutes, left: Math.max(0, b.left_minutes) }); // keeps it when they have some.
    }), // (end of each student)
  ); // (end of the reads)
  const hr = (m: number) => `${Math.round((m / 60) * 100) / 100} hr`; // Minutes written as hours, e.g. "1.5 hr".
  const planFees = { // The plan fees in cents, shown before a family chooses a plan:
    monthly: fees.data?.find((f) => f.code === "plan_fee_monthly")?.amount_cents ?? 0, // the monthly fee (0 if none),
    weekly: fees.data?.find((f) => f.code === "plan_fee_weekly")?.amount_cents ?? 0, // and the weekly fee (0 if none).
  }; // End of the fees.
  const choiceRows = (choices.data ?? []) as { family_id: string; family_name: string; plan: BillingPlan; chosen: boolean; can_change: boolean }[]; // The plan choices.
  const choiceOf = new Map(choiceRows.map((c) => [c.family_id, c])); // Each family's plan choice, by family.
  const splitRows = (splits.data ?? []) as { family_id: string; account_id: string; share_percent: number; method: BillingMethod; payment_ready: boolean }[]; // The split shares.
  const accountRows = (accounts.data ?? []) as Account[]; // The billing accounts.
  const nameOf = new Map((families.data ?? []).map((f) => [f.id, f.name])); // Each family's name, by id.
  const invoiceRows = (invoices.data ?? []) as unknown as Invoice[]; // The invoices.
  const credit = new Map<string, number>(); // Each family's credit.
  const changeStarts = new Map<string, string | null>(); // The day each booked plan change is expected to start.
  await Promise.all( // Reads every family's credit (and booked change day) at once:
    accountRows.map(async (a) => { // for each account:
      const { data } = await supabase.rpc("billing_credit_balance", { p_family: a.family_id }); // asks the database for the credit,
      credit.set(a.family_id, data ?? 0); // and keeps it.
      if (a.pending_plan) { // If a plan change is booked (only then, to keep the page fast):
        const starts = await supabase.rpc("billing_plan_change_starts", { p_family: a.family_id }); // asks when the next invoice is due,
        changeStarts.set(a.family_id, (starts.data as string | null) ?? null); // and keeps it (none when no sessions are booked yet).
      } // End of that check.
    }), // (end of each account)
  ); // (end of the reads)
  // What this person still owes on each unpaid invoice: the whole invoice,
  // or their own share when the family splits its invoices.
  const owed = new Map<string, number>(); // What this person owes on each unpaid invoice.
  await Promise.all( // Works it out for every unpaid invoice at once:
    invoiceRows // (the invoices)
      .filter((i) => i.status === "open") // only unpaid ones,
      .map(async (i) => { // for each:
        const { data } = await supabase.rpc("billing_invoice_payers", { p_invoice: i.id }); // asks who pays what,
        const rows = (data ?? []) as { payer_id: string | null; amount_cents: number; paid_cents: number; pending_cents: number }[]; // the payers' shares,
        const mine = rows.length === 1 ? rows[0] : rows.find((r) => r.payer_id === viewer.id); // their share (or the only one),
        if (mine) owed.set(i.id, Math.max(0, mine.amount_cents - mine.paid_cents - mine.pending_cents)); // and keeps what's still owed.
      }), // (end of each invoice)
  ); // (end of the work)

  // Billing is a tab on the parent menu (or the student menu for an adult
  // learner), so it shows inside that dashboard. Anyone else gets a plain page.
  const role = viewer.roles.includes("parent") ? "parent" : viewer.roles.includes("student") ? "student" : null; // The dashboard to show it in, if any.
  if (role) await requireFamilyAgreement(viewer); // A family needs the terms agreed first, as on Home (test finding, 2 Jan 2027).
  const frame = (children: ReactNode) => // Puts the page's contents in a frame:
    role ? ( // for a parent or student:
      <DashboardFrame role={role} roles={viewer.roles} current="billing">{/* the dashboard tabs and menu, with Billing open: */}
        <p className="text-sm text-zinc-600">Your plan, invoices and credit with CLG.</p>{/* a short explanation, */}
        {children}{/* and the contents. */}
      </DashboardFrame> // End of the dashboard frame.
    ) : ( // otherwise:
      <Page title="Billing" intro="Your plan, invoices and credit with CLG.">{children}</Page> // a plain page titled "Billing".
    ); // End of the frame.

  return frame( // Shows, in the frame (dashboard or plain page):
    <>{/* (a group) */}
      {note && <p className="rounded-xl border border-teal-200 bg-teal-50 px-4 py-3 text-sm text-teal-900">{note}</p>}{/* the message, if any, */}

      {onHold.data === true && accountRows.length === 0 && ( // on hold with no billing of their own (e.g. a student):
        <Card title="Sessions on hold">{/* a card: */}
          <p className="text-sm">Your sessions are on hold for now. Please check with your parent or carer.</p>{/* saying sessions are on hold. */}
        </Card> // End of the card.
      )}{/* End of that part. */}

      {choiceRows // The plan choices:
        .filter((c) => !c.chosen && c.can_change) // not chosen yet and still changeable,
        .map((c) => ( // for each:
          <Card // a card:
            key={`plan-${c.family_id}`} // (its key)
            title={choiceRows.length > 1 ? `How often would you like to pay? (${c.family_name})` : "How often would you like to pay?"} // titled with the question (and family name if more than one),
            description="Please choose before booking or approving sessions: it is needed first. You can change it at any time. Once you have an invoice, a change starts from your next invoice." // that it is needed first, and how changes work (Carla, 20 Nov 2026).
          >{/* (end of the card's settings) */}
            <ChoosePlanForm familyId={c.family_id} plan={c.plan} chosen={false} fees={planFees} />{/* The plan form. */}
          </Card> // End of the card.
        ))}{/* End of the loop. */}

      {accountRows.length === 0 && choiceRows.length === 0 && onHold.data !== true && ( // No billing at all:
        <Empty>There is no billing for you yet. CLG sets this up once sessions are booked.</Empty> // says so.
      )}{/* End of that part. */}

      {accountRows.map((a) => { // For each billing account:
        const open = invoiceRows.filter((i) => i.family_id === a.family_id && i.status === "open"); // its unpaid invoices,
        const familySplits = splitRows.filter((r) => r.family_id === a.family_id); // its split shares,
        const myShare = familySplits.find((r) => r.account_id === viewer.id); // this person's share (if they're a second payer),
        const mainShare = 100 - familySplits.reduce((t, r) => t + r.share_percent, 0); // the main payer's share,
        const ready = myShare ? myShare.payment_ready : a.payment_ready; // whether this person's automatic payment is set up,
        const method = myShare ? myShare.method : a.method; // and their payment method.
        return ( // Shows:
          <div key={a.family_id} className="space-y-6">{/* a block with space between parts: */}
            {a.paused && ( // if paused:
              <Card title="Sessions on hold">{/* a card: */}
                <p className="text-sm">{/* a line: */}
                  Sessions for your family are on hold because an invoice is overdue. Pay it below and sessions start
                  again straight away. Your tutor has been told the sessions are on hold, but not why.{/* why, and how to start again. */}
                </p>{/* End of the line. */}
              </Card> // End of the card.
            )}{/* End of that part. */}

            <Card title={nameOf.get(a.family_id) ?? "Your family"}>{/* A card named after the family: */}
              <dl className="grid gap-2 text-sm sm:grid-cols-3">{/* three columns on wider screens: */}
                <div>{/* a group: */}
                  <dt className="text-zinc-500">Plan</dt>{/* "Plan", */}
                  <dd>{choiceOf.get(a.family_id)?.chosen === false ? "Not chosen yet" : PLAN_LABELS[a.plan]}</dd>{/* the plan (or "Not chosen yet"), */}
                  {a.pending_plan && ( // and if a change is booked:
                    <dd className="text-zinc-600">Changing to {PLAN_LABELS[a.pending_plan]} from your next invoice</dd> // the plan it changes to.
                  )}{/* End of that part. */}
                </div>{/* End of the group. */}
                <div>{/* A group: */}
                  <dt className="text-zinc-500">Automatic payment</dt>{/* "Automatic payment", */}
                  <dd>{ready ? METHOD_LABELS[method] : "Not set up yet"}</dd>{/* the method (or "Not set up yet"). */}
                </div>{/* End of the group. */}
                <div>{/* A group: */}
                  <dt className="text-zinc-500">Credit</dt>{/* "Credit", */}
                  <dd>{dollars(credit.get(a.family_id))}</dd>{/* the credit. */}
                </div>{/* End of the group. */}
              </dl>{/* End of the columns. */}
              {((deposits.data ?? []) as unknown as { family_id: string; amount_cents: number; status: string; student: { full_name: string } | null }[]) // Any booking deposits for this family:
                .filter((d) => d.family_id === a.family_id) // (just this family's)
                .map((d, i) => ( // each as a line:
                  <p key={i} className="mt-2 text-sm text-zinc-600">{/* a short line: */}
                    Booking deposit for {d.student?.full_name.split(" ")[0] ?? "your child"}: {dollars(d.amount_cents)}, {d.status === "held" ? "held by CLG and used for the last sessions" : "waiting to be paid"}.{/* who, how much, and where it is up to. */}
                  </p> // End of the line.
                ))}{/* End of the deposits. */}
              {(students.data ?? []) // Drafting feedback time for this family's students (Carla, 9 Dec 2026):
                .filter((st) => st.family_id === a.family_id && drafting.has(st.id)) // (only those with some this year)
                .map((st) => ( // each as a line:
                  <p key={`drafting-${st.id}`} className="mt-2 text-sm text-zinc-600">{/* a short line: */}
                    Drafting feedback for {st.full_name.split(" ")[0]} this year: {hr(drafting.get(st.id)!.left)} left of {hr(drafting.get(st.id)!.total)}.{/* who, and the time left of the total. */}
                  </p> // End of the line.
                ))}{/* End of the drafting lines. */}
              <form action={setUpAutomaticPayment} className="mt-4">{/* A form that sets up automatic payment: */}
                <input type="hidden" name="family_id" value={a.family_id} />{/* the family (hidden), */}
                <Button type="submit">{ready ? "Change card or bank account" : "Set up automatic payment"}</Button>{/* the button, worded for set up or change. */}
              </form>{/* End of the form. */}
              {a.pending_plan && ( // If a plan change is booked for the next invoice:
                <div className="mt-4 rounded-xl border border-amber-200 bg-amber-50 px-4 py-3 text-sm text-amber-900">{/* a highlighted box: */}
                  <p className="mb-3">{/* a note: */}
                    You asked to change to <strong>{PLAN_LABELS[a.pending_plan]}</strong>. You stay on{" "}
                    <strong>{PLAN_LABELS[a.plan]}</strong> until your next invoice, and the new plan starts with that invoice
                    {changeStarts.get(a.family_id) ? ` (expected on ${plainDate(changeStarts.get(a.family_id))})` : ""}. Invoices you
                    already have stay as they are.{/* what changes, and when it is expected, */}
                  </p>{/* End of the note. */}
                  <CancelPlanChangeForm familyId={a.family_id} />{/* and a button to cancel it. */}
                </div> // End of the box.
              )}{/* End of that part. */}
              {choiceOf.get(a.family_id)?.chosen && choiceOf.get(a.family_id)?.can_change && ( // If they chose a plan and can still change it:
                <details className="mt-4 text-sm">{/* a section that opens when clicked: */}
                  <summary className="cursor-pointer">Change how often you pay</summary>{/* its heading, */}
                  <div className="mt-3 space-y-3">{/* a block: */}
                    <p className="text-zinc-600">{/* a note: */}
                      You can change your plan at any time. Once you have an invoice, the change is booked and starts from your
                      next invoice: until then you stay on your current plan. Invoices you already have stay as they are, so
                      please pay those as usual. You can cancel a booked change before it starts. CLG is told about the change.{/* how a change works. */}
                    </p>{/* End of the note. */}
                    <ChoosePlanForm familyId={a.family_id} plan={a.plan} chosen fees={planFees} />{/* the plan form. */}
                  </div>{/* End of the block. */}
                </details> // End of the section.
              )}{/* End of that part. */}
              {myShare && ( // If they're a second payer:
                <p className="mt-3 text-sm">{/* a line: */}
                  Your family&apos;s invoices are shared. You pay {myShare.share_percent}% of each one from your own card or
                  bank account, and another payer pays the rest.{/* their share and that another payer pays the rest. */}
                </p> // End of the line.
              )}{/* End of that part. */}
              {!myShare && familySplits.length > 0 && a.bill_payer_id === viewer.id && ( // If they're the main payer of a split family:
                <p className="mt-3 text-sm">{/* a line: */}
                  Your family&apos;s invoices are shared. You pay {mainShare}% of each one, and the other payer pays the rest
                  from their own card or bank account.{/* their share and that the other payer pays the rest. */}
                </p> // End of the line.
              )}{/* End of that part. */}
              <p className="mt-2 text-xs text-zinc-500">{/* A small grey note: */}
                You enter your card or bank details on Stripe&apos;s secure page. CLG never sees or stores them.{/* card details go to Stripe, */}
                {a.plan === "weekly" // weekly plans:
                  ? " Weekly plans pay by card." // pay by card,
                  : " Bank debit gets a small discount, because it costs CLG less."}{/* other plans: bank debit gets a discount. */}
              </p>{/* End of the note. */}
            </Card>{/* End of the card. */}

            {(shop.open || orderRows.some((o) => o.family_id === a.family_id)) && ( // When the add-ons shop is open (or the family has bought add-ons before):
              <Card // an Add-ons card:
                title="Add-ons" // its title,
                description="Extra support you can buy for a student, paid separately from tutoring. You do not need to have tutoring to buy one." // what it is (Carla, 4 Dec 2026).
              >{/* (end of the card's settings) */}
                {orderRows.filter((o) => o.family_id === a.family_id).length > 0 && ( // If they have bought any:
                  <ul className="mb-4 space-y-3 text-sm">{/* a list of their orders: */}
                    {orderRows // the orders:
                      .filter((o) => o.family_id === a.family_id) // this family's,
                      .map((o) => ( // for each:
                        <li key={o.id} className="flex flex-wrap items-center justify-between gap-2">{/* a row: */}
                          <span>{/* the words: */}
                            <strong>{o.item?.name ?? "Add-on"}</strong>{o.subject ? ` (${o.subject})` : ""} for {o.student?.full_name.split(" ")[0] ?? "your child"}, {EVERY_LABELS[o.pay_every]}: {orderStatus(o)}{/* what, for whom, how often and where it is up to. */}
                          </span>{/* End of the words. */}
                          {(o.status === "active" || o.status === "waiting") && ( // If it can still be cancelled:
                            <CancelAddOnForm orderId={o.id} label={o.status === "waiting" ? "Cancel order" : "Cancel add-on"} /> // a cancel button.
                          )}{/* End of that part. */}
                        </li> // End of the row.
                      ))}{/* End of the orders. */}
                  </ul> // End of the list.
                )}{/* End of that part. */}
                {shop.open && shop.items.length > 0 && ( // While the shop is open (only the people who pay see this page's family billing):
                  <BuyAddOnForm // the buy form:
                    students={(students.data ?? []).filter((st) => st.family_id === a.family_id).map((st) => ({ id: st.id, name: st.full_name }))} // this family's students,
                    items={shop.items} // and the add-ons on offer.
                  /> // End of the form.
                )}{/* End of that part. */}
              </Card> // End of the card.
            )}{/* End of that part. */}

            {!a.terms_accepted_at && ( // If the terms aren't agreed:
              <Card title="Payment terms" description="Please read and agree before your first invoice.">{/* a card: */}
                <ul className="mb-4 list-disc space-y-1 pl-5 text-sm">{/* a bulleted list: */}
                  <li>{PLAN_SCOPE_NOTE}</li>{/* what the plan covers, */}
                  <li>Sessions are paid in advance. Weekly and monthly invoices are due 4 days before the first session; per term invoices 1 week before.</li>{/* paying in advance, */}
                  <li>Weekly and monthly plans pay automatically, by saved card (weekly) or card or bank debit (monthly). You can change your saved card or bank account at any time under Billing.</li>{/* automatic payment, */}
                  {(planFees.monthly > 0 || planFees.weekly > 0) && ( // If plan fees are in use:
                    <li>{/* a point about them: */}
                      A payment plan fee is added to each invoice on the monthly plan ({dollars(planFees.monthly)}) and the weekly
                      plan ({dollars(planFees.weekly)}), however you pay. Per term and all upfront plans have no fee.{/* the fees (Carla, 22 Nov 2026), */}
                    </li> // End of the point.
                  )}{/* End of that part. */}
                  <li>CLG reminds you 24 hours before every payment is taken or due.</li>{/* the 24 hour reminder (Carla, 22 Nov 2026), */}
                  <li>If an invoice is overdue, all your family&apos;s sessions go on hold until it is paid.</li>{/* holds when overdue, */}
                  <li>Cancel more than 24 hr before a session for full credit, or 2 to 24 hr before for half credit. Under 2 hr or a missed session gets no credit. If a make-up session is booked instead, you pay only for the make-up, or half the cancelled session as well if you cancelled under 2 hr before. If CLG or the tutor cancels, you get full credit.</li>{/* cancellations and make-ups (Carla, 16 Nov 2026), */}
                  <li>Credit comes off your next invoice for any CLG service. Refunds are given where the law requires.</li>{/* credits and refunds. */}
                </ul>{/* End of the list. */}
                <AcceptTermsForm familyId={a.family_id} />{/* The agree form. */}
              </Card> // End of the card.
            )}{/* End of that part. */}

            <Card title="Invoices">{/* A card of invoices: */}
              {invoiceRows.filter((i) => i.family_id === a.family_id).length === 0 ? ( // if none:
                <Empty>No invoices yet.</Empty> // says so.
              ) : ( // Otherwise:
                <div className="space-y-6">{/* a block with space between parts: */}
                  {invoiceRows // the invoices:
                    .filter((i) => i.family_id === a.family_id) // this family's,
                    .map((i) => { // for each:
                      const pending = i.billing_payments.some((p) => p.status === "processing"); // true if a payment is on its way.
                      return ( // Shows:
                        <div key={i.id}>{/* a block: */}
                          <div className="mb-2 flex flex-wrap items-center justify-between gap-2 text-sm">{/* a row: */}
                            <span>{/* the words: */}
                              <strong>{i.number}</strong> · due {plainDate(i.due_on)} · {pending ? "Payment on its way" : STATUS_LABELS[i.status]}{/* number, due date and status, */}
                              {i.amended_at ? ` · updated ${plainDate(i.amended_at)} after an hourly rate change` : ""}{/* and when it was updated, if it was. */}
                            </span>{/* End of the words. */}
                            {open.includes(i) && (owed.get(i.id) ?? 0) > 0 && ( // If unpaid and they owe something:
                              <form action={payInvoiceNow}>{/* a form that pays it: */}
                                <input type="hidden" name="id" value={i.id} />{/* which invoice (hidden), */}
                                <Button type="submit">{/* the button: */}
                                  Pay {dollars(owed.get(i.id))} now{(owed.get(i.id) ?? 0) < i.total_cents ? " (your share)" : ""}{/* "Pay $X now", noting if it's their share. */}
                                </Button>{/* End of the button. */}
                              </form> // End of the form.
                            )}{/* End of that part. */}
                          </div>{/* End of the row. */}
                          <Table headings={["Session", "Amount"]}>{/* A table with these headings: */}
                            {i.billing_invoice_lines // the lines:
                              .filter((l) => l.active) // only active ones,
                              .sort((x, y) => x.line_date.localeCompare(y.line_date)) // in date order,
                              .map((l) => ( // for each:
                                <tr key={l.id}>{/* a row: */}
                                  <td>{l.description}</td>{/* the description, */}
                                  <td>{dollars(l.amount_cents)}</td>{/* the amount. */}
                                </tr> // End of the row.
                              ))}{/* End of the lines. */}
                            {i.credit_applied_cents > 0 && ( // If credit was used:
                              <tr>{/* a row: */}
                                <td>Credit used</td>{/* "Credit used", */}
                                <td>−{dollars(i.credit_applied_cents)}</td>{/* the amount taken off. */}
                              </tr> // End of the row.
                            )}{/* End of that part. */}
                            {i.discount_cents > 0 && ( // If there's a bank debit discount:
                              <tr>{/* a row: */}
                                <td>Bank debit discount</td>{/* "Bank debit discount", */}
                                <td>−{dollars(i.discount_cents)}</td>{/* the amount taken off. */}
                              </tr> // End of the row.
                            )}{/* End of that part. */}
                            <tr>{/* A row: */}
                              <td className="font-semibold">Total{i.gst_cents > 0 ? ` (includes GST ${dollars(i.gst_cents)})` : ""}</td>{/* "Total" (with GST if any), */}
                              <td className="font-semibold">{dollars(i.total_cents)}</td>{/* the total. */}
                            </tr>{/* End of the row. */}
                          </Table>{/* End of the table. */}
                        </div> // End of the block.
                      ); // End of what's shown for this invoice.
                    })}{/* End of the invoices loop. */}
                </div> // End of the block.
              )}{/* End of the choice. */}
            </Card>{/* End of the card. */}
          </div> // End of the block.
        ); // End of what's shown for this account.
      })}{/* End of the accounts loop. */}
    </> // End of the group.
  ); // End of what's shown.
} // End of BillingPage.
