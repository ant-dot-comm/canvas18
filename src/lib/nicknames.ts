// Nicknames blend art and golf. Players can pick a ready-made one, shuffle for a
// random combination, or type their own.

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

/** Trims a typed nickname and checks it. Returns an error message, or null when it's fine. */
export function nicknameProblem(raw: string): string | null {
  const name = raw.trim();
  if (name.length < 2) return 'Nicknames need at least 2 characters.';
  if (name.length > 30) return 'Keep it to 30 characters or fewer.';
  return null;
}
