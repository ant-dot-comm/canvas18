/**
 * The app and the database must agree on every limit. Each case runs the app's
 * check, then sends what the app would send straight to the database as a
 * signed-in player. The two answers must match: if the app allows it, the
 * database saves it; if the app refuses it, so does the database.
 */
import { cleanText, LIMITS } from '@/lib/helpers/text-rules';
import { nicknameProblem, realNameProblem } from '@/lib/nicknames';

import { as, createDb, type Db, GROUPS, USERS } from './harness';

let db: Db;
let gusRound: string;

beforeAll(async () => {
  db = await createDb();
  const { rows } = await db.query<{ id: string }>(
    `select id from rounds where scorer_id = $1 and group_id = $2 order by played_on desc limit 1`,
    [USERS.gus, GROUPS.saturdayCrew],
  );
  gusRound = rows[0].id;
}, 60_000);

afterAll(() => db.close());

/** Resolves true when the database accepts the statement, false when it refuses it. */
async function accepts(userId: string, sql: string, params: unknown[]): Promise<boolean> {
  try {
    await as(db, userId, sql, params);
    return true;
  } catch {
    return false;
  }
}

const x = (n: number) => 'x'.repeat(n);
const tricky = [
  'Lefty Picasso',
  '  Lefty Picasso  ',
  '\tTabby\n',
  '\u00a0Fairway\u00a0',
  '🎨🏌',
  '🎨',
  '   ',
  '',
];

describe('nickname', () => {
  const { min, max } = LIMITS.nickname;
  const cases = [...tricky, x(min - 1), x(min), x(max), x(max + 1), '🎨'.repeat(max), '🎨'.repeat(max + 1)];

  it.each(cases)('app and database agree on %j', async (typed) => {
    // An empty nickname means "not set up yet": the database allows it, and the
    // app never sends it (it sends the player to setup instead).
    const appAllows = nicknameProblem(typed) === null || cleanText(typed) === '';
    const dbAllows = await accepts(USERS.sam, 'update profiles set nickname = $1 where id = $2', [
      cleanText(typed),
      USERS.sam,
    ]);
    expect(dbAllows).toBe(appAllows);
  });

  it('refuses untrimmed text sent around the app', async () => {
    await expect(
      as(db, USERS.sam, 'update profiles set nickname = $1 where id = $2', [' Lefty', USERS.sam]),
    ).rejects.toThrow(/violates check constraint/);
  });
});

describe('real name', () => {
  const { max } = LIMITS.realName;
  const cases = [...tricky, x(max), x(max + 1)];

  it.each(cases)('app and database agree on %j', async (typed) => {
    const appAllows = realNameProblem(typed) === null;
    const dbAllows = await accepts(USERS.sam, 'update profiles set real_name = $1 where id = $2', [
      cleanText(typed),
      USERS.sam,
    ]);
    expect(dbAllows).toBe(appAllows);
  });
});

/** Values at each limit save; one past it, and untrimmed text, do not. */
function limitCases(min: number, max: number) {
  return [
    [x(Math.max(min, 1)), true],
    [x(max), true],
    [x(max + 1), false],
    [` ${x(Math.max(min, 1))}`, false],
    ...(min > 0 ? [['', false] as const] : []),
  ] as const;
}

describe.each([
  [
    'guest player name',
    LIMITS.playerName,
    `insert into players (name, group_id) values ($1, '${GROUPS.saturdayCrew}')`,
  ],
  ['group name', LIMITS.groupName, `select create_group($1)`],
  [
    'event name',
    LIMITS.eventName,
    `insert into events (kind, name, group_id) values ('league', $1, '${GROUPS.saturdayCrew}')`,
  ],
] as const)('%s', (_label, limit, sql) => {
  const min = 'min' in limit ? limit.min : 0;
  it.each(limitCases(min, limit.max))('%j saves: %s', async (value, ok) => {
    expect(await accepts(USERS.gus, sql, [value])).toBe(ok);
  });
});

describe('group description', () => {
  it.each(limitCases(0, LIMITS.groupDescription.max))('%j saves: %s', async (value, ok) => {
    expect(await accepts(USERS.gus, 'select create_group($1, $2)', ['Crew', value])).toBe(ok);
  });
});

describe('team name', () => {
  it.each(limitCases(1, LIMITS.teamName.max))('%j saves: %s', async (value, ok) => {
    expect(
      await accepts(USERS.gus, 'update round_players set team = $1 where round_id = $2', [value, gusRound]),
    ).toBe(ok);
  });
});

describe.each([
  ['strokes', LIMITS.strokes],
  ['putts', LIMITS.putts],
] as const)('%s per hole', (column, { min, max }) => {
  it.each([
    [min, true],
    [max, true],
    [min - 1, false],
    [max + 1, false],
  ])('%d saves: %s', async (value, ok) => {
    expect(
      // Putts are checked with strokes at their maximum, so only the putts limit is in play.
      await accepts(
        USERS.gus,
        column === 'putts'
          ? `update hole_scores set strokes = ${LIMITS.strokes.max}, putts = $1 where round_id = $2`
          : `update hole_scores set ${column} = $1, putts = null where round_id = $2`,
        [value, gusRound],
      ),
    ).toBe(ok);
  });
});

describe('putts and strokes', () => {
  // The app says "You can't putt more times than you swing." The database agrees.
  it('refuses more putts than strokes', async () => {
    const sql = `update hole_scores set strokes = $1, putts = $2 where round_id = $3`;
    expect(await accepts(USERS.gus, sql, [3, 4, gusRound])).toBe(false);
    expect(await accepts(USERS.gus, sql, [4, 4, gusRound])).toBe(true);
  });
});

describe('show real name', () => {
  // The app says "Add your real name to show it." The database agrees.
  it('refuses showing an empty real name', async () => {
    expect(
      await accepts(USERS.sam, `update profiles set name_display = 'real', real_name = '' where id = $1`, [
        USERS.sam,
      ]),
    ).toBe(false);
    expect(
      await accepts(USERS.sam, `update profiles set name_display = 'real', real_name = 'Sam' where id = $1`, [
        USERS.sam,
      ]),
    ).toBe(true);
  });
});

describe('formats', () => {
  it.each([
    ['stroke', true],
    ['x'.repeat(1000), false],
  ])('duel format %j saves: %s', async (format, ok) => {
    const sql = `insert into duels (challenger_id, format) values ((select my_player_id()), $1)`;
    expect(await accepts(USERS.sam, sql, [format])).toBe(ok);
  });
});
