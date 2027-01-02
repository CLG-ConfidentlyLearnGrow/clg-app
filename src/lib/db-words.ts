// Summary: tells apart the database's plain-English refusals (written by CLG
// for people to read) from the database's own built-in technical messages.
// Both can arrive with the same code: for example code 42501 is used for
// CLG's own "You cannot do that" refusals and also for Postgres's own
// "permission denied for table training_modules". Only CLG's own words may be
// shown on a page; the technical ones are swapped for a general message
// (test finding, 2 Jan 2027).

// The start or shape of Postgres's own built-in messages, which are never
// written for people: access refusals, rule and duplicate checks on tables,
// and lookups that found no row.
const BUILT_IN_WORDS = /permission denied|row-level security|violates (check|unique|foreign key|not-null|exclusion) constraint|duplicate key value|null value in column|query returned (no|more than one) row|must be owner of|(relation|function|column|schema) .* does not exist|invalid input syntax|value too long/i; // Each part matches one kind of built-in message.

// A database error as the app receives it: an optional code and a message.
type DbError = { code?: string | null; message?: string | null }; // (code and message may be missing)

// True when the error carries one of the given codes and its message is CLG's
// own plain words (not one of Postgres's built-in technical messages), so the
// page can show the message as it is.
export function ownWords<E extends DbError>(error: E | null | undefined, codes: readonly string[]): error is E { // (when true, the page also knows the error is there)
  if (!error) return false; // No error: nothing to show.
  if (!codes.includes(error.code ?? "")) return false; // Not one of the codes CLG writes plain refusals with.
  return !BUILT_IN_WORDS.test(error.message ?? ""); // CLG's own words, unless it reads like a built-in message.
} // End of ownWords.
