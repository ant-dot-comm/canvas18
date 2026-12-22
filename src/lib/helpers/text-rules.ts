/**
 * Limits on what people can type. The database enforces the same limits
 * (supabase/migrations/*_harden_data.sql), so a request that skips the app
 * gets the same answer. `supabase/tests/rules.test.ts` writes values at and
 * past each limit into a real database and fails if the two ever disagree:
 * change a limit here and in a new migration together.
 *
 * Lengths are counted in characters (code points), the way Postgres counts
 * them, so an emoji is one character, not two.
 */
export const LIMITS = {
  nickname: { min: 2, max: 30 },
  realName: { max: 60 },
  playerName: { min: 1, max: 60 },
  groupName: { min: 1, max: 60 },
  groupDescription: { max: 280 },
  eventName: { min: 1, max: 60 },
  teamName: { max: 30 },
  strokes: { min: 1, max: 15 },
  putts: { min: 0, max: 10 },
} as const;

// Control characters (tabs, newlines, null bytes...) never belong in a name.
const CONTROL = /[\u0000-\u001f\u007f]/g;

/** Removes control characters and trims surrounding whitespace, the way the database expects text. */
export function cleanText(raw: string): string {
  return raw.replace(CONTROL, '').trim();
}

/** Length in characters, counted like Postgres `char_length` (an emoji is 1). */
export function charCount(text: string): number {
  return [...text].length;
}

/** Cleans text and cuts it to `max` characters, for names we didn't type ourselves (Apple, Google). */
export function clampText(raw: string, max: number): string {
  return [...cleanText(raw)].slice(0, max).join('').trim();
}
