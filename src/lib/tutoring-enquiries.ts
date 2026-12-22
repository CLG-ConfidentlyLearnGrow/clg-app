// Summary: shared words and limits for tutoring enquiries (the public
// "Register tutoring interest" form, Carla 12 Dec 2026): who is asking, the
// subjects CLG offers, how and when, what they are interested in, where an
// enquiry is up to, and the collection notice version. Used by the public
// form, the server action and the admin page. Each fixed list matches the
// database (supabase/migrations/20261212400100_tutoring_enquiries.sql).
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

// The subjects CLG offers (Advertising document: Reception to Year 12 Maths
// and English; university and TAFE Physics and Engineering), plus "other".
export const SUBJECTS = ["maths", "english", "physics", "engineering", "other"] as const; // The fixed list.
export type Subject = (typeof SUBJECTS)[number]; // One of those (for type checking).
export const SUBJECT_NAMES: Record<Subject, string> = { // subject -> words:
  maths: "Mathematics", // maths,
  english: "English", // English,
  physics: "Physics (university or TAFE)", // physics,
  engineering: "Engineering (university or TAFE)", // engineering,
  other: "Something else", // or something else (they say what).
}; // End of the words.

// How they would like sessions (online or library by default; home sessions are only for special cases, booked by admins).
export const DELIVERY = ["online", "library", "either"] as const; // The fixed list.
export type Delivery = (typeof DELIVERY)[number]; // One of those (for type checking).
export const DELIVERY_NAMES: Record<Delivery, string> = { // choice -> words:
  online: "Online", // online,
  library: "At a local library", // at a library,
  either: "Either is fine", // or either.
}; // End of the words.

// When they would like to start.
export const START_WHEN = ["asap", "term_1", "later", "not_sure"] as const; // The fixed list.
export type StartWhen = (typeof START_WHEN)[number]; // One of those (for type checking).
export const START_WHEN_NAMES: Record<StartWhen, string> = { // choice -> words:
  asap: "As soon as possible", // straight away,
  term_1: "From the start of Term 1", // the next school term,
  later: "Later in the year", // later,
  not_sure: "Not sure yet", // or not sure.
}; // End of the words.

// What kind of tutoring they are interested in (names follow the CLG Packages document; prices are not shown here).
export const INTERESTED_IN = ["weekly", "termly", "student_success", "not_sure"] as const; // The fixed list.
export type InterestedIn = (typeof INTERESTED_IN)[number]; // One of those (for type checking).
export const INTERESTED_IN_NAMES: Record<InterestedIn, string> = { // choice -> words:
  weekly: "Weekly tutoring, paid each week", // weekly,
  termly: "Tutoring for a whole term", // termly,
  student_success: "The Student Success Program (Years 7 to 12)", // the Student Success Program,
  not_sure: "Not sure yet, please explain the options", // or not sure.
}; // End of the words.

// Where an enquiry is up to, in the order the admin page shows them.
export const ENQUIRY_STATUSES = ["new", "contacted", "joined", "closed"] as const; // The fixed list.
export type EnquiryStatus = (typeof ENQUIRY_STATUSES)[number]; // One of those (for type checking).
export const ENQUIRY_STATUS_NAMES: Record<EnquiryStatus, string> = { // status -> words:
  new: "New", // not yet looked at,
  contacted: "Contacted", // CLG has been in touch,
  joined: "Joined", // the family created a profile in the app,
  closed: "Closed", // not going ahead (or no reply).
}; // End of the words.

// The version of the collection notice on the form. Change it when the notice changes.
export const ENQUIRY_NOTICE_VERSION = "2026-12-12";
