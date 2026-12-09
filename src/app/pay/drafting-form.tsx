// Summary: the form on My pay where a tutor records drafting feedback they
// gave a student (Carla, 9 Dec 2026). Each student shows the drafting time
// they have left this year.
//
"use client"; // Runs in the browser, so the form can show its result straight away.

import { logDrafting } from "@/app/actions/drafting"; // The server action that records it.
import { ActionForm } from "@/components/action-form"; // The form that sends to a server action and shows its reply.
import { Field, Select } from "@/components/ui"; // The text box and drop-down list.

// Shows the drafting form: student (with time left), day, hours and what was reviewed.
export function DraftingForm({ today, students }: { today: string; students: { id: string; name: string; left: number }[] }) { // Takes today and the tutor's students with minutes left.
  return ( // Shows:
    <ActionForm action={logDrafting} submitLabel="Record drafting feedback">{/* a form that records it: */}
      <Select label="Student" name="student_id" required defaultValue="">{/* the student: */}
        <option value="" disabled>Choose one</option>{/* a prompt to choose, */}
        {students.map((s) => ( // each student:
          <option key={s.id} value={s.id}>{s.name} ({Math.round((s.left / 60) * 100) / 100} hr left this year)</option> // their name and time left.
        ))}{/* End of the students. */}
      </Select>{/* End of the drop-down. */}
      <div className="grid gap-3 sm:grid-cols-2">{/* Two columns on wider screens: */}
        <Field label="Day" name="day" type="date" required max={today} defaultValue={today} />{/* the day (today or earlier), */}
        <Field label="Hours" name="hours" inputMode="decimal" required placeholder="1.5" hint="In 15-minute steps, for example 0.75 or 1.5." />{/* the hours. */}
      </div>{/* End of the columns. */}
      <Field label="What did you review?" name="note" required maxLength={300} placeholder="For example, English essay, second draft" />{/* what was reviewed. */}
    </ActionForm> // End of the form.
  ); // End of what is shown.
} // End of DraftingForm.
