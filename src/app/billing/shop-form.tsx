// Summary: the add-ons shop forms on the families' Billing page (Carla,
// 4 Dec 2026): buy an add-on for a student, and cancel one. The prices shown
// come from CLG's price list, so a change in Billing, Prices shows here
// straight away.
//
"use client"; // Runs in the browser, so the form can change as choices are made and show its result straight away.

import { useState } from "react"; // React's helper for remembering a choice on screen.
import { buyAddOn, cancelAddOn } from "@/app/actions/add-ons-shop"; // The server actions that buy and cancel an add-on.
import { ActionForm } from "@/components/action-form"; // The form that sends to a server action and shows its reply.
import { Field, Select } from "@/components/ui"; // The text box and drop-down list.
import { dollars } from "@/lib/billing/money"; // Shows cents as dollars.

// One add-on on offer, with its prices in cents.
export type ShopItem = { // The shape:
  code: string; // its short name,
  name: string; // its name,
  description: string | null; // what it is,
  kind: "once" | "ongoing"; // one-off or ongoing,
  per_subject: boolean; // whether a subject must be named,
  once: number | null; // the one-off price,
  week: number | null; // the weekly price,
  term: number | null; // the per term price,
  year: number | null; // and the yearly price.
}; // End of the shape.

// The words for how often an ongoing add-on is paid.
const EVERY = [ // The choices:
  { value: "week", label: "Weekly" }, // weekly,
  { value: "term", label: "Per term" }, // per term,
  { value: "year", label: "Yearly" }, // yearly.
] as const; // End of the choices (fixed).

// The form to buy an add-on: choose the student, the add-on, how often to
// pay (ongoing only) and the subject (materials only).
export function BuyAddOnForm({ students, items }: { students: { id: string; name: string }[]; items: ShopItem[] }) { // Takes the family's students and the add-ons on offer.
  const [code, setCode] = useState(items[0]?.code ?? ""); // Remembers which add-on is chosen (the first to start).
  const item = items.find((i) => i.code === code); // The chosen add-on's details.
  return ( // Shows:
    <ActionForm action={buyAddOn} submitLabel="Buy add-on">{/* a form that buys it: */}
      <Select label="Student" name="student_id" required>{/* a drop-down of the family's students: */}
        {students.map((s) => ( // for each student:
          <option key={s.id} value={s.id}>{s.name}</option> // their name.
        ))}{/* End of the students. */}
      </Select>{/* End of the drop-down. */}
      <Select label="Add-on" name="item" value={code} onChange={(e) => setCode(e.target.value)} required>{/* a drop-down of the add-ons, remembering the choice: */}
        <optgroup label="One-off">{/* the one-off add-ons: */}
          {items.filter((i) => i.kind === "once").map((i) => ( // for each one:
            <option key={i.code} value={i.code}>{i.name}: {dollars(i.once)}</option> // its name and price.
          ))}{/* End of the one-offs. */}
        </optgroup>{/* End of the group. */}
        <optgroup label="Ongoing (renews until you cancel)">{/* the ongoing add-ons: */}
          {items.filter((i) => i.kind === "ongoing").map((i) => ( // for each one:
            <option key={i.code} value={i.code}>{i.name}: from {dollars(i.week)} a week</option> // its name and weekly price.
          ))}{/* End of the ongoing ones. */}
        </optgroup>{/* End of the group. */}
      </Select>{/* End of the drop-down. */}
      {item?.description && <p className="text-sm text-zinc-600">{item.description}</p>}{/* what the chosen add-on is, */}
      {item?.kind === "once" ? ( // a one-off:
        <input type="hidden" name="pay_every" value="once" /> // paid once (hidden),
      ) : ( // ongoing:
        <Select label="How often to pay" name="pay_every" required defaultValue="week">{/* a drop-down of how often: */}
          {EVERY.map((e) => ( // for each choice:
            <option key={e.value} value={e.value}>{e.label}: {dollars(item?.[e.value] ?? 0)}</option> // its name and price.
          ))}{/* End of the choices. */}
        </Select> // End of the drop-down.
      )}{/* End of the choice. */}
      {item?.per_subject && ( // materials:
        <Field label="Subject" name="subject" required maxLength={100} placeholder="For example, Mathematical Methods" /> // the subject, needed.
      )}{/* End of that part. */}
      <p className="text-xs text-zinc-500">{/* a small grey note: */}
        One-off add-ons are invoiced straight away and CLG arranges them once paid. Ongoing add-ons start once paid and
        renew at the end of each period until you cancel. Per term covers the school holidays after the term; bought part
        way through a term, you pay only for the weeks left (never more than the term price). You can cancel at any time:
        it stops at the end of the period you have paid for. Payments are separate from tutoring and taken from your saved
        card or bank account.{/* how it works, in plain words. */}
      </p>{/* End of the note. */}
    </ActionForm> // End of the form.
  ); // End of what is shown.
} // End of BuyAddOnForm.

// A button that cancels an add-on.
export function CancelAddOnForm({ orderId, label }: { orderId: string; label: string }) { // Takes the order's id and the button's words.
  return ( // Shows:
    <ActionForm action={cancelAddOn} submitLabel={label}>{/* a form that cancels it, */}
      <input type="hidden" name="order_id" value={orderId} />{/* with the order's id (hidden). */}
    </ActionForm> // End of the form.
  ); // End of what is shown.
} // End of CancelAddOnForm.
