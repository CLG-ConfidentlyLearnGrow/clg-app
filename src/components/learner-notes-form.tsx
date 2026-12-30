// Summary: the form for adding a learner note (Carla, 30 Dec 2026). Used on
// a tutoring enquiry (choosing which learner) and on a learner's progress
// page. Front-desk admins choose who can see it; tutors add notes that
// tutors and admins can see.
//
"use client"; // Runs in the browser, so the form can show its result straight away.

import { addLearnerNote } from "@/app/actions/tutoring-enquiries"; // The server action that saves the note.
import { ActionForm } from "@/components/action-form"; // The form that sends to a server action and shows its reply.
import { Select, TextArea } from "@/components/ui"; // A list and a multi-line box.
import { NOTE_AUDIENCES, NOTE_AUDIENCE_NAMES } from "@/lib/tutoring-enquiries"; // Who can see a note, and the words.

// The note form. Give studentId for a learner's page, or enquiryId and the
// enquiry's learners for an enquiry. tutorOnly hides the "who can see" choice.
export function LearnerNoteForm({ studentId, enquiryId, learners, tutorOnly }: { studentId?: string; enquiryId?: string; learners?: { index: number; label: string }[]; tutorOnly?: boolean }) {
  return ( // Shows:
    <ActionForm action={addLearnerNote} submitLabel="Add note">{/* a form that saves the note: */}
      {studentId && <input type="hidden" name="student_id" value={studentId} />}{/* the learner (hidden), on a learner's page, */}
      {enquiryId && <input type="hidden" name="enquiry_id" value={enquiryId} />}{/* or the enquiry (hidden), */}
      {enquiryId && learners && learners.length > 1 && ( // with more than one learner on the enquiry:
        <Select label="About" name="learner" defaultValue="0">{/* which learner it is about: */}
          {learners.map((l) => <option key={l.index} value={l.index}>{l.label}</option>)}{/* each learner. */}
        </Select> // End of the list.
      )}{/* (with one learner, it is about them) */}
      {enquiryId && learners && learners.length <= 1 && <input type="hidden" name="learner" value="0" />}{/* (the only learner) */}
      {tutorOnly ? ( // For tutors:
        <input type="hidden" name="seen_by" value="tutors" /> // the note is seen by tutors and admins,
      ) : ( // For admins:
        <Select label="Who can see it" name="seen_by" defaultValue="admins">{/* a choice: */}
          {NOTE_AUDIENCES.map((a) => <option key={a} value={a}>{NOTE_AUDIENCE_NAMES[a]}</option>)}{/* admins only, or tutors and admins. */}
        </Select> // End of the list.
      )}{/* End of the choice. */}
      <TextArea label="Note" name="body" rows={3} maxLength={4000} required hint={tutorOnly ? "For example: goals agreed, what works well, what to try next. Other tutors of this learner and CLG admins can see it. The family cannot." : "For example: when you called, goals they mentioned, what works for the learner. Families do not see these notes in the app."} />{/* the note. */}
    </ActionForm> // End of the form.
  ); // End of what's shown.
} // End of LearnerNoteForm.
