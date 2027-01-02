// Summary: scheduling actions: asking for and offering weekly bookings,
// tutors and families answering, cancelling, recording how a session went,
// and the other booking steps below.
//
"use server"; // Marks every function in this file as a server action (it runs only on the server).

import { revalidatePath } from "next/cache"; // Lets the code refresh pages after a change, so they show the new data.
import { after } from "next/server"; // Runs a task after the reply is sent, so the person isn't kept waiting.
import { z } from "zod"; // The form-checking library.
import { requireViewer } from "@/lib/auth"; // Makes sure someone is signed in, and says who they are.
import type { FormState } from "@/lib/forms"; // The shape of a form's reply (error or message), for type checking.
import { ADDRESS_NOT_FOUND, findMapPoint } from "@/lib/geocode"; // Finds an address's map point, and the message when it cannot.
import { clockTime, localClock, shortDate } from "@/lib/scheduling"; // A time of day in words, a moment's Adelaide clock time, and dates in words.
import { createClient } from "@/lib/supabase/server"; // Connects to the database as the signed-in person.
import { runTeamsSyncQuietly } from "@/lib/teams/sync"; // Updates Teams meeting links, without stopping on errors.
import { newestOwnRequest, readWantedTimes, saveWantedTimes, wantedTimesText } from "@/lib/wanted-times"; // Reads, writes in words, and saves the times a family picked from the tutor's free times.

// The database explains most refusals in plain words (see the scheduling
// migration). Pass those on; hide anything technical.
function plainError(error: { message: string; code?: string } | null, fallback: string): string {
  if (!error) return fallback; // No error: uses the fallback message.
  const technical = /violates|syntax|relation|column|function|permission denied|uuid/i.test(error.message); // True if the message looks technical (database wording).
  return technical ? fallback : error.message; // Technical: uses the fallback; otherwise passes the plain message on.
} // End of plainError.

// Finishes a scheduling action: refreshes the page and updates Teams links.
function done(message: string): FormState {
  revalidatePath("/schedule"); // Refreshes the schedule page.
  // Sessions may have been added or cancelled: update Teams links after replying.
  after(runTeamsSyncQuietly); // Updates Teams links once the reply is sent.
  return { message }; // Gives back the success message.
} // End of done.

// ---------------------------------------------------------------------------
// Families (and admins during the pilot) ask for a weekly booking
// ---------------------------------------------------------------------------
// The rules for a booking:
const bookingSchema = z
  .object({ // (the fields:)
    student_id: z.uuid(), // which student,
    subject: z.string().trim().min(1).max(100), // the subject,
    tutor_id: z.uuid(), // which tutor,
    weekday: z.coerce.number().int().min(1).max(7), // the weekday (1 Monday to 7 Sunday),
    start_time: z.iso.time(), // the start time,
    minutes: z.coerce.number().int().min(60).max(240), // how long, 60 to 240 minutes,
    delivery: z.enum(["online", "library", "home", "school"]), // online, at a library, or at the learner's home or school (CLG admins only; the database checks),
    library_id: z.union([z.uuid(), z.literal("")]).optional(), // which library (optional),
    first_date: z.iso.date("Choose the first date."), // the first date,
    last_date: z.iso.date("Choose the last date."), // the last date,
    note: z.string().trim().max(1000).optional(), // a note (optional).
  }) // (end of the fields)
  .refine((v) => v.last_date >= v.first_date, { message: "The last date must be after the first date." }); // and the last date can't be before the first.

// The app's suggested time, sent along when an admin makes an offer:
const suggestionSchema = z.object({
  suggested_tutor: z.uuid(), // the suggested tutor,
  suggested_weekday: z.coerce.number().int().min(1).max(7), // the suggested weekday,
  suggested_start: z.iso.time(), // the suggested start time,
  suggested_delivery: z.enum(["online", "library", "home", "school"]), // the suggested place,
  suggested_library: z.union([z.uuid(), z.literal("")]).optional(), // the suggested library (optional),
  change_reason: z.enum(["tutor_fit", "family_request", "tutor_request", "time", "place", "other"]).optional(), // why the admin changed it (optional),
  change_note: z.string().trim().max(500).optional(), // a note on the change (optional).
}); // End of the rules.

// A family asks for a weekly booking, or an admin offers one.
export async function requestBooking(_prev: FormState, formData: FormData): Promise<FormState> {
  const viewer = await requireViewer(); // Makes sure someone is signed in, and gets who they are.
  const parsed = bookingSchema.safeParse(Object.fromEntries(formData)); // Checks the form against the rules.
  if (!parsed.success) return { error: parsed.error.issues[0].message }; // Shows the first rule that failed.
  const v = parsed.data; // The checked values.

  // An admin who picked something other than the app's suggestion says why.
  const isAdmin = viewer.roles.includes("admin"); // True if the person is an admin.
  const suggestion = isAdmin && formData.get("suggested_tutor") ? suggestionSchema.safeParse(Object.fromEntries(formData)) : null; // For admins with a suggestion, checks the suggestion's fields.
  const changed = // True when the admin picked something different:
    suggestion?.success && // the suggestion is valid, and
    (suggestion.data.suggested_tutor !== v.tutor_id || // the tutor differs,
      suggestion.data.suggested_weekday !== v.weekday || // or the weekday,
      suggestion.data.suggested_start.slice(0, 5) !== v.start_time.slice(0, 5) || // or the start time (hours and minutes),
      suggestion.data.suggested_delivery !== v.delivery || // or the place,
      (suggestion.data.suggested_library || "") !== (v.library_id || "")); // or the library.
  if (changed && !suggestion.data.change_reason) return { error: "Please say why you did not use the suggested time." }; // Changed without a reason: asks for one.

  // "Another time or place" (CLG admins only): outside the tutor's availability.
  const other = isAdmin && formData.get("other") === "1"; // True if an admin chose "another time or place".
  if (other && suggestion?.success && !suggestion.data.change_reason) return { error: "Please say why you did not use the suggested time." }; // That also needs a reason when there's a suggestion.

  const supabase = await createClient(); // Connects to the database.
  const { data: bookingId, error } = await supabase.rpc(other ? "offer_other_time" : "request_booking", { // Asks the database to make the booking (an "other time" offer, or a normal one), and gets its id:
    p_student: v.student_id, // the student,
    p_subject: v.subject, // the subject,
    p_tutor: v.tutor_id, // the tutor,
    p_weekday: v.weekday, // the weekday,
    p_start: v.start_time, // the start time,
    p_minutes: v.minutes, // the length,
    p_delivery: v.delivery, // online, library, home or school,
    p_library: v.delivery === "library" ? v.library_id || null : null, // the library, only for library sessions,
    p_first_date: v.first_date, // the first date,
    p_last_date: v.last_date, // the last date,
    p_note: v.note || null, // the note (or none).
  }); // End of the request.
  if (error) return { error: plainError(error, "Could not send the request. Please try again.") }; // Failed: plain message.

  if (changed && suggestion?.success) { // If the admin changed the suggestion:
    await supabase.rpc("record_offer_change", { // records the change for later review:
      p_booking: bookingId as string, // the booking,
      p_suggested_tutor: suggestion.data.suggested_tutor, // the suggested tutor,
      p_suggested_weekday: suggestion.data.suggested_weekday, // the suggested weekday,
      p_suggested_start: suggestion.data.suggested_start, // the suggested start,
      p_suggested_delivery: suggestion.data.suggested_delivery, // the suggested place,
      p_suggested_library: suggestion.data.suggested_library || null, // the suggested library (or none),
      p_reason: suggestion.data.change_reason!, // the reason,
      p_note: suggestion.data.change_note || null, // the note (or none).
    }); // End of the record.
  } // End of that step.
  return done( // Refreshes, updates Teams, and tells them:
    isAdmin // for admins,
      ? "Offer sent. The tutor and family each have 3 days to approve, with a reminder after 2 days. It is confirmed once both say yes." // how the offer is approved,
      : "Request sent. The tutor has 48 hours to confirm. You will see it under Bookings.", // for families, how the request is confirmed.
  ); // (end of the message)
} // End of requestBooking.

// ---------------------------------------------------------------------------
// Tutors answer requests
// ---------------------------------------------------------------------------
// The rules for answering a booking:
const answerSchema = z.object({
  booking_id: z.uuid(), // which booking,
  answer: z.enum(["accept", "decline"]), // accept or decline,
  note: z.string().trim().max(1000).optional(), // a note (optional).
}); // End of the rules.

// A tutor accepts or declines a booking request.
export async function answerBooking(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireViewer(); // Makes sure someone is signed in.
  const parsed = answerSchema.safeParse(Object.fromEntries(formData)); // Checks the form against the rules.
  if (!parsed.success) return { error: "Choose accept or decline." }; // Problem: asks them to choose.
  if (parsed.data.answer === "decline" && !parsed.data.note?.trim()) return { error: "Please give a reason for declining." }; // Declining needs a reason.

  const supabase = await createClient(); // Connects to the database.
  const { error } = await supabase.rpc("respond_to_booking", { // Asks the database to record the answer:
    p_booking: parsed.data.booking_id, // which booking,
    p_accept: parsed.data.answer === "accept", // accepted or not,
    p_note: parsed.data.note || null, // the note (or none).
  }); // End of the request.
  if (error) return { error: plainError(error, "Could not save your answer.") }; // Failed: plain message.
  return done( // Refreshes, updates Teams, and tells them:
    parsed.data.answer === "accept" // if accepted,
      ? "Accepted. If the family still needs to approve, it is confirmed once they do." // that it's confirmed once the family approves,
      : "Declined. CLG will offer the family other times.", // if declined, that CLG will offer other times.
  ); // (end of the message)
} // End of answerBooking.

// ---------------------------------------------------------------------------
// Families approve a time CLG offered
// ---------------------------------------------------------------------------
// A family approves or declines an offered time.
export async function approveBooking(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireViewer(); // Makes sure someone is signed in.
  const parsed = answerSchema.safeParse(Object.fromEntries(formData)); // Checks the form against the rules.
  if (!parsed.success) return { error: "Choose approve or decline." }; // Problem: asks them to choose.
  if (parsed.data.answer === "decline" && !parsed.data.note?.trim()) return { error: "Please give a reason for declining." }; // Declining needs a reason.
  const supabase = await createClient(); // Connects to the database.
  const { error } = await supabase.rpc("approve_booking", { // Asks the database to record the answer:
    p_booking: parsed.data.booking_id, // which booking,
    p_ok: parsed.data.answer === "accept", // approved or not,
    p_note: parsed.data.note || null, // the note (or none).
  }); // End of the request.
  if (error) return { error: plainError(error, "Could not save your answer.") }; // Failed: plain message.
  return done( // Refreshes, updates Teams, and tells them:
    parsed.data.answer === "accept" // if approved,
      ? "Approved. It is confirmed once the tutor has said yes too." // that it's confirmed once the tutor agrees,
      : "Thanks for letting us know. CLG will offer another time.", // if declined, that CLG will offer another time.
  ); // (end of the message)
} // End of approveBooking.

// ---------------------------------------------------------------------------
// Cancelling
// ---------------------------------------------------------------------------
// The rules for stopping a whole booking:
const cancelSchema = z.object({
  id: z.uuid(), // the session or booking,
  reason: z.string().trim().max(500).optional(), // the reason (optional),
  on_behalf: z.enum(["", "family", "tutor", "admin"]).optional(), // who it's cancelled for (optional, admins only).
}); // End of the rules.

// The rules for cancelling one session (Carla, 16 Nov 2026; 27 Dec 2026): a
// reason from the list, a few words (needed for "Other"), and up to three
// other times. Tutors and CLG give a day and a start time; families pick from
// their tutor's free times ("YYYY-MM-DD|HH:MM"). Times are left out when
// "no other time works" is ticked, or when the session cannot be moved.
const slotText = z.union([z.string().regex(/^\d{4}-\d{2}-\d{2}\|\d{2}:\d{2}$/), z.literal("")]).optional(); // One free time picked by a family (a day and a start time), or nothing.
const sessionCancelSchema = z.object({
  id: z.uuid(), // the session,
  reason: z.enum(["sick", "away", "school_event", "family", "clash", "other"], "Please choose a reason for cancelling."), // the reason from the list,
  note: z.string().trim().max(300).optional(), // a few words (optional, except for "Other"),
  date_1: z.union([z.iso.date(), z.literal("")]).optional(), // the first new day,
  time_1: z.union([z.iso.time(), z.literal("")]).optional(), // the first new start time,
  date_2: z.union([z.iso.date(), z.literal("")]).optional(), // the second new day,
  time_2: z.union([z.iso.time(), z.literal("")]).optional(), // the second new start time,
  date_3: z.union([z.iso.date(), z.literal("")]).optional(), // the third new day,
  time_3: z.union([z.iso.time(), z.literal("")]).optional(), // the third new start time,
  slot_1: slotText, // the first free time picked by a family,
  slot_2: slotText, // the second,
  slot_3: slotText, // the third,
  no_times: z.literal("on").optional(), // ticked when no other time works,
  side: z.enum(["family", "tutor", "admin"]).optional(), // who is cancelling (only to choose the message shown),
  on_behalf: z.enum(["", "family", "tutor", "admin"]).optional(), // who it's cancelled for (optional, admins only).
}); // End of the rules.

// One new time from the form: a family's picked free time, or a day and start time.
function pickedTime(slot: string | undefined, date: string | undefined, time: string | undefined): [string | null, string | null] {
  if (slot) { // A free time was picked from the list:
    const [d, t] = slot.split("|"); // splits it into the day and the start time,
    return [d, t]; // and hands both back.
  } // End of the free-time case.
  return [date || null, time || null]; // Otherwise the day and start time chosen (or none).
} // End of pickedTime.

// Cancels one session, with a reason and up to three make-up times for the other side to pick from.
export async function cancelSession(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireViewer(); // Makes sure someone is signed in.
  const parsed = sessionCancelSchema.safeParse(Object.fromEntries(formData)); // Checks the form against the rules.
  if (!parsed.success) return { error: parsed.error.issues[0]?.message ?? "Could not read that request." }; // Problem: the first plain message.
  const v = parsed.data; // The checked answers.
  const noTimes = v.no_times === "on"; // Whether "no other time works" was ticked.
  const [d1, t1] = noTimes ? [null, null] : pickedTime(v.slot_1, v.date_1, v.time_1); // The first new time (none if no times).
  const [d2, t2] = noTimes ? [null, null] : pickedTime(v.slot_2, v.date_2, v.time_2); // The second.
  const [d3, t3] = noTimes ? [null, null] : pickedTime(v.slot_3, v.date_3, v.time_3); // The third.
  const anyTime = Boolean(d1 || d2 || d3); // Whether any time was given.

  const supabase = await createClient(); // Connects to the database.
  const { data, error } = await supabase.rpc("cancel_session_with_times", { // Asks the database to cancel it and save the times:
    p_session: v.id, // which session,
    p_reason: v.reason, // the reason,
    p_note: v.note || null, // the few words (or none),
    p_date_1: d1, // the first new day,
    p_time_1: t1, // the first new start time,
    p_date_2: d2, // the second new day,
    p_time_2: t2, // the second new start time,
    p_date_3: d3, // the third new day,
    p_time_3: t3, // the third new start time,
    p_no_times: noTimes, // whether "no other time works" was ticked,
    p_for: v.on_behalf || null, // who it's for (or none).
  }); // End of the request.
  if (error) return { error: plainError(error, "Could not cancel the session.") }; // Failed: plain message (the database explains what is wrong with a time).
  if (!data) { // No make-up offer was saved (under 2 hours' notice, or already moved once):
    return done("Session cancelled. It cannot be moved, so it is charged in full."); // says so.
  } // End of the case.
  if (!anyTime) { // No times offered:
    return done( // says what happens next:
      v.side === "family" // the family cancelled:
        ? "Session cancelled. Your tutor has been asked whether they can offer an extra time. This is not guaranteed." // the tutor is asked,
        : "Session cancelled. CLG will help arrange a make-up session.", // otherwise CLG will help.
    ); // (end of the message)
  } // End of the case.
  return done("Session cancelled. The times you offered have been sent to choose from."); // Times were sent.
} // End of cancelSession.

// A tutor's free times for a family's make-up form (Carla, 27 Dec 2026): each
// start time from about 2 hours from now until 7 days after the session.
export async function makeupFreeTimes(sessionId: string): Promise<string[]> {
  await requireViewer(); // Makes sure someone is signed in.
  if (!z.uuid().safeParse(sessionId).success) return []; // Not a session id: nothing.
  const supabase = await createClient(); // Connects to the database.
  const { data } = await supabase.rpc("makeup_free_times", { p_session: sessionId }); // Asks the database (it checks who may ask).
  return ((data ?? []) as unknown[]).map(String); // Hands back the times as text.
} // End of makeupFreeTimes.

// The rules for a tutor offering extra make-up times when the family found
// none: the offer, one day and time (needed), and two more (optional).
const extraTimesSchema = z.object({
  offer_id: z.uuid(), // the offer,
  date_1: z.iso.date("Please choose a day."), // the first day,
  time_1: z.iso.time("Please choose a start time."), // the first start time,
  date_2: z.union([z.iso.date(), z.literal("")]).optional(), // the second day (optional),
  time_2: z.union([z.iso.time(), z.literal("")]).optional(), // the second start time (optional),
  date_3: z.union([z.iso.date(), z.literal("")]).optional(), // the third day (optional),
  time_3: z.union([z.iso.time(), z.literal("")]).optional(), // the third start time (optional).
}); // End of the rules.

// The tutor offers up to three extra times; the family picks one (Carla, 27 Dec 2026).
export async function offerExtraMakeupTimes(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireViewer(); // Makes sure someone is signed in.
  const parsed = extraTimesSchema.safeParse(Object.fromEntries(formData)); // Checks the form against the rules.
  if (!parsed.success) return { error: parsed.error.issues[0]?.message ?? "Could not read those times." }; // Problem: the first plain message.
  const v = parsed.data; // The checked answers.
  const supabase = await createClient(); // Connects to the database.
  const { error } = await supabase.rpc("offer_makeup_times_instead", { // Asks the database to save the times:
    p_offer: v.offer_id, // which offer,
    p_date_1: v.date_1, // the first day,
    p_time_1: v.time_1, // the first start time,
    p_date_2: v.date_2 || null, // the second day (or none),
    p_time_2: v.time_2 || null, // the second start time,
    p_date_3: v.date_3 || null, // the third day (or none),
    p_time_3: v.time_3 || null, // the third start time.
  }); // End of the request.
  if (error) return { error: plainError(error, "Could not offer those times.") }; // Failed: plain message.
  return done("Thanks. The family has been asked to pick one of your times."); // Refreshes and confirms it.
} // End of offerExtraMakeupTimes.

// The rules for answering make-up times: the offer, which time (1, 2 or 3,
// or 0 for none), and a note (needed for none).
const makeupAnswerSchema = z.object({
  offer_id: z.uuid(), // the offer,
  choice: z.enum(["0", "1", "2", "3"]), // the first, second or third time, or none,
  note: z.string().trim().max(500).optional(), // why none work (optional otherwise).
}); // End of the rules.

// The other side picks one of the make-up times, or says none work.
export async function answerMakeup(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireViewer(); // Makes sure someone is signed in.
  const parsed = makeupAnswerSchema.safeParse(Object.fromEntries(formData)); // Checks the form against the rules.
  if (!parsed.success) return { error: "Please pick one of the times, or say none work." }; // Problem: plain message.

  const supabase = await createClient(); // Connects to the database.
  const { error } = await supabase.rpc("answer_makeup_times", { // Asks the database to record the answer:
    p_offer: parsed.data.offer_id, // which offer,
    p_choice: Number(parsed.data.choice), // which time (0 for neither),
    p_note: parsed.data.note || null, // and the note (or none).
  }); // End of the request.
  if (error) return { error: plainError(error, "Could not save your answer.") }; // Failed: plain message.
  return done( // Refreshes, updates Teams (a new online session needs a link), and confirms it:
    parsed.data.choice === "0" // if neither works:
      ? "Thanks. CLG will be in touch to arrange another time." // says CLG will be in touch,
      : "Thanks. The make-up is booked once everyone has agreed, and everyone will be told.", // otherwise: booked now, or once the other side confirms.
  ); // (end of the message)
} // End of answerMakeup.

// The rules for confirming a picked make-up time: the offer, yes or no, and
// a note (needed for no).
const makeupConfirmSchema = z.object({
  offer_id: z.uuid(), // the offer,
  answer: z.enum(["yes", "no"]), // it works, or it doesn't,
  note: z.string().trim().max(500).optional(), // why it doesn't work (optional otherwise).
}); // End of the rules.

// When CLG offered the times, the side that didn't pick confirms the picked
// time before it's booked (Carla, 16 Nov 2026: altered sessions need everyone's okay).
export async function confirmMakeup(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireViewer(); // Makes sure someone is signed in.
  const parsed = makeupConfirmSchema.safeParse(Object.fromEntries(formData)); // Checks the form against the rules.
  if (!parsed.success) return { error: "Please confirm the time, or say it does not work." }; // Problem: plain message.

  const supabase = await createClient(); // Connects to the database.
  const { error } = await supabase.rpc("confirm_makeup_time", { // Asks the database to record the answer:
    p_offer: parsed.data.offer_id, // which offer,
    p_ok: parsed.data.answer === "yes", // yes or no,
    p_note: parsed.data.note || null, // and the note (or none).
  }); // End of the request.
  if (error) return { error: plainError(error, "Could not save your answer.") }; // Failed: plain message.
  return done( // Refreshes, updates Teams (a new online session needs a link), and confirms it:
    parsed.data.answer === "yes" // if confirmed:
      ? "Make-up session booked. Everyone has been told." // says it's booked,
      : "Thanks. CLG will be in touch to arrange another time.", // otherwise says CLG will be in touch.
  ); // (end of the message)
} // End of confirmMakeup.

// ---------------------------------------------------------------------------
// Move this session (Carla, 3 Dec 2026): the tutor or the family offers one
// or two new times, and the other side picks one or says neither works.
// No CLG admin is needed. The database checks every rule (more than 24
// hours' notice, moved once, within 7 days, no clashes).
// ---------------------------------------------------------------------------
// The rules for offering new times: the session, one day and time (needed),
// a second day and time (optional), and a few words (optional).
const moveOfferSchema = z.object({
  id: z.uuid(), // the session,
  date_1: z.iso.date("Please choose a day for the new time."), // the first new day,
  time_1: z.iso.time("Please choose a start time for the new time."), // the first new start time,
  date_2: z.union([z.iso.date(), z.literal("")]).optional(), // the second new day (optional),
  time_2: z.union([z.iso.time(), z.literal("")]).optional(), // the second new start time (optional),
  note: z.string().trim().max(300).optional(), // a few words (optional).
}); // End of the rules.

// Offers one or two new times for a session, for the other side to pick from.
export async function offerMove(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireViewer(); // Makes sure someone is signed in.
  const parsed = moveOfferSchema.safeParse(Object.fromEntries(formData)); // Checks the form against the rules.
  if (!parsed.success) return { error: parsed.error.issues[0]?.message ?? "Could not read that request." }; // Problem: the first plain message.
  const v = parsed.data; // The checked answers.
  const supabase = await createClient(); // Connects to the database.
  const { error } = await supabase.rpc("offer_session_move", { // Asks the database to save the offer:
    p_session: v.id, // which session,
    p_date_1: v.date_1, // the first new day,
    p_time_1: v.time_1, // the first new start time,
    p_date_2: v.date_2 || null, // the second new day (or none),
    p_time_2: v.time_2 || null, // the second new start time (or none),
    p_note: v.note || null, // and the few words (or none).
  }); // End of the request.
  if (error) return { error: plainError(error, "Could not send the new times.") }; // Failed: plain message (the database explains what is wrong).
  revalidatePath("/schedule"); // Refreshes the schedule page (nothing has moved yet, so Teams needs no update).
  return { message: "New times sent. The session moves once the other side picks one. If nobody answers, it stays where it is." }; // Confirms it.
} // End of offerMove.

// The rules for answering: the offer, which time (1 or 2, or 0 for neither), and a note (needed for neither).
const moveAnswerSchema = z.object({
  offer_id: z.uuid(), // the offer,
  choice: z.enum(["0", "1", "2"]), // the first time, the second time, or neither,
  note: z.string().trim().max(500).optional(), // why neither works (optional otherwise).
}); // End of the rules.

// The other side picks a new time (the session moves straight away) or says neither works.
export async function answerMove(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireViewer(); // Makes sure someone is signed in.
  const parsed = moveAnswerSchema.safeParse(Object.fromEntries(formData)); // Checks the form against the rules.
  if (!parsed.success) return { error: "Please pick one of the times, or say neither works." }; // Problem: plain message.
  const supabase = await createClient(); // Connects to the database.
  const { error } = await supabase.rpc("answer_session_move", { // Asks the database to record the answer:
    p_offer: parsed.data.offer_id, // which offer,
    p_choice: Number(parsed.data.choice), // which time (0 for neither),
    p_note: parsed.data.note || null, // and the note (or none).
  }); // End of the request.
  if (error) return { error: plainError(error, "Could not save your answer.") }; // Failed: plain message.
  return done( // Refreshes, updates Teams (an online session keeps its link at the new time), and confirms it:
    parsed.data.choice === "0" // if neither works:
      ? "Thanks. The session stays at its current time, and the other side has been told." // says it stays,
      : "Session moved. Everyone has been told.", // otherwise says it moved.
  ); // (end of the message)
} // End of answerMove.

// The side that offered new times takes the offer back (the session stays where it is).
export async function withdrawMove(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireViewer(); // Makes sure someone is signed in.
  const id = z.uuid().safeParse(formData.get("offer_id")); // Reads and checks the offer's id.
  if (!id.success) return { error: "Could not read that request." }; // Problem: plain message.
  const supabase = await createClient(); // Connects to the database.
  const { error } = await supabase.rpc("withdraw_session_move", { p_offer: id.data }); // Asks the database to take it back.
  if (error) return { error: plainError(error, "Could not take the offer back.") }; // Failed: plain message.
  revalidatePath("/schedule"); // Refreshes the schedule page.
  return { message: "Offer taken back. The session stays at its current time." }; // Confirms it.
} // End of withdrawMove.

// Stops a weekly booking, cancelling its future sessions.
export async function stopBooking(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireViewer(); // Makes sure someone is signed in.
  const parsed = cancelSchema.safeParse(Object.fromEntries(formData)); // Checks the form against the rules.
  if (!parsed.success) return { error: "Could not read that request." }; // Problem: plain message.

  const supabase = await createClient(); // Connects to the database.
  const { error } = await supabase.rpc("cancel_booking", { // Asks the database to stop it:
    p_booking: parsed.data.id, // which booking,
    p_reason: parsed.data.reason || null, // the reason (or none),
    p_for: parsed.data.on_behalf || null, // who it's for (or none).
  }); // End of the request.
  if (error) return { error: plainError(error, "Could not stop the booking.") }; // Failed: plain message.
  return done("Booking stopped. Its future sessions are cancelled."); // Refreshes, updates Teams, and confirms it.
} // End of stopBooking.

// ---------------------------------------------------------------------------
// After a session: completed or no-show
// ---------------------------------------------------------------------------
const outcomeSchema = z.object({ id: z.uuid(), outcome: z.enum(["completed", "no_show"]) }); // The rules: the session, and done or no-show.

// After a no-show, or signing on to a late-cancelled session, says how long
// to work on set work and until about when (Carla, 27 Dec 2026). The time is
// the booked time, or up to the 2 hr minimum for a casual on a short day.
async function setWorkWords(supabase: Awaited<ReturnType<typeof createClient>>, sessionId: string): Promise<string> { // Takes the database connection and the session.
  const [{ data: minutes }, { data: s }] = await Promise.all([ // Reads, at once:
    supabase.rpc("no_show_work_minutes", { p_session: sessionId }), // the minutes to work,
    supabase.from("sessions").select("starts_at").eq("id", sessionId).maybeSingle(), // and when the session started.
  ]); // End of the reads.
  if (typeof minutes !== "number" || !s?.starts_at) return "Please work on your set work on your Training page for the booked time."; // Could not read them: a general line.
  const until = new Date(new Date(s.starts_at as string).getTime() + minutes * 60000).toISOString(); // When the work time ends.
  const time = minutes < 60 ? `${minutes} min` : `${Math.round((minutes / 60) * 100) / 100} hr`; // The time in words.
  return `You are paid for ${time}, so please work on your set work on your Training page for that time (until about ${clockTime(localClock(until))}).`; // The line.
} // End of setWorkWords.

// Records whether a session happened or was a no-show.
export async function recordOutcome(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireViewer(); // Makes sure someone is signed in.
  const parsed = outcomeSchema.safeParse(Object.fromEntries(formData)); // Checks the form against the rules.
  if (!parsed.success) return { error: "Choose done or no-show." }; // Problem: asks them to choose.

  const supabase = await createClient(); // Connects to the database.
  const { error } = await supabase.rpc("record_session_outcome", { // Asks the database to record it:
    p_session: parsed.data.id, // which session,
    p_status: parsed.data.outcome, // and the outcome.
  }); // End of the request.
  if (error) return { error: plainError(error, "Could not save that.") }; // Failed: plain message.
  if (parsed.data.outcome === "no_show") { // A no-show: checks whether it was saved as one (Carla, 22 Nov 2026; contract clause 3.4).
    const { data: after } = await supabase.from("sessions").select("cancel_reason_kind").eq("id", parsed.data.id).maybeSingle(); // Reads why the session closed.
    if (after?.cancel_reason_kind === "change_pending") { // A change to the session was waiting for approval:
      return done("A change to this session was waiting for approval, so it is not a no-show for you or the family. CLG has been told and will follow up and rebook it."); // explains what happened instead.
    } // End of the change case.
    return done(`Saved as a no-show. It shows as this session's summary, so you do not need to write one, and your last plan carries over to the next session. ${await setWorkWords(supabase, parsed.data.id)}`); // Says no summary is needed (Carla, 30 Dec 2026) and how long to work on set work.
  } // End of the no-show check.
  return done("Saved."); // Refreshes, updates Teams, and confirms it.
} // End of recordOutcome.

// ---------------------------------------------------------------------------
// Running late (Carla, 18 Nov 2026)
// ---------------------------------------------------------------------------
const lateSchema = z.object({ // The rules:
  id: z.uuid(), // the session,
  minutes: z.coerce.number().int().min(5).max(90), // about how late (5 to 90 minutes),
  reason: z.string().trim().min(3).max(300), // and why (only CLG sees this).
}); // End of the rules.

// A tutor tells the family and CLG they are running late for a session.
export async function tellRunningLate(_prev: FormState, formData: FormData): Promise<FormState> { // Takes the form; gives back a message.
  await requireViewer(); // Makes sure someone is signed in.
  const parsed = lateSchema.safeParse(Object.fromEntries(formData)); // Checks the form against the rules.
  if (!parsed.success) return { error: "Choose about how late you will be, and say briefly why." }; // Problem: asks for both.
  const supabase = await createClient(); // Connects to the database.
  const { error } = await supabase.rpc("tell_running_late", { // Asks the database to send it:
    p_session: parsed.data.id, // which session,
    p_minutes: parsed.data.minutes, // about how late,
    p_reason: parsed.data.reason, // and why.
  }); // End of the request.
  if (error) return { error: plainError(error, "Could not send that. Please contact CLG directly.") }; // Failed: plain message.
  revalidatePath("/schedule"); // Refreshes the schedule page.
  return { message: "Sent. The family and CLG have been told you are running late." }; // Confirms it.
} // End of tellRunningLate.

// ---------------------------------------------------------------------------
// Tutors: how and where they work
// ---------------------------------------------------------------------------
// A tutor saves how they work (online, in-person) and which libraries they use.
export async function saveTutorPlaces(_prev: FormState, formData: FormData): Promise<FormState> {
  const viewer = await requireViewer(); // Makes sure someone is signed in, and gets who they are.
  if (!viewer.roles.includes("tutor")) return { error: "Only tutors can set this." }; // Only tutors can do this.

  const online = formData.get("online") === "on"; // True if "online" is ticked.
  const inPerson = formData.get("in_person") === "on"; // True if "in-person" is ticked.
  const learningSupport = formData.get("learning_support") === "on"; // True if "learning support" is ticked.
  if (!online && !inPerson) return { error: "Choose online, in-person, or both." }; // At least one way of working is needed.
  const libraries = z.array(z.uuid()).safeParse(formData.getAll("library")); // Checks the ticked libraries' ids.
  if (!libraries.success) return { error: "Could not read the libraries you chose." }; // Odd ids: plain message.
  if (inPerson && libraries.data.length === 0) return { error: "Tick at least one library for in-person sessions." }; // In-person needs at least one library.

  const supabase = await createClient(); // Connects to the database.
  const settings = await supabase.from("tutor_session_settings").upsert({ // Saves the settings (adds or updates the row):
    tutor_id: viewer.id, // for this tutor,
    online, // online or not,
    in_person: inPerson, // in-person or not,
    learning_support: learningSupport, // learning support or not.
  }); // End of the save.
  if (settings.error) return { error: "Could not save your settings." }; // Failed: plain message.

  const current = await supabase.from("tutor_places").select("library_id").eq("tutor_id", viewer.id); // Reads the tutor's current libraries.
  const had = new Set((current.data ?? []).map((r) => r.library_id as string)); // The libraries they had.
  const want = new Set(libraries.data); // The libraries they want now.
  const remove = [...had].filter((id) => !want.has(id)); // Ones to remove: had but no longer wanted.
  const add = [...want].filter((id) => !had.has(id)).map((library_id) => ({ tutor_id: viewer.id, library_id })); // Ones to add: wanted but not had.
  if (remove.length) { // If any to remove:
    const r = await supabase.from("tutor_places").delete().eq("tutor_id", viewer.id).in("library_id", remove); // deletes them,
    if (r.error) return { error: "Could not update your libraries." }; // failed: plain message.
  } // End of removing.
  if (add.length) { // If any to add:
    const r = await supabase.from("tutor_places").insert(add); // adds them,
    if (r.error) return { error: "Could not update your libraries." }; // failed: plain message.
  } // End of adding.
  return done("Saved."); // Refreshes, updates Teams, and confirms it.
} // End of saveTutorPlaces.

// ---------------------------------------------------------------------------
// Admins: the list of libraries
// ---------------------------------------------------------------------------
// The rules for a library:
const librarySchema = z.object({
  name: z.string().trim().min(1, "Enter the library's name.").max(200), // its name,
  suburb: z.string().trim().max(100).optional(), // the suburb (optional),
  address: z.string().trim().max(300).optional(), // the address (optional),
  latitude: z.union([z.coerce.number().min(-90).max(90), z.literal("")]).optional(), // its latitude (optional),
  longitude: z.union([z.coerce.number().min(-180).max(180), z.literal("")]).optional(), // its longitude (optional).
}); // End of the rules.

// An admin adds a library to the list.
export async function addLibrary(_prev: FormState, formData: FormData): Promise<FormState> {
  const viewer = await requireViewer(); // Makes sure someone is signed in, and gets who they are.
  if (!viewer.roles.includes("admin")) return { error: "Only admins can add libraries." }; // Only admins can do this.
  const parsed = librarySchema.safeParse(Object.fromEntries(formData)); // Checks the form against the rules.
  if (!parsed.success) return { error: parsed.error.issues[0].message }; // Shows the first rule that failed.

  const supabase = await createClient(); // Connects to the database.
  const { error } = await supabase.from("libraries").insert({ // Saves the library:
    name: parsed.data.name, // its name,
    suburb: parsed.data.suburb || null, // the suburb (or none),
    address: parsed.data.address || null, // the address (or none),
    latitude: parsed.data.latitude === "" ? null : (parsed.data.latitude ?? null), // the latitude (or none),
    longitude: parsed.data.longitude === "" ? null : (parsed.data.longitude ?? null), // the longitude (or none).
  }); // End of the save.
  if (error) return { error: error.code === "23505" ? "That library is already listed." : "Could not add the library." }; // Failed: says if it's already listed, or a general message.
  return done("Library added."); // Refreshes, updates Teams, and confirms it.
} // End of addLibrary.

// An admin turns a library on or off in the list.
export async function setLibraryActive(formData: FormData) {
  const viewer = await requireViewer(); // Makes sure someone is signed in, and gets who they are.
  if (!viewer.roles.includes("admin")) return; // Only admins can do this.
  const id = z.uuid().safeParse(formData.get("id")); // Reads and checks the library's id.
  if (!id.success) return; // Bad id: does nothing.
  const supabase = await createClient(); // Connects to the database.
  await supabase // Saves:
    .from("libraries") // in the libraries table,
    .update({ active: formData.get("active") === "true" }) // on or off, from the form,
    .eq("id", id.data); // for this library.
  revalidatePath("/schedule"); // Refreshes the schedule page.
} // End of setLibraryActive.

// Sets whether a library opens on public holidays (Carla, 20 Nov 2026:
// libraries are closed on public holidays unless an admin says otherwise).
// The database only lets admins change libraries.
export async function setLibraryPublicHolidays(formData: FormData) {
  const viewer = await requireViewer(); // Makes sure someone is signed in, and gets who they are.
  if (!viewer.roles.includes("admin")) return; // Only admins can do this.
  const id = z.uuid().safeParse(formData.get("id")); // Reads and checks the library's id.
  if (!id.success) return; // Bad id: does nothing.
  const supabase = await createClient(); // Connects to the database.
  await supabase // Saves:
    .from("libraries") // in the libraries table,
    .update({ open_public_holidays: formData.get("open") === "true" }) // open or closed on public holidays, from the form,
    .eq("id", id.data); // for this library.
  revalidatePath("/schedule"); // Refreshes the schedule page.
} // End of setLibraryPublicHolidays.

// ---------------------------------------------------------------------------
// Away dates
// ---------------------------------------------------------------------------
// The rules for away dates:
const awaySchema = z
  .object({ // (the fields:)
    who: z.string().min(1, "Choose who will be away."), // who will be away,
    from_date: z.iso.date("Choose the first day away."), // the first day,
    to_date: z.iso.date("Choose the last day away."), // the last day,
    reason: z.string().trim().max(300).optional(), // the reason (optional),
    tutor_offer: z.string().trim().max(1000).optional(), // what the tutor offers instead (optional),
    time_off_kind: z.enum(["full", "online"]).optional(), // for a tutor: full time off, or still tutoring online (Carla, 30 Dec 2026),
    online_hours: z.enum(["usual", "different"]).optional(), // and, when still online, their usual online times or different ones.
  }) // (end of the fields)
  .refine((v) => v.to_date >= v.from_date, { message: "The last day must be on or after the first day." }); // and the last day can't be before the first.

// "who" is "me" for a tutor's own dates, or "student:<id>" for a child.
export async function addAwayDates(_prev: FormState, formData: FormData): Promise<FormState> {
  const viewer = await requireViewer(); // Makes sure someone is signed in, and gets who they are.
  const parsed = awaySchema.safeParse(Object.fromEntries(formData)); // Checks the form against the rules.
  if (!parsed.success) return { error: parsed.error.issues[0].message }; // Shows the first rule that failed.
  const v = parsed.data; // The checked values.
  const studentId = v.who.startsWith("student:") ? v.who.slice(8) : null; // The student's id, if it's for a student.
  if (studentId && !z.uuid().safeParse(studentId).success) return { error: "Choose who will be away." }; // Odd id: asks them to choose again.

  const online = !studentId && v.time_off_kind === "online"; // Whether a tutor is still tutoring online during their time off.
  if (!studentId && !v.time_off_kind) return { error: "Choose full time off, or still available for online tutoring." }; // A tutor must choose one.
  if (online && !v.online_hours) return { error: "Choose your usual online times, or different times." }; // Still online: the hours must be chosen.
  // The different times, one row per day and time (rows left empty are skipped):
  const days = formData.getAll("online_day").map(String); // the days chosen,
  const starts = formData.getAll("online_start").map(String); // the start times,
  const ends = formData.getAll("online_end").map(String); // and the end times.
  const onlineTimes = online && v.online_hours === "different" // Only for different times:
    ? days // each row,
        .map((d, i) => ({ weekday: Number(d), starts_at: starts[i] ?? "", ends_at: ends[i] ?? "" })) // as a day and two times,
        .filter((t) => t.weekday && t.starts_at && t.ends_at) // keeping rows with all three filled in.
    : null; // (none otherwise)
  if (onlineTimes && onlineTimes.length === 0) return { error: "Add at least one day and time you can tutor online." }; // Different times need at least one.

  const supabase = await createClient(); // Connects to the database.
  const { data, error } = await supabase.rpc("add_away_dates", { // Asks the database to save the dates, and gets how many sessions were cancelled:
    p_tutor: studentId ? null : viewer.id, // the tutor (when it's their own dates),
    p_student: studentId, // the student (when it's a child's dates),
    p_from: v.from_date, // the first day,
    p_to: v.to_date, // the last day,
    p_reason: v.reason || null, // the reason (or none),
    p_tutor_offer: studentId ? null : v.tutor_offer || null, // the tutor's offer (tutors only, or none),
    p_online_ok: online, // whether they are still tutoring online,
    p_online_hours: online ? v.online_hours : null, // which hours (only when still online),
    p_online_times: onlineTimes, // and the different times (only for different times).
  }); // End of the request.
  if (error) return { error: plainError(error, "Could not save the away dates.") }; // Failed: plain message.
  // A tutor's away dates wait 2 hours, so a mistake can be fixed by removing
  // them. Then CLG is told and sorts out each session (Carla, 22 Nov 2026).
  if (!studentId) // For a tutor's own dates:
    return done( // refreshes, updates Teams, and tells them:
      online // the words depend on whether they are still tutoring online:
        ? "Saved. Online sessions in your online times stay booked. In 2 hours CLG will be told about any other booked sessions on these dates, and will offer each family another time, an online session or another tutor, or cancel. Remove the dates before then if you made a mistake." // still online,
        : "Saved. In 2 hours CLG will be told about any booked sessions on these dates, and will offer each family another time or tutor, or cancel. Remove the dates before then if you made a mistake.", // full time off.
    ); // (end of the message)
  const n = Number(data ?? 0); // How many sessions were cancelled.
  return done(n ? `Saved. ${n} booked session${n === 1 ? " was" : "s were"} cancelled.` : "Saved. No booked sessions were affected."); // Refreshes, updates Teams, and says how many (or none).
} // End of addAwayDates.

// The family answers "Would you like this session online with the same
// tutor?" during a tutor's time off (Carla, 30 Dec 2026): online, or cancel
// with no charge, with an optional different time for CLG's Requests list.
export async function answerAwayOnlineOffer(_prev: FormState, formData: FormData): Promise<FormState> { // Takes the form; gives back a message or an error.
  const viewer = await requireViewer(); // Makes sure someone is signed in (and keeps who).
  const parsed = z // Checks the form:
    .object({ session: z.uuid(), choice: z.enum(["online", "cancel"]), note: z.string().trim().max(1000, "Please keep it under 1,000 characters.").optional() }) // the session, the choice, and a different time wanted,
    .safeParse(Object.fromEntries(formData)); // from the form values.
  if (!parsed.success) return { error: parsed.error.issues[0].message }; // Shows the first rule that failed.
  const { session, choice, note } = parsed.data; // The checked answers.
  const wanted = choice === "cancel" ? readWantedTimes(formData) : null; // The times picked from the tutor's free times (if any; only when cancelling).
  const askText = note || (wanted ? wantedTimesText(wanted.times) : ""); // The words for the request: their own, or the picked times in words.
  const supabase = await createClient(); // Connects to the database.
  const { error } = await supabase.rpc("answer_away_online_offer", { p_session: session, p_choice: choice, p_note: askText || null }); // Sends the answer (the database checks it is their family).
  if (error) return { error: plainError(error, "Sorry, your answer could not be saved. Please try again.") }; // The database said no.
  if (choice === "online") return done("Thank you. The session is now online with the same tutor. The Teams link will show on the session."); // Online: refreshes, updates Teams, and says so.
  if (wanted) { // Times were picked:
    const requestId = await newestOwnRequest(supabase, viewer.id, session); // the request just made,
    const problem = requestId ? await saveWantedTimes(supabase, requestId, wanted) : null; // saves the times on it.
    if (problem) return done(`Thank you. The session is cancelled with no charge. ${problem} CLG has your times in words and will be in touch.`); // A time was just taken: says so.
  } // End of the picked times.
  return done(askText ? "Thank you. The session is cancelled with no charge. CLG has the time you asked for and will be in touch." : "Thank you. The session is cancelled with no charge."); // Cancelled: refreshes and says so.
} // End of answerAwayOnlineOffer.

// Removes away dates.
export async function removeAwayDates(formData: FormData) {
  await requireViewer(); // Makes sure someone is signed in.
  const id = z.uuid().safeParse(formData.get("id")); // Reads and checks the id.
  if (!id.success) return; // Bad id: does nothing.
  const supabase = await createClient(); // Connects to the database.
  await supabase.rpc("remove_away_dates", { p_id: id.data }); // Asks the database to remove them.
  revalidatePath("/schedule"); // Refreshes the schedule page.
} // End of removeAwayDates.

// ---------------------------------------------------------------------------
// Waitlist
// ---------------------------------------------------------------------------
// The rules for joining the waitlist:
const waitSchema = z.object({
  student_id: z.uuid(), // which student,
  subject: z.string().trim().min(1).max(100), // the subject,
  minutes: z.coerce.number().int().min(60).max(240), // how long, 60 to 240 minutes,
  online: z.enum(["0", "1"]), // online or not ("1" or "0"),
  libraries: z.string().optional(), // libraries, as a comma list (optional),
  weekdays: z.string().optional(), // weekdays, as a comma list (optional),
  earliest: z.union([z.iso.time(), z.literal("")]).optional(), // earliest start time (optional),
  latest: z.union([z.iso.time(), z.literal("")]).optional(), // latest start time (optional),
  note: z.string().trim().max(1000).optional(), // a note (optional).
}); // End of the rules.

// Adds a student to the waitlist.
export async function joinWaitlist(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireViewer(); // Makes sure someone is signed in.
  const parsed = waitSchema.safeParse(Object.fromEntries(formData)); // Checks the form against the rules.
  if (!parsed.success) return { error: "Could not read that request." }; // Problem: plain message.
  const v = parsed.data; // The checked values.
  const libraries = (v.libraries ?? "").split(",").filter(Boolean); // The libraries as a list.
  if (!z.array(z.uuid()).safeParse(libraries).success) return { error: "Could not read the libraries." }; // Odd ids: plain message.
  const weekdays = (v.weekdays ?? "").split(",").filter(Boolean).map(Number); // The weekdays as a list of numbers.

  const supabase = await createClient(); // Connects to the database.
  const { error } = await supabase.rpc("join_waitlist", { // Asks the database to add them:
    p_student: v.student_id, // the student,
    p_subject: v.subject, // the subject,
    p_minutes: v.minutes, // the length,
    p_online: v.online === "1", // online or not,
    p_libraries: libraries, // the libraries,
    p_weekdays: weekdays.length ? weekdays : null, // the weekdays (or none),
    p_earliest: v.earliest || null, // earliest start (or none),
    p_latest: v.latest || null, // latest start (or none),
    p_tutor: null, // no particular tutor,
    p_note: v.note || null, // the note (or none).
  }); // End of the request.
  if (error) return { error: plainError(error, "Could not add to the waitlist.") }; // Failed: plain message.
  return done("Added to the waitlist. CLG will be in touch when a suitable tutor is available."); // Refreshes, updates Teams, and confirms it.
} // End of joinWaitlist.

// Takes a student off the waitlist.
export async function leaveWaitlist(formData: FormData) {
  await requireViewer(); // Makes sure someone is signed in.
  const id = z.uuid().safeParse(formData.get("id")); // Reads and checks the id.
  if (!id.success) return; // Bad id: does nothing.
  const supabase = await createClient(); // Connects to the database.
  await supabase.rpc("leave_waitlist", { p_id: id.data, p_reason: "withdrawn" }); // Asks the database to remove them, noting they withdrew.
  revalidatePath("/schedule"); // Refreshes the schedule page.
} // End of leaveWaitlist.

// Records that a CLG admin checked in with a waiting family this week
// (Carla, 22 Nov 2026). The database checks it is a front desk admin.
export async function waitlistCheckedIn(formData: FormData) {
  await requireViewer(); // Makes sure someone is signed in.
  const id = z.uuid().safeParse(formData.get("id")); // Reads and checks the waitlist place's id.
  if (!id.success) return; // Bad id: does nothing.
  const supabase = await createClient(); // Connects to the database.
  await supabase.rpc("waitlist_checked_in", { p_id: id.data }); // Asks the database to record the check-in now.
  revalidatePath("/schedule"); // Refreshes the schedule page, so the tag and number update.
} // End of waitlistCheckedIn.

// An owner or Operations admin cancels a session that falls on a tutor's
// away dates (Carla, 22 Nov 2026: away dates no longer cancel on their own).
// The family gets full credit and is told.
export async function cancelForTutorAway(formData: FormData) {
  await requireViewer(); // Makes sure someone is signed in.
  const id = z.uuid().safeParse(formData.get("id")); // Reads and checks the session's id.
  if (!id.success) return; // Bad id: does nothing.
  const supabase = await createClient(); // Connects to the database.
  await supabase.rpc("cancel_for_tutor_away", { p_session: id.data }); // Asks the database to cancel it (it checks the person is an admin).
  revalidatePath("/schedule"); // Refreshes the schedule page, so the list and number update.
} // End of cancelForTutorAway.

// ---------------------------------------------------------------------------
// Tutor sign on and off
// ---------------------------------------------------------------------------
// The rules for signing on:
const signOnSchema = z.object({
  id: z.uuid(), // which session,
  latitude: z.coerce.number().min(-90).max(90).optional(), // latitude (optional),
  longitude: z.coerce.number().min(-180).max(180).optional(), // longitude (optional).
}); // End of the rules.

// The position (library sessions only) is checked against the library and
// not stored.
export async function signOn(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireViewer(); // Makes sure someone is signed in.
  const raw = Object.fromEntries([...formData.entries()].filter(([, v]) => v !== "")); // The form's fields, leaving out blank ones.
  const parsed = signOnSchema.safeParse(raw); // Checks them against the rules.
  if (!parsed.success) return { error: "Could not read that request." }; // Problem: plain message.

  const supabase = await createClient(); // Connects to the database.
  const { data, error } = await supabase.rpc("sign_on", { // Asks the database to sign on, and gets how it went:
    p_session: parsed.data.id, // which session,
    p_latitude: parsed.data.latitude ?? null, // latitude (or none),
    p_longitude: parsed.data.longitude ?? null, // longitude (or none).
  }); // End of the request.
  if (error) return { error: plainError(error, "Could not sign you on.") }; // Failed: plain message.
  const { data: signedOn } = await supabase.from("sessions").select("status").eq("id", parsed.data.id).maybeSingle(); // Reads the session's status.
  if (signedOn?.status === "cancelled") { // Signed on to a late-cancelled session (Carla, 27 Dec 2026):
    return done(`Signed on for set work. ${await setWorkWords(supabase, parsed.data.id)}`); // says how long to work.
  } // End of the late-cancel case.
  const messages: Record<string, string> = { // The message for each result:
    online: "Signed on.", // online,
    at_library: "Signed on at the library.", // at the library,
    not_at_library: "Signed on. The check did not place you at the library, so CLG will take a look.", // not placed at the library,
    no_location: "Signed on without a location check. CLG will take a look.", // no location given.
  }; // End of the messages.
  return done(messages[String(data)] ?? "Signed on."); // Refreshes, updates Teams, and shows the right message.
} // End of signOn.

// The rules for a different finish time:
const endTimeSchema = z.object({
  id: z.uuid(), // which session,
  date: z.iso.date(), // the date,
  end_time: z.iso.time("Enter the time you finished."), // the time they finished,
  note: z.string().trim().min(1, "Please say why the time was different.").max(500), // why it was different.
}); // End of the rules.

// A tutor records a different finish time, for an admin to confirm.
export async function recordEndTime(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireViewer(); // Makes sure someone is signed in.
  const parsed = endTimeSchema.safeParse(Object.fromEntries(formData)); // Checks the form against the rules.
  if (!parsed.success) return { error: parsed.error.issues[0].message }; // Shows the first rule that failed.
  const v = parsed.data; // The checked values.

  const supabase = await createClient(); // Connects to the database.
  const { error } = await supabase.rpc("record_end_time", { // Asks the database to record it:
    p_session: v.id, // which session,
    // Postgres reads the date and time in Adelaide time.
    p_end: `${v.date} ${v.end_time} Australia/Adelaide`, // the finish date and time,
    p_note: v.note, // and why.
  }); // End of the request.
  if (error) return { error: plainError(error, "Could not save the time.") }; // Failed: plain message.
  return done("Saved. CLG will confirm the time."); // Refreshes, updates Teams, and confirms it.
} // End of recordEndTime.

// The rules for confirming times:
const confirmSchema = z.object({
  id: z.uuid(), // which session,
  date: z.iso.date(), // the date,
  from_time: z.iso.time("Enter the start time."), // the start time,
  to_time: z.iso.time("Enter the end time."), // the end time.
}); // End of the rules.

// An admin confirms a session's actual start and end times.
export async function confirmTimes(_prev: FormState, formData: FormData): Promise<FormState> {
  const viewer = await requireViewer(); // Makes sure someone is signed in, and gets who they are.
  if (!viewer.roles.includes("admin")) return { error: "Only admins can confirm times." }; // Only admins can do this.
  const parsed = confirmSchema.safeParse(Object.fromEntries(formData)); // Checks the form against the rules.
  if (!parsed.success) return { error: parsed.error.issues[0].message }; // Shows the first rule that failed.
  const v = parsed.data; // The checked values.

  const supabase = await createClient(); // Connects to the database.
  const { error } = await supabase.rpc("confirm_session_times", { // Asks the database to confirm them:
    p_session: v.id, // which session,
    p_from: `${v.date} ${v.from_time} Australia/Adelaide`, // the start, in Adelaide time,
    p_to: `${v.date} ${v.to_time} Australia/Adelaide`, // the end, in Adelaide time.
  }); // End of the request.
  if (error) return { error: plainError(error, "Could not confirm the times.") }; // Failed: plain message.
  return done("Times confirmed."); // Refreshes, updates Teams, and confirms it.
} // End of confirmTimes.

// ---------------------------------------------------------------------------
// Notices
// ---------------------------------------------------------------------------
// Marks all of this person's notices as read.
export async function markNoticesRead() {
  await requireViewer(); // Makes sure someone is signed in.
  const supabase = await createClient(); // Connects to the database.
  await supabase.rpc("mark_notices_read"); // Asks the database to mark them read.
  revalidatePath("/schedule"); // Refreshes the schedule page.
} // End of markNoticesRead.

// The rules for ticking off one notice (Carla, 20 Nov 2026):
const tickOffSchema = z.object({
  id: z.uuid(), // which notice,
  action: z.enum(["seen", "done", "not_done"]), // seen, done, or not done after all.
}); // End of the rules.

// Ticks off one of this person's notices as seen, done, or not done after
// all. The database checks the notice is their own and already delivered.
export async function tickOffNotice(formData: FormData) {
  await requireViewer(); // Makes sure someone is signed in.
  const parsed = tickOffSchema.safeParse(Object.fromEntries(formData)); // Checks the form against the rules.
  if (!parsed.success) return; // Not a real notice or action: does nothing.
  const supabase = await createClient(); // Connects to the database.
  await supabase.rpc("tick_off_notice", { p_id: parsed.data.id, p_action: parsed.data.action }); // Asks the database to tick it off.
  revalidatePath("/schedule"); // Refreshes the schedule page (and its unread numbers).
} // End of tickOffNotice.

// ---------------------------------------------------------------------------
// Book again: the family's answer, and school term dates (admins)
// ---------------------------------------------------------------------------
// The rules for the family's "book again?" answer:
const renewalSchema = z.object({
  id: z.uuid(), // which question,
  same_again: z.enum(["yes", "no"], "Please say whether you would like the same again."), // the same again, yes or no,
  book_until: z.iso.date("Please choose a new book-till date."), // the new book-till date,
  school_holidays: z.enum(["yes", "no"], "Please say whether you would like sessions during school holidays."), // school holiday sessions, yes or no,
  public_holidays: z.enum(["yes", "no"], "Please say whether you would like sessions on public holidays."), // public holiday sessions, yes or no,
  change_what: z.enum(["time", "tutor", "both"]).optional(), // what to change (optional),
  change_reason: z.string().trim().max(1000).optional(), // why (optional),
  feedback: z.string().trim().max(2000).optional(), // feedback (optional).
}); // End of the rules.

// A family answers "book again?": same again or not, a new book-till date,
// and the two holiday questions.
export async function answerRenewal(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireViewer(); // Makes sure someone is signed in.
  const parsed = renewalSchema.safeParse(Object.fromEntries(formData)); // Checks the form against the rules.
  if (!parsed.success) return { error: parsed.error.issues[0].message }; // Shows the first rule that failed.
  const v = parsed.data; // The checked values.
  if (v.same_again === "no" && !v.change_what) return { error: "Please say what you would like to change." }; // "No" needs what to change.

  const supabase = await createClient(); // Connects to the database.
  const { error } = await supabase.rpc("answer_book_again", { // Asks the database to save the answer:
    p_renewal: v.id, // which question,
    p_same_again: v.same_again === "yes", // same again or not,
    p_book_until: v.book_until, // the new book-till date,
    p_school_holidays: v.school_holidays === "yes", // school holiday sessions or not,
    p_public_holidays: v.public_holidays === "yes", // public holiday sessions or not,
    p_change_what: v.same_again === "no" ? (v.change_what ?? null) : null, // what to change (only when "no"),
    p_change_reason: v.change_reason || null, // why (or none),
    p_feedback: v.feedback || null, // feedback (or none),
    p_testimonial_ok: formData.get("testimonial_ok") === "on", // and whether their feedback may be quoted.
  }); // End of the request.
  if (error) return { error: plainError(error, "Could not save your answer.") }; // Failed: plain message.
  return done( // Refreshes, updates Teams, and tells them:
    v.same_again === "yes" // if the same again,
      ? "Thank you. Your tutor has been asked to confirm the new dates." // that the tutor will confirm,
      : "Thank you. CLG will be in touch to arrange the change.", // otherwise that CLG will be in touch.
  ); // (end of the message)
} // End of answerRenewal.

// The rules for school term dates:
const termSchema = z
  .object({ // (the fields:)
    state: z.enum(["SA", "NSW", "VIC", "QLD", "WA", "TAS", "ACT", "NT"]), // the state,
    calendar: z.enum(["public", "private"]).default("public"), // public or private school calendar (public by default),
    term: z.coerce.number().int().min(1).max(4), // term 1 to 4,
    starts_on: z.iso.date("Enter the first day of term."), // the first day,
    ends_on: z.iso.date("Enter the last day of term."), // the last day.
  }) // (end of the fields)
  .refine((v) => v.ends_on > v.starts_on, { message: "The last day must be after the first day." }); // and the last day must be after the first.

// An admin adds or changes a school term's dates.
export async function addTerm(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireViewer(); // Makes sure someone is signed in (the database checks for an admin).
  const parsed = termSchema.safeParse(Object.fromEntries(formData)); // Checks the form against the rules.
  if (!parsed.success) return { error: parsed.error.issues[0].message }; // Shows the first rule that failed.
  const v = parsed.data; // The checked values.
  const supabase = await createClient(); // Connects to the database.
  const { error } = await supabase.from("school_terms").upsert( // Saves the term (adds, or updates if it's already there):
    { // (the values:)
      state: v.state, // the state,
      calendar: v.calendar, // the calendar,
      year: Number(v.starts_on.slice(0, 4)), // the year, from the first day,
      term: v.term, // the term number,
      starts_on: v.starts_on, // the first day,
      ends_on: v.ends_on, // the last day.
    }, // (end of the values)
    { onConflict: "state,calendar,year,term" }, // The same state, calendar, year and term means the same row.
  ); // End of the save.
  if (error) return { error: "Could not save the term. Only CLG admins can change term dates." }; // Failed: plain message.
  return done("Term saved."); // Refreshes, updates Teams, and confirms it.
} // End of addTerm.

// ---------------------------------------------------------------------------
// Tutors confirm their availability each term
// ---------------------------------------------------------------------------
// A tutor confirms (or changes) their availability for next term.
export async function confirmAvailability(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireViewer(); // Makes sure someone is signed in.
  const id = z.uuid().safeParse(formData.get("id")); // Reads and checks the id.
  if (!id.success) return { error: "Could not read that check." }; // Bad id: plain message.
  const changed = formData.get("answer") === "changed"; // True if they said it has changed.
  const supabase = await createClient(); // Connects to the database.
  const { error } = await supabase.rpc("confirm_availability", { p_check: id.data, p_changed: changed }); // Asks the database to save the answer.
  if (error) return { error: plainError(error, "Could not save your answer.") }; // Failed: plain message.
  return done("Thanks. Your availability is confirmed for next term."); // Refreshes, updates Teams, and thanks them.
} // End of confirmAvailability.

// ---------------------------------------------------------------------------
// Where a child can have sessions (families and admins)
// ---------------------------------------------------------------------------
// How long the family wants to book for (families and CLG admins).
const bookingLengthSchema = z.object({
  student_id: z.uuid("Could not read which child this is for."), // which child,
  book_until: z.iso.date("Please choose the last date."), // the last date to book until,
  school_holidays: z.enum(["yes", "no"], "Please say whether sessions go ahead in school holidays."), // sessions in school holidays, yes or no,
  public_holidays: z.enum(["yes", "no"], "Please say whether sessions go ahead on public holidays."), // sessions on public holidays, yes or no.
}); // End of the rules.

// Saves how long a family wants to book for.
export async function saveBookingLength(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireViewer(); // Makes sure someone is signed in.
  const v = bookingLengthSchema.safeParse(Object.fromEntries(formData)); // Checks the form against the rules.
  if (!v.success) return { error: v.error.issues[0].message }; // Shows the first rule that failed.
  const supabase = await createClient(); // Connects to the database.
  const { error } = await supabase.rpc("set_booking_length", { // Asks the database to save it:
    p_student: v.data.student_id, // the child,
    p_until: v.data.book_until, // the last date,
    p_school_holidays: v.data.school_holidays === "yes", // school holidays or not,
    p_public_holidays: v.data.public_holidays === "yes", // public holidays or not.
  }); // End of the request.
  if (error) { // It failed:
    return { error: error.code === "23514" ? "The last date must be from today and within a year." : plainError(error, "Could not save this.") }; // explains the date rule, or a plain message.
  } // End of the failure case.
  const later = await supabase // Looks for weekly bookings that already run past the new date (test finding, 2 Jan 2027):
    .from("bookings") // from the bookings,
    .select("id", { count: "exact", head: true }) // counting only,
    .eq("student_id", v.data.student_id) // for this child,
    .eq("status", "confirmed") // confirmed,
    .gt("last_date", v.data.book_until); // with sessions after the new date.
  if ((later.count ?? 0) > 0) return done(`Saved. Sessions already booked after ${shortDate(v.data.book_until)} stay booked. To stop them, cancel them under Sessions.`); // Says the booked sessions stay, and how to stop them.
  return done("Saved. You can change this at any time."); // Refreshes, updates Teams, and confirms it.
} // End of saveBookingLength.

// Saves where and when a child can have sessions.
export async function saveStudentPlaces(_prev: FormState, formData: FormData): Promise<FormState> {
  await requireViewer(); // Makes sure someone is signed in.
  const student = z.uuid().safeParse(formData.get("student_id")); // Reads and checks the child's id.
  if (!student.success) return { error: "Could not read which child this is for." }; // Bad id: plain message.
  const libraries = z.array(z.uuid()).safeParse(formData.getAll("library")); // Checks the ticked libraries' ids.
  if (!libraries.success) return { error: "Could not read the libraries you chose." }; // Odd ids: plain message.
  let online = formData.get("online") === "on"; // True if "online" is ticked.
  let libraryIds = libraries.data; // The chosen libraries.
  const supabase = await createClient(); // Connects to the database.
  // Families only give preferred times: keep the places CLG has set.
  if (formData.get("keep_places") === "1") { // If the family is only giving times:
    const { data: current } = await supabase // reads the current places:
      .from("student_places") // from the student places table,
      .select("online, library_ids") // online and libraries,
      .eq("student_id", student.data) // for this child,
      .maybeSingle(); // (one at most).
    online = current?.online ?? true; // keeps online as it was (yes if not set),
    libraryIds = (current?.library_ids as string[] | undefined) ?? []; // and keeps the libraries as they were.
  } else if (!online && libraryIds.length === 0) { // Otherwise, if nothing was ticked:
    const { data: travel } = await supabase // reads whether a travel distance is saved:
      .from("student_places") // from the student places table,
      .select("travel_km") // the distance,
      .eq("student_id", student.data) // for this child,
      .maybeSingle(); // (one at most).
    if (!travel?.travel_km) return { error: "Choose online, at least one library, or save a travel distance." }; // none either: asks for one.
  } // End of that check.
  const days = formData.getAll("preferred_day").map(Number).filter((d) => Number.isInteger(d) && d >= 1 && d <= 7); // The preferred weekdays, only 1 to 7.
  const PARTS = ["morning", "midday", "afternoon", "evening"]; // The parts of the day allowed.
  const parts = formData.getAll("preferred_part").map(String).filter((p) => PARTS.includes(p)); // The preferred parts of the day, only allowed ones.

  const { error } = await supabase.from("student_places").upsert({ // Saves (adds or updates the row):
    student_id: student.data, // the child,
    online, // online or not,
    library_ids: libraryIds, // the libraries,
    preferred_days: days.length ? days : null, // preferred days (or none),
    preferred_parts: parts.length ? parts : null, // preferred parts of the day (or none),
    // Exact times were replaced by parts of the day (2 Nov 2026).
    preferred_from: null, // clears the old exact start time,
    preferred_to: null, // and the old exact end time,
    preferred_school_hours: formData.get("preferred_school_hours") === "on", // whether school hours suit,
    tutor_preferences: String(formData.get("tutor_preferences") ?? "").trim().slice(0, 1000) || null, // any tutor preferences (up to 1,000 characters, or none).
  }); // End of the save.
  if (error) return { error: "Could not save the places." }; // Failed: plain message.
  return done("Saved. Offers will start from these places and preferences."); // Refreshes, updates Teams, and confirms it.
} // End of saveStudentPlaces.

// A learner's travel distance: the family's address (or another place they
// choose) and the most km they will travel to a library, in a straight line.
// Families and CLG admins can set it (Carla, 16 Nov 2026).
const studentTravelSchema = z.object({ // The shape of the travel form:
  student_id: z.uuid("Could not read which child this is for."), // which child,
  address: z.string().trim().min(5, "Enter the full street address.").max(300, "Keep the address to 300 characters."), // the street address,
  travel_km: z.coerce.number("Enter a number of km.").int("Enter whole kilometres.").min(1, "Enter at least 1 km.").max(100, "100 km is the most allowed."), // and the most km, 1 to 100.
}); // End of the shape.

export async function saveStudentTravel(_prev: FormState, formData: FormData): Promise<FormState> { // Saves a learner's address and travel distance.
  await requireViewer(); // Makes sure someone is signed in.
  const parsed = studentTravelSchema.safeParse(Object.fromEntries(formData)); // Checks the form values.
  if (!parsed.success) return { error: parsed.error.issues[0].message }; // Not right: says why.
  const point = await findMapPoint(parsed.data.address); // Looks up the address's map point.
  if (!point) return { error: ADDRESS_NOT_FOUND }; // Not found: asks them to check it.
  const supabase = await createClient(); // Connects to the database.
  const { data: current } = await supabase // Reads the current places (to keep them):
    .from("student_places") // from the student places table,
    .select("student_id") // just whether a row exists,
    .eq("student_id", parsed.data.student_id) // for this child,
    .maybeSingle(); // (one at most).
  const travel = { // The travel details to save:
    travel_address: parsed.data.address, // the address as typed,
    travel_latitude: point.latitude, // its map point,
    travel_longitude: point.longitude, // (west to east)
    travel_km: parsed.data.travel_km, // and the distance.
  }; // End of the details.
  const { error } = current // Saves:
    ? await supabase.from("student_places").update(travel).eq("student_id", parsed.data.student_id) // into the existing row,
    : await supabase.from("student_places").insert({ student_id: parsed.data.student_id, online: true, ...travel }); // or a new row (online stays on).
  if (error) return { error: "Could not save the travel distance. Only the child's family and CLG admins can change it." }; // Did not work: says so.
  return done(`Saved. Found: ${point.label}`); // Refreshes and shows the address found, so they can check it.
} // End of saveStudentTravel.

export async function clearStudentTravel(formData: FormData) { // Removes a learner's address and travel distance.
  await requireViewer(); // Makes sure someone is signed in.
  const student = z.uuid().safeParse(formData.get("student_id")); // Checks the child's id.
  if (!student.success) return; // Not right: does nothing.
  const supabase = await createClient(); // Connects to the database.
  const { data: current } = await supabase // Reads the current places:
    .from("student_places") // from the student places table,
    .select("online, library_ids") // online and libraries,
    .eq("student_id", student.data) // for this child,
    .maybeSingle(); // (one at most).
  const keepSomewhere = !current?.online && ((current?.library_ids as string[] | undefined) ?? []).length === 0; // Nothing else would be left:
  await supabase // Clears the travel details:
    .from("student_places") // in the student places table,
    .update({ travel_address: null, travel_latitude: null, travel_longitude: null, travel_km: null, ...(keepSomewhere ? { online: true } : {}) }) // (turning online back on if nothing else is left),
    .eq("student_id", student.data); // for this child.
  revalidatePath("/schedule"); // Refreshes the sessions page.
} // End of clearStudentTravel.
