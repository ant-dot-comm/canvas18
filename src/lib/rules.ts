/**
 * Data rules shared by the app and the database.
 *
 * The database enforces the same limits with check constraints in
 * supabase/migrations/20261222000000_data_guardrails.sql. The app checks first so people get a
 * friendly message; the database is the real guard. `rules-match-db.test.ts` fails if the two drift.
 */

/** Text limits, counted after trimming. `min: 0` means the field may be left empty. */
export const TEXT_LIMITS = {
  nickname: { min: 2, max: 30 },
  realName: { min: 0, max: 80 },
  playerName: { min: 1, max: 80 },
  groupName: { min: 1, max: 60 },
  groupDescription: { min: 0, max: 280 },
  eventName: { min: 1, max: 80 },
  teamName: { min: 0, max: 30 },
  renditionStyle: { min: 1, max: 40 },
} as const;

/** Per-hole score limits. Putts can never be more than strokes. */
export const SCORE_LIMITS = {
  strokes: { min: 1, max: 15 },
  putts: { min: 0, max: 10 },
} as const;

/** Round and duel formats the database accepts. */
export const ROUND_FORMATS = ['stroke', 'stableford', 'match', 'scramble', 'best_ball', 'skins'] as const;
export type RoundFormat = (typeof ROUND_FORMATS)[number];

export type TextField = keyof typeof TEXT_LIMITS;

/**
 * Trims and checks a typed value against its limit.
 * Returns a short message for the person, or null when the value is fine.
 */
export function textProblem(field: TextField, raw: string, label: string): string | null {
  const { min, max } = TEXT_LIMITS[field];
  const value = raw.trim();
  if (value.length < min) {
    return min === 1 ? `${label} can\u2019t be blank.` : `${label} needs at least ${min} characters.`;
  }
  if (value.length > max) return `Keep ${label.toLowerCase()} to ${max} characters or fewer.`;
  return null;
}

/** Checks one hole's score. Returns a message, or null when the score is valid. */
export function scoreProblem(strokes: number, putts?: number | null): string | null {
  const s = SCORE_LIMITS.strokes;
  const p = SCORE_LIMITS.putts;
  if (!Number.isInteger(strokes) || strokes < s.min || strokes > s.max) {
    return `Strokes go from ${s.min} to ${s.max}.`;
  }
  if (putts != null) {
    if (!Number.isInteger(putts) || putts < p.min || putts > p.max)
      return `Putts go from ${p.min} to ${p.max}.`;
    if (putts > strokes) return 'You can\u2019t putt more times than you swing.';
  }
  return null;
}
