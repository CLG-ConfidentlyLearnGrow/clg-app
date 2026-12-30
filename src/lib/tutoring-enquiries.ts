// Summary: shared words and limits for tutoring enquiries (the public
// "Register tutoring interest" form, Carla 12 Dec 2026): who is asking, the
// subjects CLG offers, when to start, what they are interested in, how they
// heard about CLG, where an enquiry is up to, and the collection notice
// version. Used by the public form, the server action and the admin page.
// Each fixed list matches the database (migrations 20261212400100 and
// 20261230400100_interest_form_changes.sql).
// See docs/features/tutoring-enquiries.md.

// Who is sending the enquiry.
export const ENQUIRERS = ["parent", "learner"] as const; // A parent or carer, or the learner (16 or over).
export type Enquirer = (typeof ENQUIRERS)[number]; // One of those (for type checking).
export const ENQUIRER_NAMES: Record<Enquirer, string> = { // who -> words:
  parent: "A parent or carer", // a parent or carer,
  learner: "The learner (aged 16 or over)", // or the learner themselves.
}; // End of the words.

// The most learners one enquiry can name (larger families send a second form or say so in the message).
export const MAX_LEARNERS = 4;

// The subjects CLG offers (Maths and English; Physics for school,
// university and TAFE students; Engineering), plus "other", which needs the
// subject typed in.
export const SUBJECTS = ["maths", "english", "physics", "engineering", "other"] as const; // The fixed list.
export type Subject = (typeof SUBJECTS)[number]; // One of those (for type checking).
export const SUBJECT_NAMES: Record<Subject, string> = { // subject -> words:
  maths: "Mathematics", // maths,
  english: "English", // English,
  physics: "Physics", // physics (school, university or TAFE; Carla 30 Dec 2026),
  engineering: "Engineering", // engineering (no "(university or TAFE)" after it; Carla 30 Dec 2026),
  other: "Something else", // or something else (they say what).
}; // End of the words.

// When they would like to start.
export const START_WHEN = ["asap", "next_term", "later", "not_sure"] as const; // The fixed list ("next term" never goes out of date; Carla 30 Dec 2026).
export type StartWhen = (typeof START_WHEN)[number]; // One of those (for type checking).
export const START_WHEN_NAMES: Record<StartWhen, string> = { // choice -> words:
  asap: "As soon as possible", // straight away,
  next_term: "From the start of next term", // the next school term,
  later: "Later in the year", // later,
  not_sure: "Not sure yet", // or not sure.
}; // End of the words.

// What they are interested in (Carla's list and order, 30 Dec 2026; names
// follow the CLG Packages document; prices are not shown here).
export const INTERESTED_IN = ["student_success", "home_education", "termly", "weekly"] as const; // The fixed list.
export type InterestedIn = (typeof INTERESTED_IN)[number]; // One of those (for type checking).
export const INTERESTED_IN_NAMES: Record<InterestedIn, string> = { // choice -> words:
  student_success: "Student Success Program", // the Student Success Program,
  home_education: "Home Education Program", // the Home Education Program,
  termly: "Tutoring, paid per term", // tutoring paid each term,
  weekly: "Tutoring, paid per week", // tutoring paid each week.
}; // End of the words.

// How they heard about CLG (a drop-down; Carla 30 Dec 2026). Choosing
// "referral" opens a box for the name of the person who referred them.
export const HEARD_FROM = ["facebook", "instagram", "google", "website", "referral", "school", "flyer", "other"] as const; // The fixed list.
export type HeardFrom = (typeof HEARD_FROM)[number]; // One of those (for type checking).
export const HEARD_FROM_NAMES: Record<HeardFrom, string> = { // choice -> words:
  facebook: "Facebook", // Facebook,
  instagram: "Instagram", // Instagram,
  google: "Google search", // a Google search,
  website: "The CLG website", // CLG's website,
  referral: "Referral (someone told me about CLG)", // a person referred them,
  school: "My school", // their school,
  flyer: "A flyer or poster", // a flyer or poster,
  other: "Somewhere else", // somewhere else.
}; // End of the words.

// Where an enquiry is up to, in the order the admin page shows them.
export const ENQUIRY_STATUSES = ["new", "contacted", "joined", "closed"] as const; // The fixed list.
export type EnquiryStatus = (typeof ENQUIRY_STATUSES)[number]; // One of those (for type checking).
export const ENQUIRY_STATUS_NAMES: Record<EnquiryStatus, string> = { // status -> words:
  new: "New", // not yet looked at,
  contacted: "Contacted", // CLG has been in touch,
  joined: "Has a profile", // the family created a profile in the app (set by itself when the profile connects; Carla, 30 Dec 2026),
  closed: "Closed", // not going ahead (or no reply).
}; // End of the words.

// The statuses an admin can choose by hand. "Has a profile" is only set by
// connecting a profile, so it is never chosen from the list (Carla, 30 Dec 2026).
export const MANUAL_STATUSES = ["new", "contacted", "closed"] as const; // The fixed list.
export type ManualStatus = (typeof MANUAL_STATUSES)[number]; // One of those (for type checking).

// Where a learner with a profile is up to in matching, in words. These are
// the Matching page's stages (the least far along subject counts), plus a
// profile with no learner or no subject yet.
export const STAGE_NAMES: Record<string, string> = { // stage -> words:
  profile: "Profile made, no learner connected yet", // a profile, but no learner on the enquiry is connected,
  no_subjects: "No subjects added yet", // a learner with no subjects,
  needs_tutor: "Needs a tutor", // asked for a subject, nothing offered yet,
  waitlist: "Waitlist", // waiting for a suitable tutor,
  tutor_to_confirm: "Offer waiting for a reply", // an offer waits for the tutor or the family,
  assigned: "Matched, no time booked yet", // a tutor is assigned, no weekly time yet,
  active: "Matched, sessions running", // weekly sessions are running.
}; // End of the words.

// Who can see a learner note (Carla, 30 Dec 2026).
export const NOTE_AUDIENCES = ["admins", "tutors"] as const; // The fixed list.
export type NoteAudience = (typeof NOTE_AUDIENCES)[number]; // One of those (for type checking).
export const NOTE_AUDIENCE_NAMES: Record<NoteAudience, string> = { // audience -> words:
  admins: "Admins only", // the owner, Operations and Support admins,
  tutors: "Tutors and admins", // the same admins, and the learner's current tutors.
}; // End of the words.

// One learner note, as the pages read it.
export type LearnerNote = {
  id: string; // its id,
  student_id: string | null; // the learner's student record (empty while it sits on an enquiry),
  enquiry_id: string | null; // the enquiry it sits on (until the learner has a profile),
  learner_index: number | null; // which learner on the enquiry it is about,
  seen_by: NoteAudience; // who can see it,
  body: string; // the words,
  written_by: string | null; // who wrote it,
  written_at: string; // and when.
}; // End of the shape.

// The version of the collection notice on the form. Change it when the notice changes.
export const ENQUIRY_NOTICE_VERSION = "2026-12-30";
