// Summary: words and small helpers for announcements to families (Carla,
// 30 Nov 2026), shared by the admin page, the spreadsheet download and the
// notice on families' Overview, so they all use the same labels. Nothing here
// talks to the database.

// The two audiences an announcement can go to, with their names on screen.
export const ANNOUNCEMENT_AUDIENCES = { // audience id -> label and explanation:
  family_contacts: { // everyone who looks after or pays for a learner:
    label: "All family contacts", // its name,
    hint: "Every parent linked to a learner, plus every bill payer and extra payer (including adult learners who pay for themselves).", // who that is.
  }, // End of this audience.
  payers: { // only the people who pay:
    label: "Bill payers only", // its name,
    hint: "Only the main bill payer and any extra payers of each family.", // who that is.
  }, // End of this audience.
} as const; // End of the audiences (fixed, so the ids are known exactly).

// The small print at the bottom of every announcement email. The database
// adds the same words when it sends (announcement_emails_claim); this copy
// is for the preview, so admins see exactly what families will see. It names
// CLG and how to contact it, as the Spam Act 2003 asks of every message.
export const ANNOUNCEMENT_EMAIL_FOOTER = "This is a service message from CLG Tutoring (ABN 61 247 841 912) about your family's CLG sessions. It is sent to every CLG family contact, so your reminder settings do not change it. To contact CLG, use the help chat in the CLG app."; // the words, matching the database.

// An audience id: "family_contacts" or "payers".
export type AnnouncementAudience = keyof typeof ANNOUNCEMENT_AUDIENCES; // the keys above.

// Gives back the audience asked for, or "family_contacts" if it is not known.
export function audienceFrom(value: unknown): AnnouncementAudience { // Takes anything (for example a value from the address).
  return value === "payers" ? "payers" : "family_contacts"; // "payers" if asked for, otherwise everyone.
} // End of audienceFrom.

// One person in an audience, as the database's announcement_audience gives it.
export type AudienceRow = { // Its fields:
  account_id: string; // their account id,
  families: string; // their family names (usually one),
  first_name: string; // their first name, for "Hi Courtney,",
  full_name: string; // their full name,
  email: string; // their email address,
  contact_type: string; // parent, bill payer and/or extra payer,
  learners: number; // how many learners their families have.
}; // End of the shape.

// Makes one spreadsheet cell safe: wraps it in quotes, doubles any quote
// marks inside, and stops Excel treating text that starts with = + - or @
// as a formula (a known trick for hiding harmful formulas in downloads).
function csvCell(value: string | number): string { // Takes the cell's value.
  let text = String(value ?? ""); // The value as text (blank if missing).
  if (/^[=+\-@\t\r]/.test(text)) text = `'${text}`; // Starts like a formula: adds a ' so Excel shows it as plain text.
  return `"${text.replace(/"/g, '""')}"`; // Wraps it in quotes, doubling any quotes inside.
} // End of csvCell.

// Turns the people into a spreadsheet file (CSV) with a heading row, ready
// to open in Excel or to use for a mail merge.
export function audienceCsv(rows: AudienceRow[]): string { // Takes the people; gives back the file's text.
  const heading = ["Family", "First name", "Full name", "Email", "Contact type", "Learners"]; // The column names.
  const lines = rows.map((r) => [r.families, r.first_name, r.full_name, r.email, r.contact_type, r.learners].map(csvCell).join(",")); // One line per person, each cell made safe.
  return [heading.map(csvCell).join(","), ...lines].join("\r\n") + "\r\n"; // The heading, then the people, with Windows line endings (what Excel expects).
} // End of audienceCsv.
