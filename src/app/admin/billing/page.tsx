// Summary: the admin Billing page: family plans and splits, invoices, staff pay,
// prices and settings, and the Stripe and Xero connections.
//
import { approveInvoice, removeSplit } from "@/app/actions/billing"; // The billing actions: approve an invoice, remove a split payer.
import { getToDoCounts } from "@/lib/to-do-counts"; // Reads the to-do numbers.
import { DashboardFrame } from "@/components/dashboard-frame"; // The dashboard tabs and side menu around the page.
import { Button, Card, Empty, SubHeading, Table, TextLink } from "@/components/ui"; // Shared page parts: button, card, empty line, small heading, table and text link.
import { FINANCE, FULL_ADMIN, PAY, requireAdminLevel } from "@/lib/auth"; // Admin levels that can see billing, waive late cancels and change staff pay, and the level check.
import { stripeIsTestMode, stripeKey, xeroConfig } from "@/lib/billing/config"; // Stripe and Xero setting readers.
import { METHOD_LABELS, PLAN_LABELS, STATUS_LABELS, dollars, plainDate, type BillingMethod, type BillingPlan } from "@/lib/billing/money"; // Billing labels, money and date formatting, and their types.
import { adelaideToday } from "@/lib/billing/run"; // Today's date in Adelaide.
import { xeroConnection } from "@/lib/billing/xero"; // Reads the Xero connection.
import { createClient } from "@/lib/supabase/server"; // Connects to the database as the signed-in person.
import { // The billing forms:
  BuildInvoiceForm, // build an invoice by hand,
  CreditForm, // add credit,
  FamilyPlanForm, // a family's plan,
  KeptRateForm, // a family's kept rate,
  MarkAddOnDeliveredForm, // mark a one-off add-on delivered,
  AddDraftingHoursForm, // add drafting hours to a student,
  OverrideForm, // lift a pause without payment,
  PriceForm, // a price,
  RunNowForm, // run billing now,
  SchoolPeriodForm, // a school term or holiday,
  SettingsForm, // billing settings,
  SplitForm, // a split payer,
  VoidInvoiceForm, // cancel an invoice,
  WaiverForm, // waive a late cancellation.
} from "./forms"; // End of the forms.
import { PaySection } from "./pay-section"; // The staff pay section.
import { BILLING_TABS } from "@/lib/menu-sub-tabs"; // This page's sub-tabs (shared with the side menu, Carla 20 Nov 2026).
import { tightTime } from "@/lib/adelaide-day"; // Writes times as "3:01am" (no space), like the rest of the app.

const SECTIONS = BILLING_TABS; // This page's sub-tabs, from the shared list the side menu also uses (so the menu can show them from any page).

type Family = { // A family as read here:
  id: string; // its id,
  name: string; // its name,
  students: { // its students:
    id: string; // each student's id,
    full_name: string; // each student's name,
    parent_student_links: { parent_id: string; parent: { account: { full_name: string } | null } | null }[]; // and their parents' ids and names.
  }[]; // (end of a student)
}; // End of Family.
type Account = { // A family's billing account:
  family_id: string; // the family,
  plan: BillingPlan; // their plan,
  method: BillingMethod; // how they pay,
  payment_ready: boolean; // whether automatic payment is set up,
  bill_payer_id: string | null; // the bill payer (if chosen),
  terms_accepted_at: string | null; // when terms were accepted (if yet),
  plan_chosen_at: string | null; // when the plan was chosen (if yet),
  pending_plan: BillingPlan | null; // a plan change the family booked for their next invoice (if any),
  paused: boolean; // whether support is paused,
  paused_since: string | null; // since when (if paused).
}; // End of Account.
type Invoice = { // An invoice as listed:
  id: string; // its id,
  number: string; // its number,
  family_name: string; // the family's name,
  status: keyof typeof STATUS_LABELS; // its status,
  period_start: string; // the first session date,
  period_end: string; // the last session date,
  send_on: string; // when it's sent,
  due_on: string; // when it's due,
  total_cents: number; // the total (in cents),
  credit_applied_cents: number; // credit used (in cents),
  discount_cents: number; // discount (in cents),
  xero_invoice_id: string | null; // its Xero id (if sent there),
  amended_at: string | null; // when it was last re-priced after a rate change (if ever),
  xero_amended_at: string | null; // and when Xero was updated to match (if yet).
}; // End of Invoice.

type WaiverRow = { // A family cancel or no-show that could be waived:
  session_id: string; // the session,
  student_name: string; // the learner,
  family_name: string | null; // the family,
  starts_at: string; // when it was booked for,
  cancelled_at: string | null; // when it was cancelled (nothing for a no-show),
  status: "cancelled" | "no_show"; // cancelled or no-show,
  credit_percent: number | null; // the credit it gets now (nothing while make-up times wait),
  used_this_year: number; // the learner's waivers that year,
  waived: boolean; // whether it's waived.
}; // End of WaiverRow.

// Writes a time as "Mon 5 Oct, 4:00pm" in Adelaide time.
function whenText(value: string): string { // Takes the time.
  return tightTime(new Date(value).toLocaleString("en-AU", { timeZone: "Australia/Adelaide", weekday: "short", day: "numeric", month: "short", hour: "numeric", minute: "2-digit" })); // Formats it for Adelaide, as "4:00pm".
} // End of whenText.

// Writes the notice given for a cancel, such as "1 hr 30 min notice".
function noticeText(row: WaiverRow): string { // Takes the row.
  if (row.status === "no_show" || !row.cancelled_at) return "No-show"; // A no-show had no notice.
  const minutes = Math.max(0, Math.round((new Date(row.starts_at).getTime() - new Date(row.cancelled_at).getTime()) / 60000)); // Minutes between the cancel and the start.
  const hours = Math.floor(minutes / 60); // Whole hours.
  return `Cancelled with ${hours > 0 ? `${hours} hr ` : ""}${minutes % 60} min notice`; // Hours (if any) and minutes: the real notice, even late at night (Carla, 29 Dec 2026).
} // End of noticeText.

// Xero connection messages after the owner comes back from Xero.
const XERO_NOTES: Record<string, string> = { // The messages:
  connected: "Xero is connected.", // connected,
  failed: "Xero did not connect. Please try again, and check the Xero app settings.", // failed,
  "owner-only": "Only the owner can connect Xero.", // someone other than the owner tried.
}; // End of the messages.

// Plain names for where a booking deposit is up to.
const DEPOSIT_STATUS_NAMES: Record<string, string> = { // (each step, in plain words:)
  invoiced: "waiting to be paid", // the invoice is out,
  held: "held by CLG", // paid and held,
  used: "used for the last sessions", // became credit for the last sessions,
  returned: "returned as credit", // CLG ended the sessions,
  kept: "kept by CLG", // the family stopped with too little notice,
  void: "cancelled", // the invoice was cancelled.
}; // End of the names.

// Plain names for where an add-on order is up to (add-ons shop, Carla, 4 Dec 2026).
const ORDER_STATUS_NAMES: Record<string, string> = { // (each step, in plain words:)
  waiting: "waiting for the first payment", // not paid yet,
  to_deliver: "paid, to deliver", // a paid one-off CLG needs to arrange,
  delivered: "delivered", // a delivered one-off,
  active: "running", // an ongoing add-on, paid,
  cancelling: "cancelled, runs to the end of the paid period", // cancelled but still running,
  ended: "ended", // finished.
}; // End of the names.
// How often an add-on is paid, in plain words.
const EVERY_NAMES: Record<string, string> = { once: "one-off", week: "weekly", term: "per term", year: "yearly" }; // (each choice)

export default async function AdminBillingPage({ searchParams }: PageProps<"/admin/billing">) { // The page itself (reads the address's settings).
  const viewer = await requireAdminLevel(FINANCE); // Must be an admin with billing access.
  const params = await searchParams; // The address's settings.
  const section = SECTIONS.find((s) => s.id === params.section)?.id ?? "families"; // Which section is open (families if none or unknown).
  const supabase = await createClient(); // Connects to the database.

  const [me, families, accounts, rates, prices, credits, invoices, overrides, periods, settings, splits, deposits, orders] = await Promise.all([ // Reads everything at once:
    supabase.from("admin_profiles").select("level").eq("account_id", viewer.id).maybeSingle(), // this admin's own level,
    supabase // the families:
      .from("families") // from families,
      .select("id, name") // with their names (students and parents are read below, so Finance sees them too),
      .order("name"), // by name.
    supabase // the billing accounts:
      .from("billing_accounts") // from billing_accounts,
      .select("family_id, plan, method, payment_ready, bill_payer_id, terms_accepted_at, plan_chosen_at, pending_plan, paused, paused_since"), // with plan (and any booked change), payment and pause details.
    supabase.from("billing_family_rates").select("family_id, amount_cents, price:billing_price_items(name)"), // kept rates, with the price's name,
    supabase.from("billing_price_items").select("id, code, name, unit, amount_cents, gst_applies, active, session_level").order("code"), // the price list,
    supabase.from("billing_credits").select("family_id, amount_cents"), // every credit,
    supabase // the invoices:
      .from("billing_invoices") // from billing_invoices,
      .select("id, number, family_name, status, period_start, period_end, send_on, due_on, total_cents, credit_applied_cents, discount_cents, xero_invoice_id, amended_at, xero_amended_at") // with these details (and whether it was amended after a rate change),
      .order("created_at", { ascending: false }) // newest first,
      .limit(100), // up to 100.
    supabase.from("billing_pause_overrides").select("family_id, reason, until_on, payment_plan").is("ended_at", null), // pauses lifted without payment, still in place,
    supabase.from("billing_school_periods").select("id, name, kind, state, starts_on, ends_on").order("starts_on"), // school terms and holidays, earliest first,
    supabase.from("billing_settings").select("invoice_mode, override_by, show_tutor_on_invoice, plan_fees_from, first_prep_from, first_prep_minutes, booking_deposit_from, booking_deposit_weeks, add_ons_shop_from").maybeSingle(), // billing settings,
    supabase.from("billing_payers").select("family_id, account_id, share_percent, method, payment_ready"), // split payers,
    supabase // and booking deposits (Carla, 3 Dec 2026):
      .from("billing_booking_deposits") // from the deposits table,
      .select("id, status, amount_cents, created_at, note, student:students(full_name)") // with where each is up to, the amount, when, why and the student's name,
      .order("created_at", { ascending: false }) // newest first,
      .limit(50), // up to 50.
    supabase // and add-on orders (Carla, 4 Dec 2026):
      .from("billing_shop_orders") // from the orders table,
      .select("id, status, pay_every, subject, paid_until, end_note, created_at, delivery_note, item:billing_shop_items(name), student:students(full_name), family:families(name)") // with what, who, how often and where each is up to,
      .order("created_at", { ascending: false }) // newest first,
      .limit(50), // up to 50.
  ]); // End of the reads.
  const splitRows = (splits.data ?? []) as { family_id: string; account_id: string; share_percent: number; method: BillingMethod; payment_ready: boolean }[]; // The split payers.

  // Emergency owner access counts as owner here too.
  const isOwner = viewer.level === "owner" || me.data?.level === "owner"; // Whether they're the owner (or have emergency owner access).
  const canEditPay = PAY.includes(viewer.level); // Whether they can change staff pay.
  // Operations admins see billing but do not change money matters (Carla, 20 Nov 2026):
  // invoices, credit and split payments are for the owner and Finance admins.
  const canChangeMoney = PAY.includes(viewer.level) || isOwner; // Whether they can change invoices, credit and splits.
  const canOverride = settings.data?.override_by === "admin" || isOwner; // Whether they can lift a pause (set in billing settings; the owner always can).
  // Each family's students and their parents, through a database helper that
  // Finance may use too (Finance cannot read student records directly, so the
  // Students line and the Bill payer list were empty and Save plan cleared
  // the bill payer; test finding, 2 Jan 2027).
  const peopleRes = await supabase.rpc("billing_family_people"); // Reads every family's students and parents.
  type Person = { family_id: string; student_id: string; student_name: string; parent_id: string | null; parent_name: string | null }; // One student and one of their parents (or none).
  const studentsOf = new Map<string, Family["students"]>(); // Each family's students, by family id.
  for (const r of (peopleRes.data ?? []) as Person[]) { // For each row:
    const list = studentsOf.get(r.family_id) ?? []; // the family's students so far,
    let st = list.find((x) => x.id === r.student_id); // this student, if already added,
    if (!st) { st = { id: r.student_id, full_name: r.student_name, parent_student_links: [] }; list.push(st); } // otherwise adds them,
    if (r.parent_id) st.parent_student_links.push({ parent_id: r.parent_id, parent: { account: { full_name: r.parent_name ?? "Parent" } } }); // adds the parent (if any),
    studentsOf.set(r.family_id, list); // and keeps the list.
  } // End of the rows.
  const familyRows: Family[] = ((families.data ?? []) as { id: string; name: string }[]).map((f) => ({ ...f, students: studentsOf.get(f.id) ?? [] })); // The families, each with their students and parents.
  const accountOf = new Map(((accounts.data ?? []) as Account[]).map((a) => [a.family_id, a])); // Each family's billing account, by family.
  const balance = new Map<string, number>(); // Each family's credit total.
  for (const c of credits.data ?? []) { // For each credit:
    if (c.family_id) balance.set(c.family_id, (balance.get(c.family_id) ?? 0) + c.amount_cents); // adds it to that family's total.
  } // End of the loop.
  const ratesOf = (id: string) => // Gives one family's kept rates:
    ((rates.data ?? []) as unknown as { family_id: string; amount_cents: number; price: { name: string } | null }[]).filter( // from all kept rates,
      (r) => r.family_id === id, // just this family's.
    ); // (end of the filter)
  const overrideOf = new Map((overrides.data ?? []).map((o) => [o.family_id, o])); // Each family's lifted pause, by family.
  const sessionPrices = (prices.data ?? []).filter((p) => p.unit === "hour" && p.session_level).map((p) => ({ id: p.id, name: p.name })); // Session prices (school and tertiary tutoring), the ones a family's own hourly rate can replace.
  const invoiceRows = (invoices.data ?? []) as Invoice[]; // The invoices.
  const paused = familyRows.filter((f) => accountOf.get(f.id)?.paused); // Families on pause.

  let xeroName: string | null = null; // The connected Xero organisation's name.
  let xeroProblem: string | null = null; // A Xero problem message (if any).
  try { // Tries to read the Xero connection:
    xeroName = xeroConfig() ? ((await xeroConnection())?.tenant_name ?? null) : null; // its name, if Xero is set up and connected.
  } catch { // If it failed:
    xeroProblem = "The Xero connection could not be read. Check the billing secret settings."; // notes the problem.
  } // End of the fallback.
  let stripeReady = false; // Whether Stripe is set up.
  let stripeProblem: string | null = null; // A Stripe problem message (if any).
  try { // Tries to read the Stripe key:
    stripeReady = Boolean(stripeKey()); // set up if there is one.
  } catch (e) { // If it failed:
    stripeProblem = (e as Error).message; // notes the problem.
  } // End of the fallback.
  const xeroNote = typeof params.xero === "string" ? XERO_NOTES[params.xero] : undefined; // The Xero message after coming back from Xero (if any).

  // Numbers on the menu: families on hold, invoices and staff hours to approve.
  const todo = await getToDoCounts(viewer.roles); // The to-do numbers.

  // Late cancels and no-shows that could be waived: Owner and Operations see
  // the list, and only the owner waives (Carla, 20 Nov 2026).
  const canWaive = FULL_ADMIN.includes(viewer.level); // Whether this admin sees the waiver list.
  // Drafting hours this year (Carla, 9 Dec 2026), read only when the invoices section is shown.
  const draftingRows = section === "invoices" ? (((await supabase.rpc("drafting_overview")).data ?? []) as { student_id: string; student_name: string; year_level: string | null; program_minutes: number; extra_minutes: number; used_minutes: number; left_minutes: number }[]) : []; // Each student with drafting time.
  const hr = (m: number) => `${Math.round((m / 60) * 100) / 100} hr`; // Minutes written as hours, e.g. "1.5 hr".
  const waiverRows = canWaive && section === "families" ? (((await supabase.rpc("billing_waiver_list")).data ?? []) as WaiverRow[]) : []; // The list, read only when shown.

  return ( // Shows:
    <>{/* (a group) */}
      {/* The dashboard tabs and admin menu, with this page's own sections shown under its tab: */}
      <DashboardFrame // the dashboard frame:
        role="admin" // the admin dashboard,
        roles={viewer.roles} // the person's roles (for the tabs and numbers),
        current="billing" // this page's tab open,
        sub={section} // on the open section,
        items={SECTIONS.map((s) => ({ ...s, href: `/admin/billing?section=${s.id}`, count: todo.get("billing", s.id) }))} // with this page's sections (and their numbers) under the tab.
      >{/* (end of the frame's settings) */}
        <p className="text-sm">{/* a line: */}
          <TextLink href="/admin/staff">Staff directory</TextLink>{/* the staff directory. */}
        </p>{/* End of the line. */}
        {!canChangeMoney && ( // For Operations admins:
          <p className="rounded-xl bg-zinc-50 px-4 py-3 text-sm text-zinc-700">{/* a grey note: */}
            You can see billing so you can help families and tutors. Only the owner or a Finance admin builds, approves or
            cancels invoices, adds credit, changes split payments or waives a late cancellation. Pass those requests to Carla.{/* (what they can and cannot do) */}
          </p> // End of the note.
        )}{/* End of this part. */}

        {section === "families" && ( // The family billing section:
          <>{/* (a group) */}
            {paused.length > 0 && ( // If any families are paused:
              <Card title="Paused families" description="Support is on hold for these families until they pay.">{/* a card: */}
                <ul className="space-y-1 text-sm">{/* a list: */}
                  {paused.map((f) => ( // for each paused family:
                    <li key={f.id}>{/* a row: */}
                      <strong>{f.name}</strong>, paused since {plainDate(accountOf.get(f.id)?.paused_since)}{/* its name and since when. */}
                    </li> // End of the row.
                  ))}{/* End of the loop. */}
                </ul>{/* End of the list. */}
              </Card> // End of the card.
            )}{/* End of this part. */}
            {familyRows.length === 0 && <Empty>No families yet.</Empty>}{/* No families yet: says so. */}
            {familyRows.map((f) => { // For each family:
              const acct = accountOf.get(f.id); // its billing account,
              const payers = new Map<string, string>(); // its parents (who can pay), by id:
              for (const s of f.students) { // for each student,
                for (const l of s.parent_student_links) payers.set(l.parent_id, l.parent?.account?.full_name ?? "Parent"); // adds each of their parents.
              } // End of the loop.
              const override = overrideOf.get(f.id); // its lifted pause (if any).
              return ( // Shows:
                <Card // a fold-up card:
                  key={f.id} // one per family,
                  collapsible // can fold,
                  defaultOpen={false} // folded to start,
                  title={`${f.name}${acct?.paused ? " (paused)" : ""}`} // the family's name (and paused, if so),
                  description={ // a summary line:
                    acct // if they have an account:
                      ? `${acct.plan_chosen_at ? PLAN_LABELS[acct.plan] : "Plan not chosen yet"}${acct.pending_plan ? ` (changing to ${PLAN_LABELS[acct.pending_plan]} from the next invoice)` : ""} · ${acct.payment_ready ? METHOD_LABELS[acct.method] : "No automatic payment yet"} · Credit ${dollars(balance.get(f.id))}${acct.terms_accepted_at ? "" : " · Terms not accepted yet"}` // the plan (and any booked change), payment method, credit, and whether terms are accepted,
                      : "No billing plan yet" // otherwise no plan yet.
                  } // (end of the summary)
                >{/* (end of the card's settings) */}
                  <p className="mb-4 text-sm text-zinc-600">Students: {f.students.map((s) => s.full_name).join(", ") || "none"}</p>{/* the students' names. */}
                  <SubHeading>Plan and bill payer</SubHeading>{/* a small heading, */}
                  {acct?.pending_plan && ( // if the family booked a plan change:
                    <p className="mb-3 text-sm text-zinc-600">{/* a note: */}
                      The family asked to change to {PLAN_LABELS[acct.pending_plan]} from their next invoice. Saving the plan here
                      sets it straight away and clears that booked change.{/* what is booked, and what saving here does. */}
                    </p> // End of the note.
                  )}{/* End of that part. */}
                  <FamilyPlanForm // the plan and bill payer form:
                    familyId={f.id} // the family,
                    plan={acct?.plan ?? "weekly"} // the plan (weekly to start),
                    billPayerId={acct?.bill_payer_id ?? null} // the bill payer,
                    payers={[...payers].map(([id, name]) => ({ id, name }))} // the parents to choose from.
                  />{/* End of the form. */}
                  {acct && ( // If they have an account:
                    <>{/* (a group) */}
                      <SubHeading>Split payments</SubHeading>{/* a small heading, */}
                      {splitRows.filter((r) => r.family_id === f.id).length > 0 ? ( // if there are split payers:
                        <ul className="mb-3 space-y-2 text-sm">{/* a list: */}
                          <li>{/* the bill payer's row: */}
                            {payers.get(acct.bill_payer_id ?? "") ?? "Bill payer"} (bill payer):{" "}{/* their name, */}
                            {100 - splitRows.filter((r) => r.family_id === f.id).reduce((t, r) => t + r.share_percent, 0)}%{/* and their share (what's left after the others). */}
                          </li>{/* End of the row. */}
                          {splitRows // the split payers:
                            .filter((r) => r.family_id === f.id) // just this family's,
                            .map((r) => ( // each as:
                              <li key={r.account_id} className="flex flex-wrap items-center gap-3">{/* a row: */}
                                <span>{/* (a group) */}
                                  {payers.get(r.account_id) ?? "Payer"}: {r.share_percent}% ·{" "}{/* their name and share, */}
                                  {r.payment_ready ? METHOD_LABELS[r.method] : "no automatic payment yet"}{/* and how they pay. */}
                                </span>{/* End of the group. */}
                                {canChangeMoney && ( // For the owner and Finance admins:
                                  <form action={removeSplit}>{/* a remove form: */}
                                    <input type="hidden" name="family_id" value={f.id} />{/* the family (hidden), */}
                                    <input type="hidden" name="payer_id" value={r.account_id} />{/* the payer (hidden), */}
                                    <Button type="submit">Remove</Button>{/* the remove button. */}
                                  </form> // End of the form.
                                )}{/* End of this part. */}
                              </li> // End of the row.
                            ))}{/* End of the loop. */}
                        </ul> // End of the list.
                      ) : ( // otherwise:
                        <p className="mb-3 text-sm text-zinc-600">The bill payer pays each invoice in full.</p> // the bill payer pays in full.
                      )}{/* End of this part. */}
                      {!canChangeMoney ? null : acct.bill_payer_id ? ( // For the owner and Finance admins, if there's a bill payer:
                        <SplitForm // the add-a-split form:
                          familyId={f.id} // the family,
                          payers={[...payers].filter(([id]) => id !== acct.bill_payer_id).map(([id, name]) => ({ id, name }))} // the other parents to choose from.
                        /> // End of the form.
                      ) : ( // otherwise:
                        <p className="mb-3 text-sm text-zinc-600">Choose a bill payer first to split payments.</p> // says to choose a bill payer first.
                      )}{/* End of this part. */}
                      <SubHeading>Family hourly rate</SubHeading>{/* a small heading, */}
                      {ratesOf(f.id).length > 0 ? ( // if they have kept rates:
                        <p className="mb-3 text-sm">{/* a line: */}
                          {ratesOf(f.id) // their kept rates:
                            .map((r) => `${r.price?.name}: ${dollars(r.amount_cents)}/hr`) // each as price name and hourly amount,
                            .join(", ")}{/* joined with commas. */}
                        </p> // End of the line.
                      ) : ( // otherwise:
                        <p className="mb-3 text-sm text-zinc-600">Pays the price list.</p> // they pay the price list.
                      )}{/* End of this part. */}
                      {canChangeMoney && <KeptRateForm familyId={f.id} prices={sessionPrices} today={adelaideToday()} />}{/* The family hourly rate form (owner and Finance admins, Carla 22 Nov 2026). */}
                      {canChangeMoney && ( // For the owner and Finance admins:
                        <>{/* (a group) */}
                          <SubHeading>Add credit</SubHeading>{/* a small heading, */}
                          <CreditForm familyId={f.id} />{/* the add credit form. */}
                        </> // End of the group.
                      )}{/* End of this part. */}
                      {acct.paused && canOverride && ( // If paused and this admin can lift it:
                        <>{/* (a group) */}
                          <SubHeading>Lift the pause without payment</SubHeading>{/* a small heading, */}
                          <OverrideForm familyId={f.id} />{/* the lift-pause form. */}
                        </> // End of the group.
                      )}{/* End of this part. */}
                      {override && ( // If a pause is lifted:
                        <p className="mt-4 rounded-xl bg-amber-50 px-4 py-3 text-sm text-amber-900">{/* a notice: */}
                          Pause lifted until {plainDate(override.until_on)}: {override.reason}{/* until when and why, */}
                          {override.payment_plan ? ` Plan: ${override.payment_plan}` : ""}{/* and the payment plan (if any). */}
                        </p> // End of the notice.
                      )}{/* End of this part. */}
                    </> // End of the group.
                  )}{/* End of the account part. */}
                </Card> // End of the card.
              ); // End of what's shown for this family.
            })}{/* End of the loop. */}
            {canWaive && ( // For Owner and Operations admins:
              <Card // a fold-up card:
                title="Late-cancel waivers" // its title,
                description="Family cancels and no-shows from the last 60 days and next 14. Each learner gets one waiver a calendar year; after that, see proof first. Only the owner waives one. Tutors never see this." // what it's for,
                collapsible // can fold,
                defaultOpen={false} // folded to start.
              >{/* (end of the card's settings) */}
                {waiverRows.length === 0 ? ( // If there are none:
                  <Empty>No family cancels or no-shows to look at.</Empty> // an empty line.
                ) : ( // Otherwise:
                  <ul className="space-y-4">{/* a list: */}
                    {waiverRows.map((w) => ( // for each session:
                      <li key={w.session_id} className="rounded-xl border border-zinc-200 p-4">{/* a box: */}
                        <p className="text-sm font-medium">{w.student_name}{w.family_name ? ` (${w.family_name})` : ""} · {whenText(w.starts_at)}</p>{/* the learner, family and time, */}
                        <p className="text-sm text-zinc-600">{/* a grey line: */}
                          {noticeText(w)} · {w.credit_percent === null ? "Credit waits for make-up times" : `${w.credit_percent}% credit`} · Waivers this year: {w.used_this_year}{/* the notice, credit and waivers used. */}
                        </p>{/* End of the line. */}
                        {w.waived ? ( // If already waived:
                          <p className="mt-2 text-sm text-emerald-800">Waived: full credit.</p> // says so.
                        ) : w.credit_percent === 100 || !isOwner ? null : ( // Full credit already, or not the owner: nothing to do. Otherwise:
                          <div className="mt-2"><WaiverForm sessionId={w.session_id} needsProof={w.used_this_year >= 1} /></div> // the waiver form (proof needed after the first).
                        )}{/* (end of this part) */}
                      </li> // End of the box.
                    ))}{/* End of the loop. */}
                  </ul> // End of the list.
                )}{/* (end of the list part) */}
              </Card> // End of the card.
            )}{/* End of the waivers card. */}
          </> // End of the group.
        )}{/* End of the family section. */}

        {section === "invoices" && ( // The invoices section:
          <>{/* (a group) */}
            {canChangeMoney && ( // For the owner and Finance admins:
              <Card title="Run billing">{/* a "Run billing" card: */}
                <RunNowForm />{/* the run-now form. */}
              </Card> // End of the card.
            )}{/* End of this part. */}
            <Card // the add-on orders card:
              title="Add-on orders" // its title,
              description={settings.data?.add_ons_shop_from // its explanation:
                ? `Add-ons bought by families in Billing (the shop opened ${plainDate(settings.data.add_ons_shop_from)}). Paid one-off add-ons need to be arranged, then marked delivered. Ongoing add-ons give access by themselves while paid.` // when on: what to do,
                : "The add-ons shop is switched off. Set a start date in Prices and settings once the family terms include add-ons."} // when off: how to switch it on.
            >{/* (end of the card's settings) */}
              {(orders.data ?? []).length === 0 ? ( // if none:
                <Empty>No add-on orders yet.</Empty> // says so.
              ) : ( // otherwise:
                <ul className="space-y-3 text-sm">{/* a list: */}
                  {((orders.data ?? []) as unknown as { id: string; status: string; pay_every: string; subject: string | null; paid_until: string | null; end_note: string | null; created_at: string; delivery_note: string | null; item: { name: string } | null; student: { full_name: string } | null; family: { name: string } | null }[]).map((o) => ( // for each order:
                    <li key={o.id}>{/* a row: */}
                      <p>{/* the words: */}
                        <strong>{o.item?.name ?? "Add-on"}</strong>{o.subject ? ` (${o.subject})` : ""} for {o.student?.full_name ?? "Student"} ({o.family?.name ?? "family"}), {EVERY_NAMES[o.pay_every] ?? o.pay_every}: {ORDER_STATUS_NAMES[o.status] ?? o.status}{/* what, who, how often and where it is up to, */}
                        {o.paid_until && o.pay_every !== "once" ? `, paid until ${plainDate(o.paid_until)}` : ""}{o.end_note ? ` (${o.end_note})` : ""}{o.delivery_note ? ` (${o.delivery_note})` : ""}, bought {plainDate(o.created_at)}{/* how long it is paid for, why it ended or a delivery note, and when it was bought. */}
                      </p>{/* End of the words. */}
                      {o.status === "to_deliver" && ( // If it needs to be delivered:
                        <details className="mt-1">{/* a section that opens when clicked: */}
                          <summary className="cursor-pointer text-brand">Mark delivered</summary>{/* its heading, */}
                          <div className="mt-2"><MarkAddOnDeliveredForm orderId={o.id} /></div>{/* and the form. */}
                        </details> // End of the section.
                      )}{/* End of that part. */}
                    </li> // End of the row.
                  ))}{/* End of the loop. */}
                </ul> // End of the list.
              )}{/* End of this part. */}
            </Card>{/* End of the card. */}
            <Card // the drafting hours card (Carla, 9 Dec 2026):
              title="Drafting hours" // its title,
              description="Drafting feedback time each student has this year: from the Student Success Program (Year 12 20 hr, Year 11 15 hr, Year 10 10 hr, Years 7 to 9 5 hr), bought in the add-ons shop, or added here. Tutors record feedback on My pay as they give it." // what it shows.
              collapsible // (it folds up)
              defaultOpen={false} // (folded to start)
            >{/* (end of the card's settings) */}
              {draftingRows.length === 0 ? ( // if none:
                <Empty>No student has drafting hours this year.</Empty> // says so.
              ) : ( // otherwise:
                <Table headings={["Student", "Program", "Bought or added", "Used", "Left"]}>{/* a table: */}
                  {draftingRows.map((d) => ( // for each student:
                    <tr key={d.student_id}>{/* a row: */}
                      <td>{d.student_name}{d.year_level ? ` (${d.year_level})` : ""}</td>{/* the student and year level, */}
                      <td>{hr(d.program_minutes)}</td>{/* the program's time, */}
                      <td>{hr(d.extra_minutes)}</td>{/* time bought or added, */}
                      <td>{hr(d.used_minutes)}</td>{/* time used, */}
                      <td>{hr(Math.max(0, d.left_minutes))}</td>{/* and time left. */}
                    </tr> // End of the row.
                  ))}{/* End of the loop. */}
                </Table> // End of the table.
              )}{/* End of this part. */}
              {canChangeMoney && ( // For the owner and Finance admins:
                <div className="mt-4">{/* a block: */}
                  <AddDraftingHoursForm students={familyRows.flatMap((f) => f.students.map((st) => ({ id: st.id, name: st.full_name })))} />{/* the add-hours form, with every student. */}
                </div> // End of the block.
              )}{/* End of this part. */}
            </Card>{/* End of the card. */}
            <Card title="Invoices" description="Newest first. Drafts go to Xero on their send date.">{/* the invoices card: */}
              {invoiceRows.length === 0 ? ( // if none:
                <Empty>No invoices yet.</Empty> // says so.
              ) : ( // otherwise:
                <Table headings={["Invoice", "Family", "Sessions", "Due", "Total", "Status", ""]}>{/* a table with these headings: */}
                  {invoiceRows.map((i) => ( // for each invoice:
                    <tr key={i.id}>{/* a row: */}
                      <td>{i.number}</td>{/* its number, */}
                      <td>{i.family_name}</td>{/* the family, */}
                      <td>{/* the sessions cell: */}
                        {plainDate(i.period_start)} to {plainDate(i.period_end)}{/* from and to dates. */}
                      </td>{/* End of the cell. */}
                      <td>{plainDate(i.due_on)}</td>{/* the due date, */}
                      <td>{/* the total cell: */}
                        {dollars(i.total_cents)}{/* the total, */}
                        {i.credit_applied_cents > 0 && <span className="block text-xs text-zinc-500">credit {dollars(i.credit_applied_cents)}</span>}{/* credit used (if any), */}
                        {i.discount_cents > 0 && <span className="block text-xs text-zinc-500">discount {dollars(i.discount_cents)}</span>}{/* discount (if any). */}
                      </td>{/* End of the cell. */}
                      <td>{/* the status cell: */}
                        {STATUS_LABELS[i.status]}{/* the status, */}
                        {i.amended_at && ( // if it was re-priced after a rate change:
                          <span className="block text-xs text-zinc-500">{/* a small note: */}
                            Amended {plainDate(i.amended_at)}{/* when, */}
                            {i.xero_invoice_id && (!i.xero_amended_at || i.xero_amended_at < i.amended_at) ? ", Xero update waiting" : ""}{/* and whether Xero still needs updating. */}
                          </span> // End of the note.
                        )}{/* End of this part. */}
                      </td>{/* End of the cell. */}
                      <td className="space-y-2">{/* the buttons cell: */}
                        {canChangeMoney && (i.status === "draft" || i.status === "awaiting_approval") && ( // if a draft or awaiting approval (owner and Finance only):
                          <form action={approveInvoice}>{/* the approve form: */}
                            <input type="hidden" name="id" value={i.id} />{/* the invoice (hidden), */}
                            <Button type="submit">{i.xero_invoice_id ? "Mark approved" : "Approve and send"}</Button>{/* the button (approve only if already in Xero; otherwise approve and send). */}
                          </form> // End of the form.
                        )}{/* End of this part. */}
                        {canChangeMoney && (i.status === "draft" || i.status === "awaiting_approval" || i.status === "open") && ( // if not yet paid or cancelled (owner and Finance only):
                          <details>{/* a fold-out: */}
                            <summary className="cursor-pointer text-sm text-teal-800">Cancel…</summary>{/* its heading, */}
                            <VoidInvoiceForm id={i.id} />{/* the cancel form. */}
                          </details> // End of the fold-out.
                        )}{/* End of this part. */}
                      </td>{/* End of the cell. */}
                    </tr> // End of the row.
                  ))}{/* End of the loop. */}
                </Table> // End of the table.
              )}{/* End of this part. */}
            </Card>{/* End of the card. */}
            {canChangeMoney && ( // For the owner and Finance admins:
              <Card title="Build an invoice by hand" collapsible defaultOpen={false}>{/* a fold-up card: */}
                <BuildInvoiceForm families={familyRows.filter((f) => accountOf.has(f.id)).map((f) => ({ id: f.id, name: f.name }))} />{/* the build-an-invoice form, for families with an account. */}
              </Card> // End of the card.
            )}{/* End of this part. */}
          </> // End of the group.
        )}{/* End of the invoices section. */}

        {section === "pay" && ( // The staff pay section:
          <PaySection // the pay section:
            periodParam={typeof params.period === "string" ? params.period : null} // the pay period from the address (if any),
            isOwner={isOwner} // whether they're the owner,
            canEdit={canEditPay} // whether they can change pay,
            viewerId={viewer.id} // who is looking (nobody approves their own hours),
            today={adelaideToday()} // and today's date.
          /> // (end of the pay section)
        )}{/* End of the staff pay section. */}

        {section === "prices" && ( // The prices and settings section:
          <>{/* (a group) */}
            <Card title="Prices" description="New invoices use these. Families with a kept rate pay that instead.">{/* the prices card: */}
              <div className="space-y-6">{/* a list: */}
                {(prices.data ?? []).map((p) => ( // for each price:
                  <div key={p.id}>{/* a block: */}
                    <SubHeading>{/* a small heading: */}
                      {p.name} {p.active ? "" : "(not in use)"}{/* the name (and if not in use). */}
                    </SubHeading>{/* End of the heading. */}
                    {isOwner ? ( // if they're the owner:
                      <PriceForm id={p.id} amount={(p.amount_cents / 100).toFixed(2)} gst={p.gst_applies} active={p.active} unit={p.unit} /> // the price form.
                    ) : ( // otherwise:
                      <p className="text-sm">{/* a line: */}
                        {dollars(p.amount_cents)}{/* the amount, */}
                        {p.gst_applies ? " plus GST" : ""}. Only the owner changes prices.{/* plus GST if it applies, and who can change it. */}
                      </p> // End of the line.
                    )}{/* End of this part. */}
                  </div> // End of the block.
                ))}{/* End of the loop. */}
              </div>{/* End of the list. */}
            </Card>{/* End of the card. */}
            <Card title="School terms and holidays" description="Needed for families who pay per term. Each holiday period gets its own invoice.">{/* the school terms card: */}
              {(periods.data ?? []).length === 0 ? ( // if none:
                <Empty>None entered yet.</Empty> // says so.
              ) : ( // otherwise:
                <ul className="mb-4 space-y-1 text-sm">{/* a list: */}
                  {(periods.data ?? []).map((p) => ( // for each term or holiday:
                    <li key={p.id}>{/* a row: */}
                      {p.name} ({p.kind === "term" ? "term" : "holidays"}, {p.state}): {plainDate(p.starts_on)} to {plainDate(p.ends_on)}{/* its name, kind, state and dates. */}
                    </li> // End of the row.
                  ))}{/* End of the loop. */}
                </ul> // End of the list.
              )}{/* End of this part. */}
              <SchoolPeriodForm />{/* the add-a-term form. */}
            </Card>{/* End of the card. */}
            <Card // the booking deposits card:
              title="Booking deposits" // its title,
              description={settings.data?.booking_deposit_from // its explanation:
                ? `Taken for new students whose first booking is confirmed from ${plainDate(settings.data.booking_deposit_from)}. Each equals ${settings.data.booking_deposit_weeks} weeks of the student's sessions. CLG holds it, uses it for their last sessions, and keeps it if the family stops with less notice. If CLG ends the sessions, it all comes back as credit.` // when on: how it works,
                : "Switched off. Set a start date in Settings (below) once the family terms include the booking deposit."} // when off: how to switch it on.
            >{/* (end of the card's settings) */}
              {(deposits.data ?? []).length === 0 ? ( // if none:
                <Empty>No booking deposits yet.</Empty> // says so.
              ) : ( // otherwise:
                <ul className="space-y-1 text-sm">{/* a list: */}
                  {((deposits.data ?? []) as unknown as { id: string; status: string; amount_cents: number; created_at: string; note: string | null; student: { full_name: string } | null }[]).map((d) => ( // for each deposit:
                    <li key={d.id}>{/* a row: */}
                      {d.student?.full_name ?? "Student"}: {dollars(d.amount_cents)}, {DEPOSIT_STATUS_NAMES[d.status] ?? d.status}{d.note ? ` (${d.note})` : ""}, {plainDate(d.created_at)}{/* the student, amount, where it is up to, why, and when it was made. */}
                    </li> // End of the row.
                  ))}{/* End of the loop. */}
                </ul> // End of the list.
              )}{/* End of this part. */}
            </Card>{/* End of the card. */}
            {isOwner && settings.data && ( // For the owner, if settings are read:
              <Card title="Settings">{/* a settings card: */}
                <SettingsForm // the settings form:
                  invoiceMode={settings.data.invoice_mode} // how invoices are sent,
                  overrideBy={settings.data.override_by} // who can lift a pause,
                  showTutor={settings.data.show_tutor_on_invoice} // whether the tutor shows on invoices,
                  planFeesFrom={settings.data.plan_fees_from} // when plan fees start,
                  firstPrepFrom={settings.data.first_prep_from ?? ""} // when first-session preparation pay starts (empty if off),
                  firstPrepMinutes={settings.data.first_prep_minutes} // how many minutes it pays,
                  bookingDepositFrom={settings.data.booking_deposit_from ?? ""} // when booking deposits start (empty if off),
                  bookingDepositWeeks={settings.data.booking_deposit_weeks} // how many weeks of sessions a deposit equals,
                  addOnsShopFrom={settings.data.add_ons_shop_from ?? ""} // and when the add-ons shop opens (empty if off).
                />{/* End of the form. */}
              </Card> // End of the card.
            )}{/* End of this part. */}
          </> // End of the group.
        )}{/* End of the prices section. */}

        {section === "connections" && ( // The connections section:
          <>{/* (a group) */}
            <Card title="Stripe">{/* the Stripe card: */}
              {stripeProblem ? ( // if there's a problem:
                <p className="text-sm text-red-800">{stripeProblem}</p> // the problem.
              ) : stripeReady ? ( // if set up:
                <p className="text-sm">{/* a line: */}
                  Connected{stripeIsTestMode() ? " in test mode: no real money moves." : " for live payments."}{/* connected (and whether in test mode). */}
                </p> // End of the line.
              ) : ( // otherwise:
                <p className="text-sm text-zinc-600">{/* a line: */}
                  Not connected yet. Add STRIPE_SECRET_KEY (a test key, sk_test_...) and STRIPE_WEBHOOK_SECRET in
                  Vercel&apos;s settings. Until then families cannot save a card or pay in the app.{/* what to add, and what's not possible until then. */}
                </p> // End of the line.
              )}{/* End of this part. */}
            </Card>{/* End of the card. */}
            <Card title="Xero">{/* the Xero card: */}
              {xeroNote && <p className="mb-3 text-sm font-medium">{xeroNote}</p>}{/* the message after coming back from Xero (if any), */}
              {xeroProblem && <p className="mb-3 text-sm text-red-800">{xeroProblem}</p>}{/* the Xero problem (if any), */}
              {!xeroConfig() ? ( // if Xero isn't set up:
                <p className="text-sm text-zinc-600">{/* a line: */}
                  Not set up yet. Add XERO_CLIENT_ID, XERO_CLIENT_SECRET, XERO_WEBHOOK_KEY, XERO_STRIPE_CLEARING_ACCOUNT
                  and BILLING_ENCRYPTION_KEY in Vercel&apos;s settings. Until then, approve invoices here and they go
                  straight to the family.{/* what to add, and what happens until then. */}
                </p> // End of the line.
              ) : xeroName ? ( // if connected:
                <p className="text-sm">Connected to {xeroName}.</p> // the organisation's name.
              ) : isOwner ? ( // if not connected and they're the owner:
                <a // a button-style link:
                  href="/api/billing/xero/connect" // to start connecting,
                  className="inline-block rounded-full bg-teal-700 px-5 py-2.5 text-sm font-medium text-white hover:bg-teal-900" // styled as a button.
                >{/* (end of the link's settings) */}
                  Connect Xero{/* its words, */}
                </a> // end of the link.
              ) : ( // otherwise:
                <p className="text-sm text-zinc-600">Not connected. The owner can connect Xero here.</p> // only the owner can connect.
              )}{/* End of this part. */}
            </Card>{/* End of the card. */}
          </> // End of the group.
        )}{/* End of the connections section. */}
      </DashboardFrame>{/* End of the dashboard frame. */}
    </> // End of the group.
  ); // End of what's shown.
} // End of AdminBillingPage.
