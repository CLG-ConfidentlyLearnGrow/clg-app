// Summary: admin billing forms: family plan, split payers, kept rates, credits, pauses, invoices,
// the billing run, prices, school periods and settings.
//
"use client"; // Runs in the browser, so the forms can show their result straight away.

import { // The server actions for these forms:
  addCredit, // add a credit,
  addSchoolPeriod, // add a school term or holiday,
  buildInvoice, // build an invoice,
  overridePause, // lift a pause,
  runBillingNow, // run billing now,
  saveBillingSettings, // save billing settings,
  saveFamilyBilling, // save a family's plan,
  saveKeptRate, // save a kept rate,
  savePrice, // save a price,
  saveSplit, // save a split,
  voidInvoice, // cancel an invoice,
  waiveLateCancel, // waive a late cancellation.
} from "@/app/actions/billing"; // (end of the list)
import { addDraftingHours } from "@/app/actions/drafting"; // The server action that adds drafting hours (Carla, 9 Dec 2026).
import { markAddOnDelivered } from "@/app/actions/add-ons-shop"; // The server action that marks a one-off add-on delivered (Carla, 4 Dec 2026).
import { ActionForm } from "@/components/action-form"; // The form that sends to a server action and shows its reply.
import { Field, Select, TextArea } from "@/components/ui"; // The input box, drop-down list and larger text box.
import { PLAN_LABELS } from "@/lib/billing/money"; // The names of each payment plan.

type Option = { id: string; name: string }; // An item in a drop-down: its id and name.

// The form for a family's payment plan and bill payer.
export function FamilyPlanForm({
  familyId, // the family,
  plan, // their current plan,
  billPayerId, // the current bill payer,
  payers, // and the people who can pay.
}: { // (their types:)
  familyId: string; // an id,
  plan: string; // text,
  billPayerId: string | null; // an id or nothing,
  payers: Option[]; // a list of people.
}) { // (end of the settings)
  return ( // Shows:
    <ActionForm action={saveFamilyBilling} submitLabel="Save plan">{/* a form that saves the plan: */}
      <input type="hidden" name="family_id" value={familyId} />{/* the family (hidden), */}
      <div className="grid gap-3 sm:grid-cols-2">{/* two columns on wider screens: */}
        <Select label="How often they pay" name="plan" defaultValue={plan}>{/* a drop-down of plans: */}
          {Object.entries(PLAN_LABELS).map(([value, label]) => ( // for each plan:
            <option key={value} value={value}>{/* an option: */}
              {label}{/* its name. */}
            </option> // (end of the option)
          ))}{/* End of the loop. */}
        </Select>{/* End of the drop-down. */}
        <Select label="Bill payer" name="bill_payer_id" defaultValue={billPayerId ?? ""}>{/* A drop-down of bill payers: */}
          <option value="">Not chosen yet</option>{/* not chosen yet, */}
          {payers.map((p) => ( // for each person:
            <option key={p.id} value={p.id}>{/* an option: */}
              {p.name}{/* their name. */}
            </option> // (end of the option)
          ))}{/* End of the loop. */}
        </Select>{/* End of the drop-down. */}
      </div>{/* End of the columns. */}
    </ActionForm> // End of the form.
  ); // End of what's shown.
} // End of FamilyPlanForm.

// The form for adding a second payer and their share.
export function SplitForm({ familyId, payers }: { familyId: string; payers: Option[] }) {
  return ( // Shows:
    <ActionForm action={saveSplit} submitLabel="Save split">{/* a form that saves the split: */}
      <input type="hidden" name="family_id" value={familyId} />{/* the family (hidden), */}
      <div className="grid gap-3 sm:grid-cols-2">{/* two columns on wider screens: */}
        <Select label="Also pays" name="payer_id" required defaultValue="">{/* a drop-down of people: */}
          <option value="" disabled>{/* a blank first option that can't be picked: */}
            Choose…{/* "Choose…", */}
          </option>{/* (end of the option) */}
          {payers.map((p) => ( // for each person:
            <option key={p.id} value={p.id}>{/* an option: */}
              {p.name}{/* their name. */}
            </option> // (end of the option)
          ))}{/* End of the loop. */}
        </Select>{/* End of the drop-down. */}
        <Field label="Their share (%)" name="share" inputMode="numeric" required placeholder="50" />{/* Their share as a percentage. */}
      </div>{/* End of the columns. */}
      <p className="text-xs text-zinc-500">{/* A small grey note: */}
        The bill payer pays the rest. Each payer saves their own card or bank debit and sees only their own share and
        payments. Applies to invoices made from now on.{/* how splits work. */}
      </p>{/* End of the note. */}
    </ActionForm> // End of the form.
  ); // End of what's shown.
} // End of SplitForm.

// The form for a family's own hourly rate (an existing family's kept rate,
// or any agreed rate). Changing it re-prices unpaid invoices from the date
// chosen, and an invoice already sent is amended and sent again.
export function KeptRateForm({ familyId, prices, today }: { familyId: string; prices: Option[]; today: string }) {
  return ( // Shows:
    <ActionForm action={saveKeptRate} submitLabel="Save hourly rate">{/* a form that saves the family's hourly rate: */}
      <input type="hidden" name="family_id" value={familyId} />{/* the family (hidden), */}
      <div className="grid gap-3 sm:grid-cols-2">{/* two columns on wider screens: */}
        <Select label="Price" name="price_item_id" defaultValue={prices[0]?.id}>{/* a drop-down of prices: */}
          {prices.map((p) => ( // for each price:
            <option key={p.id} value={p.id}>{/* an option: */}
              {p.name}{/* its name. */}
            </option> // (end of the option)
          ))}{/* End of the loop. */}
        </Select>{/* End of the drop-down. */}
        <Field label="Their hourly rate ($)" name="amount" inputMode="decimal" hint="Leave empty to go back to the price list." />{/* Their hourly rate (blank removes it). */}
        <Field label="Applies to sessions from" name="from" type="date" defaultValue={today} hint="Unpaid invoices with sessions from this date are updated. A higher rate cannot start before today." />{/* The first session date it applies to. */}
      </div>{/* End of the columns. */}
      <p className="text-xs text-zinc-600">{/* A small note: */}
        If an updated invoice was already sent, the family is told the new total and the amended invoice is emailed
        from Xero. Paid invoices do not change: a lower rate gives the family credit for the difference.{/* what happens to sent and paid invoices. */}
      </p>{/* End of the note. */}
      <Field label="Note (optional)" name="note" maxLength={500} placeholder="For example: existing family, kept rate" />{/* A note (optional). */}
    </ActionForm> // End of the form.
  ); // End of what's shown.
} // End of KeptRateForm.

// The form for giving a family a credit.
export function CreditForm({ familyId }: { familyId: string }) {
  return ( // Shows:
    <ActionForm action={addCredit} submitLabel="Add credit">{/* a form that adds the credit: */}
      <input type="hidden" name="family_id" value={familyId} />{/* the family (hidden), */}
      <div className="grid gap-3 sm:grid-cols-2">{/* two columns on wider screens: */}
        <Field label="Amount ($)" name="amount" inputMode="decimal" required />{/* the amount, */}
        <Field label="Reason" name="note" required minLength={5} maxLength={500} />{/* the reason. */}
      </div>{/* End of the columns. */}
    </ActionForm> // End of the form.
  ); // End of what's shown.
} // End of CreditForm.

// The form for lifting a family's pause without payment.
export function OverrideForm({ familyId }: { familyId: string }) {
  return ( // Shows:
    <ActionForm action={overridePause} submitLabel="Lift the pause">{/* a form that lifts the pause: */}
      <input type="hidden" name="family_id" value={familyId} />{/* the family (hidden), */}
      <p className="text-sm text-zinc-600">{/* a grey note: */}
        Only lift a pause without payment when there is a new due date or an agreed payment plan. If it is not paid
        by the date you choose, the pause comes back on its own.{/* when to use this, and what happens if it isn't paid. */}
      </p>{/* End of the note. */}
      <Field label="Reason" name="reason" required minLength={5} maxLength={500} />{/* The reason, */}
      <Field label="New due date, or next plan payment date" name="until" type="date" required />{/* the new due date, */}
      <TextArea label="Payment plan (if agreed)" name="payment_plan" maxLength={1000} placeholder="For example: $100 a week each Friday until paid" />{/* and the payment plan (if agreed). */}
    </ActionForm> // End of the form.
  ); // End of what's shown.
} // End of OverrideForm.

// The form for waiving the late-cancellation rule on one session.
export function WaiverForm({ sessionId, needsProof }: { sessionId: string; needsProof: boolean }) {
  return ( // Shows:
    <ActionForm action={waiveLateCancel} submitLabel="Waive">{/* a form that waives it: */}
      <input type="hidden" name="session_id" value={sessionId} />{/* the session (hidden), */}
      <Field label="Why (no health details)" name="reason" required minLength={5} maxLength={500} />{/* the reason, */}
      {needsProof && ( // if this learner has already had this year's waiver:
        <label className="flex items-center gap-2 text-sm">{/* a tick box line: */}
          <input type="checkbox" name="proof_seen" required /> Proof seen and explained to me (do not keep a copy){/* proof must be seen; no copy kept. */}
        </label> // End of the line.
      )}{/* (end of the proof tick box) */}
    </ActionForm> // End of the form.
  ); // End of what's shown.
} // End of WaiverForm.

// The form for building an invoice by hand.
export function BuildInvoiceForm({ families }: { families: Option[] }) {
  return ( // Shows:
    <ActionForm action={buildInvoice} submitLabel="Build invoice">{/* a form that builds the invoice: */}
      <p className="text-sm text-zinc-600">{/* a grey note: */}
        The daily run builds invoices on its own. Use this for an upfront booking or a one-off. Each session in the
        dates becomes one line; sessions already billed are skipped.{/* when to use this and how lines are made. */}
      </p>{/* End of the note. */}
      <Select label="Family" name="family_id" required defaultValue="">{/* A drop-down of families: */}
        <option value="" disabled>{/* a blank first option that can't be picked: */}
          Choose…{/* "Choose…", */}
        </option>{/* (end of the option) */}
        {families.map((f) => ( // for each family:
          <option key={f.id} value={f.id}>{/* an option: */}
            {f.name}{/* its name. */}
          </option> // (end of the option)
        ))}{/* End of the loop. */}
      </Select>{/* End of the drop-down. */}
      <div className="grid gap-3 sm:grid-cols-2">{/* Two columns on wider screens: */}
        <Field label="From" name="from" type="date" required />{/* from, */}
        <Field label="To" name="to" type="date" required />{/* to. */}
      </div>{/* End of the columns. */}
    </ActionForm> // End of the form.
  ); // End of what's shown.
} // End of BuildInvoiceForm.

// A button to run billing now.
export function RunNowForm() {
  return ( // Shows:
    <ActionForm action={runBillingNow} submitLabel="Run billing now">{/* a form that runs billing: */}
      <p className="text-sm text-zinc-600">{/* a grey note: */}
        Billing runs by itself every morning. This runs it now: builds invoices due to go out, gives cancellation
        credits, sends invoices to Xero, charges saved cards and bank debits that are due, and updates pauses.{/* what the run does. */}
      </p>{/* End of the note. */}
    </ActionForm> // End of the form.
  ); // End of what's shown.
} // End of RunNowForm.

// The form for cancelling an invoice with a reason.
export function VoidInvoiceForm({ id }: { id: string }) {
  return ( // Shows:
    <ActionForm action={voidInvoice} submitLabel="Cancel invoice">{/* a form that cancels it: */}
      <input type="hidden" name="id" value={id} />{/* which invoice (hidden), */}
      <Field label="Reason" name="reason" required minLength={5} maxLength={500} />{/* the reason. */}
    </ActionForm> // End of the form.
  ); // End of what's shown.
} // End of VoidInvoiceForm.

// The form for one price.
export function PriceForm({
  id, // which price,
  amount, // its amount,
  gst, // whether GST applies,
  active, // whether it is in use,
  unit, // and what it is charged per (hour, or once per invoice).
}: { // (their types:)
  id: string; // an id,
  amount: string; // text,
  gst: boolean; // true or false,
  active: boolean; // true or false,
  unit: string; // text.
}) { // (end of the settings)
  return ( // Shows:
    <ActionForm action={savePrice} submitLabel="Save">{/* a form that saves the price: */}
      <input type="hidden" name="id" value={id} />{/* which price (hidden), */}
      <Field label={unit === "hour" ? "Price per hour ($, including any GST)" : "Price ($, including any GST)"} name="amount" defaultValue={amount} inputMode="decimal" required />{/* the price (per hour for session prices), */}
      <label className="flex items-center gap-2 text-sm">{/* a line holding: */}
        <input type="checkbox" name="gst_applies" defaultChecked={gst} /> GST applies{/* a tick box for GST. */}
      </label>{/* End of the line. */}
      <label className="flex items-center gap-2 text-sm">{/* A line holding: */}
        <input type="checkbox" name="active" defaultChecked={active} /> In use{/* a tick box for "in use". */}
      </label>{/* End of the line. */}
    </ActionForm> // End of the form.
  ); // End of what's shown.
} // End of PriceForm.

// The form for adding a school term or holidays.
export function SchoolPeriodForm() {
  return ( // Shows:
    <ActionForm action={addSchoolPeriod} submitLabel="Add">{/* a form that adds it: */}
      <div className="grid gap-3 sm:grid-cols-2">{/* two columns on wider screens: */}
        <Field label="Name" name="name" required placeholder="Term 1 2027" />{/* its name, */}
        <Select label="Type" name="kind" defaultValue="term">{/* a drop-down of type: */}
          <option value="term">School term</option>{/* school term, */}
          <option value="holidays">School holidays</option>{/* school holidays. */}
        </Select>{/* End of the drop-down. */}
        <Field label="Starts" name="starts_on" type="date" required />{/* When it starts, */}
        <Field label="Ends" name="ends_on" type="date" required />{/* when it ends. */}
      </div>{/* End of the columns. */}
      <input type="hidden" name="state" value="SA" />{/* South Australia (hidden). */}
    </ActionForm> // End of the form.
  ); // End of what's shown.
} // End of SchoolPeriodForm.

// The form for billing settings.
export function SettingsForm({
  invoiceMode, // how new invoices go to Xero,
  overrideBy, // who can lift a pause,
  showTutor, // whether to show the tutor on invoices,
  planFeesFrom, // the first session date plan fees apply to,
  firstPrepFrom, // the first session date first-session preparation is paid from,
  firstPrepMinutes, // the minutes it pays,
  bookingDepositFrom, // the day booking deposits start (empty when off),
  bookingDepositWeeks, // how many weeks of sessions a deposit equals,
  addOnsShopFrom, // and the day the add-ons shop opens (empty when off).
}: { // (their types:)
  invoiceMode: string; // text,
  overrideBy: string; // text,
  showTutor: boolean; // true or false,
  planFeesFrom: string; // a date (YYYY-MM-DD),
  firstPrepFrom: string; // a date (YYYY-MM-DD), or empty when off,
  firstPrepMinutes: number; // a number of minutes,
  bookingDepositFrom: string; // a date (YYYY-MM-DD), or empty when off,
  bookingDepositWeeks: number; // a number of weeks,
  addOnsShopFrom: string; // a date (YYYY-MM-DD), or empty when off.
}) { // (end of the settings)
  return ( // Shows:
    <ActionForm action={saveBillingSettings} submitLabel="Save settings">{/* a form that saves the settings: */}
      <Select label="New invoices in Xero" name="invoice_mode" defaultValue={invoiceMode}>{/* a drop-down for new invoices: */}
        <option value="awaiting_approval">Wait for my approval (pilot)</option>{/* wait for approval, */}
        <option value="send">Approve and send automatically</option>{/* send automatically. */}
      </Select>{/* End of the drop-down. */}
      <Select label="Who can lift a pause without payment" name="override_by" defaultValue={overrideBy}>{/* A drop-down for who can lift a pause: */}
        <option value="owner">Only the owner</option>{/* only the owner, */}
        <option value="admin">Any admin</option>{/* any admin. */}
      </Select>{/* End of the drop-down. */}
      <label className="flex items-center gap-2 text-sm">{/* A line holding: */}
        <input type="checkbox" name="show_tutor_on_invoice" defaultChecked={showTutor} /> Show the tutor&apos;s first
        name on invoice lines{/* a tick box to show the tutor's first name on invoices. */}
      </label>{/* End of the line. */}
      <Field // A date box:
        label="Plan fees start from" // its label,
        name="plan_fees_from" // the setting it saves,
        type="date" // a date,
        defaultValue={planFeesFrom} // the current date,
        required // always needed,
        hint="Monthly and weekly invoices whose first session is on or after this date get the plan fee (see Prices). Make sure the family terms mention the fee first." // what it does.
      />{/* End of the date box. */}
      <Field // A date box:
        label="First-session preparation pay starts from" // its label,
        name="first_prep_from" // the setting it saves,
        type="date" // a date,
        defaultValue={firstPrepFrom} // the current date (empty when off),
        hint="Tutors are paid preparation time for their first session with a student, and their first session together each year, from this date. Leave it empty to switch it off." // what it does (Carla, 3 Dec 2026).
      />{/* End of the date box. */}
      <Field // A number box:
        label="First-session preparation minutes" // its label,
        name="first_prep_minutes" // the setting it saves,
        type="number" // a number,
        min={0} // no less than 0,
        max={120} // no more than 2 hours,
        defaultValue={String(firstPrepMinutes)} // the current minutes,
        required // always needed,
        hint="Paid at the tutor's rate for the session's level. CLG's rule is 30 minutes." // what it does.
      />{/* End of the number box. */}
      <Field // A date box:
        label="Booking deposits from" // its label,
        name="booking_deposit_from" // the setting it saves,
        type="date" // a date,
        defaultValue={bookingDepositFrom} // the current date (empty when off),
        hint="New students on weekly, monthly or per term plans whose first booking is confirmed on or after this date pay a booking deposit. CLG holds it and uses it for their last sessions, and keeps it if the family stops with less notice than the deposit covers. Students already with CLG before this date never pay it, and Student Success Program students keep their own deposit. Leave it empty until the family terms include the deposit." // what it does (Carla, 3 Dec 2026).
      />{/* End of the date box. */}
      <Field // A number box:
        label="Booking deposit weeks" // its label,
        name="booking_deposit_weeks" // the setting it saves,
        type="number" // a number,
        min={1} // at least 1 week,
        max={4} // at most 4 weeks,
        defaultValue={String(bookingDepositWeeks)} // the current weeks,
        required // always needed,
        hint="The deposit equals this many weeks of the student's sessions and pays for their last weeks. A family must give this many weeks' notice to get it back. CLG's rule is 2 weeks." // what it does.
      />{/* End of the number box. */}
      <Field // A date box:
        label="Add-ons shop from" // its label,
        name="add_ons_shop_from" // the setting it saves,
        type="date" // a date,
        defaultValue={addOnsShopFrom} // the current date (empty when off),
        hint="From this date, the people who pay for a family can buy add-ons in Billing: one-off add-ons (drafting feedback, reviews, subject selection, holiday packs, practice exams) and ongoing ones paid weekly, per term or yearly (materials, question sheets, things to do at home). Prices are in Prices above. Leave it empty until the family terms include add-ons." // what it does (Carla, 4 Dec 2026).
      />{/* End of the date box. */}
    </ActionForm> // End of the form.
  ); // End of what's shown.
} // End of SettingsForm.

// The form an admin uses to mark a paid one-off add-on as delivered, with
// an optional note (for example "Emailed the holiday pack").
export function MarkAddOnDeliveredForm({ orderId }: { orderId: string }) { // Takes the order's id.
  return ( // Shows:
    <ActionForm action={markAddOnDelivered} submitLabel="Mark delivered">{/* a form that marks it delivered: */}
      <input type="hidden" name="order_id" value={orderId} />{/* the order's id (hidden), */}
      <Field label="Note (optional)" name="note" maxLength={500} placeholder="For example, emailed the pack on Monday" />{/* and a note. */}
    </ActionForm> // End of the form.
  ); // End of what's shown.
} // End of MarkAddOnDeliveredForm.

// The form the owner or a Finance admin uses to add drafting hours to a
// student's balance for this year (for example as a goodwill gesture).
export function AddDraftingHoursForm({ students }: { students: { id: string; name: string }[] }) { // Takes every student.
  return ( // Shows:
    <ActionForm action={addDraftingHours} submitLabel="Add drafting hours">{/* a form that adds the hours: */}
      <Select label="Student" name="student_id" required defaultValue="">{/* the student: */}
        <option value="" disabled>Choose one</option>{/* a prompt to choose, */}
        {[...students].sort((a, b) => a.name.localeCompare(b.name)).map((s) => ( // each student, by name:
          <option key={s.id} value={s.id}>{s.name}</option> // their name.
        ))}{/* End of the students. */}
      </Select>{/* End of the drop-down. */}
      <Field label="Hours" name="hours" inputMode="decimal" required placeholder="2" hint="In 15-minute steps, for this year." />{/* the hours, */}
      <Field label="Reason" name="note" required maxLength={300} placeholder="For example, goodwill for a cancelled session" />{/* and why. */}
    </ActionForm> // End of the form.
  ); // End of what's shown.
} // End of AddDraftingHoursForm.
