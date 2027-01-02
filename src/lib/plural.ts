// A count with the right word after it ("1 session", "3 sessions"), so people never see "session(s)".
// Kept in its own small file so any page, form or server action can use it.

// "1 session" or "3 sessions": a count with the right word.
export function plural(n: number, word: string, many = `${word}s`): string { // Takes the number, the word, and (optionally) its plural.
  return `${n} ${n === 1 ? word : many}`; // The number and the word that fits.
} // End of plural.
