// Summary: turns a database date or time into the calendar day in Adelaide.
// The database keeps times in UTC (for example "2027-01-02T15:07:00+00:00"),
// so taking the first ten characters gives the UTC day, which is a day early
// for anything done in Adelaide between midnight and 10:30 am (test finding,
// 2 Jan 2027). CLG is based in South Australia, so dates shown to people use
// Adelaide's day.

// The Adelaide calendar, written as YYYY-MM-DD (the "en-CA" style writes dates that way).
const ADELAIDE_DAY = new Intl.DateTimeFormat("en-CA", { timeZone: "Australia/Adelaide", year: "numeric", month: "2-digit", day: "2-digit" }); // Made once and reused.

// Gives the Adelaide day as YYYY-MM-DD. A plain date (no time) is already a
// day, so it is given back as it is; a full time is moved to Adelaide first.
export function adelaideDay(value: string): string {
  if (/^\d{4}-\d{2}-\d{2}$/.test(value)) return value; // Already a plain date: nothing to move.
  const when = new Date(value); // Reads the full time.
  if (Number.isNaN(when.getTime())) return value.slice(0, 10); // Not a time the app can read: keeps the date part, as before.
  return ADELAIDE_DAY.format(when); // The day it was in Adelaide at that moment.
} // End of adelaideDay.

// Writes times the app's usual way, "3:01am" rather than "3:01 am" (test
// finding, 2 Jan 2027): the Australian date format puts a space before am and
// pm, so this takes it out, wherever the time sits in the text.
export function tightTime(text: string): string { // Takes the written date and time.
  return text.replace(/\s+(am|pm)\b/gi, (_, half: string) => half.toLowerCase()); // Joins "am" or "pm" to the time, in lower case.
} // End of tightTime.
