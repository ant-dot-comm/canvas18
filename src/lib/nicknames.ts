// Nicknames blend art and golf. Players can pick a ready-made one, shuffle for a
// random combination, or type their own.

import { charCount, cleanText, LIMITS } from '@/lib/helpers/text-rules';

/** Ready-made nicknames for the pick list. */
export const NICKNAME_PICKS = [
  'Fairway Frida',
  'Lefty Picasso',
  'Van Golf',
  'Bunker Banksy',
  'Salvador Dolly',
  'Monet Shot',
  'Claude Mulligan',
  'Rembrandt Rough',
  'Pollock Putter',
  'Matisse the Mallet',
  'Georgia O\u2019Greens',
  'Wedge Warhol',
] as const;

const FIRST = [
  'Abstract',
  'Brushy',
  'Canvas',
  'Chalky',
  'Cubist',
  'Dabbing',
  'Easel',
  'Fresco',
  'Gallery',
  'Gilded',
  'Impasto',
  'Inky',
  'Pastel',
  'Sketchy',
  'Splashy',
  'Watercolor',
] as const;

const SECOND = [
  'Birdie',
  'Bogey',
  'Chipper',
  'Divot',
  'Draw',
  'Eagle',
  'Fade',
  'Flagstick',
  'Gimme',
  'Mulligan',
  'Putter',
  'Sandbagger',
  'Shank',
  'Slice',
  'Tee Box',
  'Wedge',
] as const;

function pick<T>(list: readonly T[]): T {
  return list[Math.floor(Math.random() * list.length)];
}

/** A random art-and-golf nickname, such as "Impasto Mulligan". */
export function randomNickname(): string {
  return `${pick(FIRST)} ${pick(SECOND)}`;
}

/** Cleans a typed nickname and checks it. Returns an error message, or null when it's fine. */
export function nicknameProblem(raw: string): string | null {
  const length = charCount(cleanText(raw));
  if (length < LIMITS.nickname.min) return `Nicknames need at least ${LIMITS.nickname.min} characters.`;
  if (length > LIMITS.nickname.max) return `Keep it to ${LIMITS.nickname.max} characters or fewer.`;
  return null;
}

/** Checks a typed real name (it may be empty). Returns an error message, or null when it's fine. */
export function realNameProblem(raw: string): string | null {
  if (charCount(cleanText(raw)) > LIMITS.realName.max) {
    return `Keep your name to ${LIMITS.realName.max} characters or fewer.`;
  }
  return null;
}
