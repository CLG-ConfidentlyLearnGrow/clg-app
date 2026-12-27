// Summary: shared words and limits for job applications (tutoring, admin,
// or both): where each application is up to, the reasons for declining,
// how people can teach, the check answers, the admin questions' choices,
// the interview score sheet and referee questions, the privacy notice
// version, and the spam limits. Used by the public "Apply to work with CLG"
// form and the admin queue. See
// docs/features/tutor-applications.md.

import type { AuState } from "@/lib/checks"; // The state codes, for type checking.

// Where an application is up to, in the order the admin queue shows them.
export const APPLICATION_STATUSES = ["new", "shortlisted", "approved", "declined", "withdrawn"] as const; // The fixed list (matches the database).
export type ApplicationStatus = (typeof APPLICATION_STATUSES)[number]; // One of those (for type checking).

// Each status in words.
export const APPLICATION_STATUS_NAMES: Record<ApplicationStatus, string> = { // status -> words:
  new: "New", // just arrived,
  shortlisted: "Shortlisted", // being interviewed and checked,
  approved: "Approved", // invited to join,
  declined: "Declined", // not this time,
  withdrawn: "Withdrawn", // the person pulled out (or stopped replying).
}; // End of the names.

// Reasons for declining (matches the database's list). Kept private to admins.
export const DECLINE_REASONS = ["not_needed", "location_times", "experience", "referees", "child_safety", "no_reply", "other"] as const; // The fixed list.
export type DeclineReason = (typeof DECLINE_REASONS)[number]; // One of those (for type checking).

// Each decline reason in words.
export const DECLINE_REASON_NAMES: Record<DeclineReason, string> = { // reason -> words:
  not_needed: "Subjects or year levels not needed right now", // no demand for what they teach,
  location_times: "Location or availability does not suit", // wrong place or times,
  experience: "Experience or qualifications do not match what we need", // not the right background,
  referees: "Referee checks", // referees raised concerns,
  child_safety: "Child safety screening", // a child safety concern (talk to the Child Safety Officer),
  no_reply: "Did not reply or attend the interview", // went quiet,
  other: "Other (see note)", // anything else.
}; // End of the reason names.

// How someone can teach.
export const TEACH_MODES = ["in_person", "online", "both"] as const; // The fixed list (matches the database).
export const TEACH_MODE_NAMES: Record<(typeof TEACH_MODES)[number], string> = { // mode -> words:
  in_person: "In-person", // face to face,
  online: "Online", // over Teams,
  both: "In-person and online", // either.
}; // End of the mode names.

// Working with Children Check answers.
export const WWCC_STATUSES = ["held", "applied", "not_yet"] as const; // The fixed list (matches the database).
export const WWCC_STATUS_NAMES: Record<(typeof WWCC_STATUSES)[number], string> = { // answer -> words:
  held: "I have one", // already holds a check,
  applied: "I have applied", // waiting for it,
  not_yet: "Not yet", // hasn't applied.
}; // End of the check answer names.

// Each state's own working with children check (Carla, 27 Dec 2026): the
// check has a different name in each state, so the form lists them all and
// the applicant answers for each one. The codes match the staff checks list.
export const CHILD_CHECK_KINDS = ["wwcc_sa", "wwcc_nsw", "wwc_vic", "blue_card_qld", "wwc_wa", "rwvp_tas", "wwvp_act", "ochre_card_nt"] as const; // One per state, SA first (where CLG is based).
// The state each check belongs to (for the older single "state" answer).
export const CHILD_CHECK_STATE: Record<(typeof CHILD_CHECK_KINDS)[number], AuState> = { // check -> state:
  wwcc_sa: "SA", wwcc_nsw: "NSW", wwc_vic: "VIC", blue_card_qld: "QLD", wwc_wa: "WA", rwvp_tas: "TAS", wwvp_act: "ACT", ochre_card_nt: "NT", // each check's state.
}; // End of the states.
// The answers for each check: holds it, or has applied or is applying for it.
export const CHILD_CHECK_ANSWERS = ["held", "applying"] as const; // The fixed list (matches the database).
export const CHILD_CHECK_ANSWER_NAMES: Record<(typeof CHILD_CHECK_ANSWERS)[number], string> = { // answer -> words:
  held: "I have this", // already holds it,
  applying: "I have applied or am applying for this", // waiting for it, or about to apply.
}; // End of the answer names.
// One check answer as saved with an application.
export type ChildCheckAnswer = { kind: (typeof CHILD_CHECK_KINDS)[number]; answer: (typeof CHILD_CHECK_ANSWERS)[number]; number: string; expiry: string }; // the check, the answer, its number and expiry (blank if not given).

// RRHAN-EC training answers.
export const RRHAN_STATUSES = ["done", "not_yet"] as const; // The fixed list (matches the database).
export const RRHAN_STATUS_NAMES: Record<(typeof RRHAN_STATUSES)[number], string> = { done: "Done", not_yet: "Not yet" }; // answer -> words.

// First aid answers.
export const FIRST_AID_STATUSES = ["current", "not_yet"] as const; // The fixed list (matches the database).
export const FIRST_AID_STATUS_NAMES: Record<(typeof FIRST_AID_STATUSES)[number], string> = { current: "Current", not_yet: "Not yet" }; // answer -> words.

// The version of the collection notice on the form. Change it when the notice changes.
export const APPLICATION_NOTICE_VERSION = "2026-12-27";

// Spam limits: the form must be open at least this long before sending
// (people take minutes; bots take a second), and no longer than this
// (an old form page might be a copied one).
export const MIN_FILL_SECONDS = 20; // At least 20 seconds.
export const MAX_FILL_HOURS = 24; // At most 24 hr.

// The largest CV accepted: 3.5MB, the same as other uploads (server actions take up to 4MB in total).
export const MAX_CV_BYTES = 3.5 * 1024 * 1024;

// The roles someone can apply for (Carla, 27 Dec 2026): tutoring, admin
// work, or both.
export const APPLY_ROLES = ["tutor", "admin"] as const; // The fixed list (matches the database).
export type ApplyRole = (typeof APPLY_ROLES)[number]; // One of those (for type checking).
export const APPLY_ROLE_NAMES: Record<ApplyRole, string> = { tutor: "Tutoring", admin: "Admin" }; // role -> words.

// The type of work wanted (matches the contract templates).
export const EMPLOYMENT_TYPES = ["casual", "part_time", "full_time"] as const; // The fixed list (matches the database).
export const EMPLOYMENT_TYPE_NAMES: Record<(typeof EMPLOYMENT_TYPES)[number], string> = { casual: "Casual", part_time: "Part-time", full_time: "Full-time" }; // type -> words.

// The admin areas someone can be interested in (these match CLG's Support,
// Operations and Finance admin levels).
export const ADMIN_AREAS = ["family_support", "scheduling", "finance", "operations"] as const; // The fixed list (matches the database).
export const ADMIN_AREA_NAMES: Record<(typeof ADMIN_AREAS)[number], string> = { // area -> words:
  family_support: "Family support and bookings", // helping families,
  scheduling: "Scheduling and matching", // sessions and tutors,
  finance: "Billing and finance", // invoices and pay,
  operations: "General operations", // running the business day to day.
}; // End of the area names.

// Where admin staff would like to work.
export const WORK_SETTINGS = ["remote", "in_person", "both"] as const; // The fixed list (matches the database).
export const WORK_SETTING_NAMES: Record<(typeof WORK_SETTINGS)[number], string> = { remote: "Remote", in_person: "In-person", both: "Remote and in-person" }; // setting -> words.

// The police check answer (optional for tutors).
export const POLICE_CHECK_NAMES: Record<"held" | "not_held", string> = { held: "I have a current national police check", not_held: "I do not have one" }; // answer -> words.

// One subject a tutor can teach, with a year range (from the app's own lists).
export type TeachingSubject = { subject: string; from_level: string; to_level: string }; // the subject, and the lowest and highest year.

// The interview score sheet (Carla, 27 Dec 2026, from the CLG staff hiring
// process). Every applicant for the same role gets the same questions in
// the same order, scored 1 to 4. Keys starting with "cs_" are child safety
// questions: a score of 1 on any of them means the person cannot be
// approved (the database refuses it). The questions test instincts, values
// and past experience, not knowledge of CLG's own processes. Based on
// structured interview research, National Principle 5 and the ACT child safe
// interview questions (see docs/features/tutor-applications.md).
export type InterviewQuestion = { key: string; text: string; for: "shared" | ApplyRole }; // its key, its words, and who it is for.
export const INTERVIEW_QUESTIONS: readonly InterviewQuestion[] = [ // The questions, in the order asked:
  { key: "motivation", for: "shared", text: "Tell us a little about yourself and why you would like to work with CLG." }, // opening,
  { key: "about_clg", for: "shared", text: "What do you understand about what CLG does and who it supports?" }, // what they know of CLG,
  { key: "cs_rules", for: "shared", text: "Why do you think organisations like CLG need strict child safety rules? Having read our Child Safe Policy and Code of Conduct, is there anything in them you would find hard to follow?" }, // values and the documents,
  { key: "cs_secret", for: "shared", text: "A student tells you, \"I will tell you something, but you have to promise not to tell anyone.\" What do you say and do?" }, // disclosure,
  { key: "cs_social", for: "shared", text: "A parent asks you to add their 14-year-old on social media so the student can message you with homework questions. What do you do?" }, // contact outside CLG,
  { key: "cs_colleague", for: "shared", text: "You notice another CLG staff member often messages a student outside of the app and gives them small gifts. What do you do?" }, // speaking up,
  { key: "cs_boundaries", for: "shared", text: "What does a professional boundary with a student or family look like to you? Give an example of where you have kept one." }, // boundaries,
  { key: "cs_suitability", for: "shared", text: "Is there anything in your past that would affect your working with children check or your suitability to work with children that we should know about?" }, // direct suitability,
  { key: "privacy", for: "shared", text: "Tell us about a time you handled private or confidential information. How did you keep it safe?" }, // privacy,
  { key: "mistake", for: "shared", text: "Tell us about a time you made a mistake at work. What happened and what did you do about it?" }, // honesty,
  { key: "sick", for: "shared", text: "You are sick on the morning of a session (or a busy admin day). What do you do, and by when?" }, // reliability,
  { key: "upset_customer", for: "shared", text: "Tell us about a time you dealt with an upset customer, parent or client. What did you do and how did it end?" }, // working with families,
  { key: "sample_lesson", for: "tutor", text: "Sample lesson (10 minutes): teach one idea from a subject and year level you would tutor, as if we were the student. Score clear explanation, checking for understanding, and encouragement." }, // teaching skill,
  { key: "find_level", for: "tutor", text: "How do you find out what a new student already knows, and where they are stuck?" }, // assessment,
  { key: "explain_again", for: "tutor", text: "Tell us about a time you helped a young person understand something they found difficult. What did you change when your first explanation did not work?" }, // adapting,
  { key: "confidence", for: "tutor", text: "A student has done no work all session and says, \"I am just bad at maths.\" What do you do?" }, // confidence,
  { key: "feedback", for: "tutor", text: "How do you give feedback to a student, and how do you let parents know how things are going?" }, // feedback,
  { key: "assignment", for: "tutor", text: "A parent asks you to just do their child's assignment because it is due tomorrow. What do you say?" }, // integrity,
  { key: "cs_online", for: "tutor", text: "What rules would you follow for an online session with a student under 18?" }, // online safety,
  { key: "cs_home_alone", for: "tutor", text: "During an in-person session at a family's home, the parent says they need to pop out to the shops for an hour and leaves you alone with the child. What do you do?" }, // supervision,
  { key: "priorities", for: "admin", text: "Tell us about a time you managed many tasks with deadlines at once. How did you decide what came first?" }, // organisation,
  { key: "failed_payment", for: "admin", text: "A family's payment has failed twice and they are upset that their child's sessions are paused. How do you handle the call or message?" }, // difficult conversations,
  { key: "cs_worrying_message", for: "admin", text: "While booking sessions, you see a message from a student that worries you about their safety. What do you do?" }, // responding to concerns,
  { key: "software", for: "admin", text: "What experience do you have with Xero, Microsoft 365 or other booking or finance software? Tell us about a time you found a mistake in a bill, invoice or set of figures. How did you find it and what did you do?" }, // software and accuracy,
  { key: "cs_who_sees", for: "admin", text: "Admins can see children's records. Who should be able to see a child's information, and when would you refuse to share it?" }, // privacy of children's records,
  { key: "cs_caller", for: "admin", text: "Someone phones saying they are a student's father and asks for the student's session times and address. What do you do?" }, // identity and safety,
]; // End of the questions.

// The questions for one application: the shared ones, then each role's.
export function interviewQuestionsFor(roles: readonly string[]): InterviewQuestion[] { // Takes the roles applied for.
  return INTERVIEW_QUESTIONS.filter((q) => q.for === "shared" || roles.includes(q.for)); // Keeps the shared questions and those for the roles chosen.
} // End of interviewQuestionsFor.

// What each score means (the same for every question).
export const SCORE_NAMES: Record<1 | 2 | 3 | 4, string> = { // score -> words:
  4: "4 Strong: clear, specific, puts the child first", // strong,
  3: "3 Good: sound, minor gaps", // good,
  2: "2 Weak: vague; would need close support", // weak,
  1: "1 Concern: unsafe, dismissive of rules, or could not answer", // a concern.
}; // End of the score names.

// Questions to ask each referee, by phone or video call (Carla agreed 27 Dec 2026).
export const REFEREE_QUESTIONS = [ // The questions:
  "How do you know the applicant, for how long, and in what role? Were you their supervisor?", // relationship,
  "What were their main duties?", // duties,
  "How would you describe their reliability, for example turning up on time and meeting deadlines?", // reliability,
  "How did they get on with the people they worked with, and with clients or families?", // teamwork,
  "(Tutors) Did they work with children or young people? How did they relate to them? (Admin) How did they handle private or confidential information?", // role-specific,
  "Were there ever any concerns about how they behaved with children, young people or other people?", // child safety,
  "Were they ever the subject of a complaint, investigation or disciplinary process? If so, what was it about?", // child safety,
  "Do you know of any reason they should not work with children?", // child safety,
  "Would you employ them again? Why or why not?", // re-employ,
  "Is there anything else we should know?", // anything else.
] as const; // End of the referee questions (fixed).
