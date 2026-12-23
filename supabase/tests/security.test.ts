/**
 * Requests someone might send straight to the API, skipping the app. Each one
 * must be refused (an error) or must quietly change nothing (zero rows).
 */
import { as, COURSES, createDb, type Db, GROUPS, USERS } from './harness';

let db: Db;
const player: Record<string, string> = {};

beforeAll(async () => {
  db = await createDb();
  const { rows } = await db.query<{ user_id: string; id: string }>(
    'select user_id, id from players where user_id is not null',
  );
  for (const row of rows) player[row.user_id] = row.id;
}, 60_000);

afterAll(() => db.close());

const DENIED = /permission denied|row-level security|violates/;
/** Refused because the column (or table) isn't granted at all. */
const NOT_GRANTED = /permission denied/;

async function one(sql: string, params: unknown[] = []) {
  return (await db.query<Record<string, unknown>>(sql, params)).rows[0];
}

describe('profiles', () => {
  it('lets a player edit their own names', async () => {
    const rows = await as(
      db,
      USERS.sam,
      `update profiles set nickname = 'Sam Sienna' where id = '${USERS.sam}' returning id`,
    );
    expect(rows).toHaveLength(1);
  });

  it.each(['id', 'created_at', 'updated_at'])('refuses writes to %s', async (column) => {
    await expect(
      as(db, USERS.sam, `update profiles set ${column} = ${column} where id = '${USERS.sam}'`),
    ).rejects.toThrow(NOT_GRANTED);
  });

  it("changes nothing on someone else's profile", async () => {
    const rows = await as(
      db,
      USERS.sam,
      `update profiles set nickname = 'Hacked' where id = '${USERS.bea}' returning id`,
    );
    expect(rows).toHaveLength(0);
  });

  it('refuses creating or deleting profiles', async () => {
    await expect(as(db, USERS.sam, `insert into profiles (id) values (gen_random_uuid())`)).rejects.toThrow(
      NOT_GRANTED,
    );
    await expect(as(db, USERS.sam, `delete from profiles where id = '${USERS.sam}'`)).rejects.toThrow(
      NOT_GRANTED,
    );
  });
});

describe('players', () => {
  it('refuses a guest linked to an account, or marked former', async () => {
    await expect(
      as(
        db,
        USERS.gus,
        `insert into players (name, group_id, user_id) values ('Fake', '${GROUPS.saturdayCrew}', '${USERS.sam}')`,
      ),
    ).rejects.toThrow(NOT_GRANTED);
    await expect(
      as(db, USERS.gus, `update players set is_former = true where group_id = '${GROUPS.saturdayCrew}'`),
    ).rejects.toThrow(NOT_GRANTED);
  });

  it('records who added a guest from the session', async () => {
    const [row] = await as<{ created_by: string }>(
      db,
      USERS.gus,
      `insert into players (name, group_id) values ('Cousin Vinny', '${GROUPS.saturdayCrew}') returning created_by`,
    );
    expect(row.created_by).toBe(USERS.gus);
  });

  it("changes nothing when renaming another account's player", async () => {
    const rows = await as(
      db,
      USERS.gus,
      `update players set name = 'Hacked' where id = '${player[USERS.bea]}' returning id`,
    );
    expect(rows).toHaveLength(0);
  });
});

describe('group roles', () => {
  // Tia is an admin of the Myrtle Beach group; Bea owns it.
  it('refuses an admin making themselves owner', async () => {
    await expect(
      as(
        db,
        USERS.tia,
        `update group_members set role = 'owner' where group_id = '${GROUPS.myrtleBeach}' and player_id = '${player[USERS.tia]}'`,
      ),
    ).rejects.toThrow(DENIED);
  });

  it('changes nothing when an admin demotes or removes the owner', async () => {
    const demoted = await as(
      db,
      USERS.tia,
      `update group_members set role = 'member' where group_id = '${GROUPS.myrtleBeach}' and player_id = '${player[USERS.bea]}' returning 1`,
    );
    const removed = await as(
      db,
      USERS.tia,
      `delete from group_members where group_id = '${GROUPS.myrtleBeach}' and player_id = '${player[USERS.bea]}' returning 1`,
    );
    expect(demoted).toHaveLength(0);
    expect(removed).toHaveLength(0);
  });

  it('refuses adding someone as owner', async () => {
    await expect(
      as(
        db,
        USERS.tia,
        `insert into group_members (group_id, player_id, role) values ('${GROUPS.myrtleBeach}', '${player[USERS.sam]}', 'owner')`,
      ),
    ).rejects.toThrow(DENIED);
  });
});

describe('rounds and scores', () => {
  it("refuses tagging a round to a group you're not in", async () => {
    await expect(
      as(
        db,
        USERS.sam,
        `insert into rounds (course_id, group_id) values ('${COURSES.missionPines}', '${GROUPS.saturdayCrew}')`,
      ),
    ).rejects.toThrow(DENIED);
    await expect(
      as(
        db,
        USERS.sam,
        `update rounds set group_id = '${GROUPS.saturdayCrew}' where scorer_id = '${USERS.sam}'`,
      ),
    ).rejects.toThrow(DENIED);
  });

  it.each([
    ['scorer_id', `'${USERS.bea}'`],
    ['course_id', `'${COURSES.canyonNine}'`],
    ['share_slug', `'chosen'`],
  ])('refuses changing %s', async (column, value) => {
    await expect(
      as(db, USERS.sam, `update rounds set ${column} = ${value} where scorer_id = '${USERS.sam}'`),
    ).rejects.toThrow(NOT_GRANTED);
  });

  it('only takes scores for players in the round, on holes the round plays', async () => {
    // Sam starts a front-nine round at a nine-hole course, playing alone. It is
    // dated tomorrow so it's easy to find among his seeded rounds.
    const round = `(select id from rounds where scorer_id = auth.uid() and played_on = current_date + 1)`;
    const setup = `
      insert into rounds (course_id, holes, played_on) values ('${COURSES.canyonNine}', 'front9', current_date + 1);
      insert into round_players (round_id, player_id) values (${round}, '${player[USERS.sam]}');`;
    const score = (who: string, hole: number) =>
      `${setup} insert into hole_scores (round_id, player_id, hole, strokes) values (${round}, '${who}', ${hole}, 4) returning hole`;

    await expect(as(db, USERS.sam, score(player[USERS.sam], 5))).resolves.toHaveLength(1);
    await expect(as(db, USERS.sam, score(player[USERS.sam], 10))).rejects.toThrow(DENIED);
    await expect(as(db, USERS.sam, score(player[USERS.bea], 5))).rejects.toThrow(DENIED);
  });

  it("refuses switching a round's layout away from holes that already have scores", async () => {
    // Sam scores hole 5 on a full round, then tries to call it a back nine.
    const round = `(select id from rounds where scorer_id = auth.uid() and played_on = current_date + 2)`;
    const setup = `
      insert into rounds (course_id, holes, played_on) values ('${COURSES.missionPines}', 'full18', current_date + 2);
      insert into round_players (round_id, player_id) values (${round}, '${player[USERS.sam]}');
      insert into hole_scores (round_id, player_id, hole, strokes) values (${round}, '${player[USERS.sam]}', 5, 4);`;

    await expect(
      as(db, USERS.sam, `${setup} update rounds set holes = 'back9' where id = ${round}`),
    ).rejects.toThrow(/outside that layout/);
    await expect(
      as(db, USERS.sam, `${setup} update rounds set holes = 'front9' where id = ${round} returning id`),
    ).resolves.toHaveLength(1);
  });
});

describe('server-only tables', () => {
  it.each([
    [`insert into player_badges (player_id, badge_code) select id, 'ace' from players limit 1`],
    [`insert into badges (code, name, description) values ('fake', 'Fake', 'Fake')`],
    [`insert into courses (name, hole_count, source, source_id) values ('Fake', 18, 'api', 'x')`],
    [`update course_holes set par = 3`],
    [`delete from score_edits`],
    [`update event_results set position = 1`],
  ])('refuses %s', async (sql) => {
    await expect(as(db, USERS.sam, sql)).rejects.toThrow(/permission denied/);
  });
});

describe('duels', () => {
  it('refuses picking a winner or settling by hand', async () => {
    await expect(
      as(
        db,
        USERS.bea,
        `update duels set winner_id = '${player[USERS.bea]}' where challenger_id = '${player[USERS.bea]}'`,
      ),
    ).rejects.toThrow(NOT_GRANTED);
    await expect(
      as(db, USERS.bea, `update duels set status = 'settled' where challenger_id = '${player[USERS.bea]}'`),
    ).rejects.toThrow(DENIED);
  });

  it('refuses challenging yourself', async () => {
    await expect(
      as(
        db,
        USERS.sam,
        `insert into duels (challenger_id, opponent_id) values ('${player[USERS.sam]}', '${player[USERS.sam]}')`,
      ),
    ).rejects.toThrow(DENIED);
  });
});

describe('invites', () => {
  it("refuses an invite to a group you're not in", async () => {
    await expect(
      as(db, USERS.sam, `insert into invites (kind, target_id) values ('group', '${GROUPS.saturdayCrew}')`),
    ).rejects.toThrow(DENIED);
  });

  it('lets a member invite, with the usual expiry', async () => {
    const [row] = await as<{ expires_at: string | null }>(
      db,
      USERS.bea,
      `insert into invites (kind, target_id) values ('group', '${GROUPS.saturdayCrew}') returning expires_at`,
    );
    expect(row.expires_at).not.toBeNull();
  });

  it('refuses a never-expiring invite', async () => {
    await expect(
      as(
        db,
        USERS.bea,
        `insert into invites (kind, target_id, expires_at) values ('group', '${GROUPS.saturdayCrew}', null)`,
      ),
    ).rejects.toThrow(NOT_GRANTED);
  });
});

describe('signed-out visitors', () => {
  it.each(['profiles', 'players', 'rounds', 'hole_scores', 'groups'])('cannot read %s', async (table) => {
    await expect(as(db, null, `select * from ${table}`)).rejects.toThrow(NOT_GRANTED);
  });

  it('cannot write anything', async () => {
    await expect(as(db, null, `insert into invites (kind) values ('app')`)).rejects.toThrow(NOT_GRANTED);
    await expect(as(db, null, `update profiles set nickname = 'x'`)).rejects.toThrow(NOT_GRANTED);
  });

  it('can read the badge catalog and a shared round', async () => {
    await expect(as(db, null, 'select code from badges')).resolves.not.toHaveLength(0);
    const { share_slug } = await one('select share_slug from rounds limit 1');
    const [shared] = await as<{ round: unknown }>(db, null, 'select get_shared_round($1) as round', [
      share_slug,
    ]);
    expect(shared.round).not.toBeNull();
  });
});

describe('new accounts', () => {
  it('cleans and shortens the name from Apple or Google', async () => {
    const long = `  ${'Bartholomew '.repeat(8)}\t`;
    const { id } = await one(`insert into auth.users (raw_user_meta_data) values ($1) returning id`, [
      JSON.stringify({ full_name: long }),
    ]);
    const profile = await one('select real_name from profiles where id = $1', [id]);
    const account = await one('select name from players where user_id = $1', [id]);
    expect(profile.real_name).toBe(String(profile.real_name).trim());
    expect([...String(profile.real_name)].length).toBeLessThanOrEqual(60);
    expect(account.name).toBe(profile.real_name);
  });

  it('falls back to "New player" when no name comes through', async () => {
    const { id } = await one(`insert into auth.users (raw_user_meta_data) values ($1) returning id`, [
      JSON.stringify({ full_name: '   ' }),
    ]);
    expect((await one('select name from players where user_id = $1', [id])).name).toBe('New player');
  });
});

describe('player search', () => {
  it('treats % and _ as letters', async () => {
    await expect(as(db, USERS.sam, `select * from search_players('__')`)).resolves.toHaveLength(0);
    await expect(as(db, USERS.sam, `select * from search_players('%%')`)).resolves.toHaveLength(0);
    await expect(as(db, USERS.sam, `select * from search_players('Gus')`)).resolves.not.toHaveLength(0);
  });
});

describe('finished rounds', () => {
  // Gus scored the Saturday Crew rounds; all seeded rounds are final.
  const crewRound = `(select id from rounds where scorer_id = auth.uid() and group_id = '${GROUPS.saturdayCrew}' order by played_on desc limit 1)`;

  it('refuses reopening or finishing a round by hand', async () => {
    await expect(
      as(db, USERS.gus, `update rounds set status = 'live' where id = ${crewRound}`),
    ).rejects.toThrow(NOT_GRANTED);
    await expect(
      as(db, USERS.gus, `update rounds set finished_at = now() where id = ${crewRound}`),
    ).rejects.toThrow(NOT_GRANTED);
  });

  it('finishes a live round through finish_round, for its scorer only', async () => {
    const start = `insert into rounds (course_id, played_on) values ('${COURSES.missionPines}', current_date + 1);`;
    const live = `(select id from rounds where scorer_id = auth.uid() and played_on = current_date + 1)`;
    const [row] = await as<{ status: string }>(
      db,
      USERS.sam,
      `${start} select finish_round(${live}); select status from rounds where id = ${live}`,
    );
    expect(row.status).toBe('final');
    await expect(
      as(db, USERS.bea, `select finish_round(${crewRound.replace('auth.uid()', `'${USERS.gus}'`)})`),
    ).rejects.toThrow(/only the scorer/);
  });

  it('refuses adding or removing scores once final, and logs every change', async () => {
    await expect(
      as(db, USERS.gus, `delete from hole_scores where round_id = ${crewRound} returning 1`),
    ).resolves.toHaveLength(0);
    await expect(
      as(
        db,
        USERS.gus,
        `insert into hole_scores (round_id, player_id, hole, strokes) values (${crewRound}, '${player[USERS.gus]}', 1, 4)`,
      ),
    ).rejects.toThrow(DENIED);
    const [logged] = await as<{ n: number }>(
      db,
      USERS.gus,
      `update hole_scores set strokes = strokes + 1 where round_id = ${crewRound} and hole = 1;
       select count(*)::int as n from score_edits e join hole_scores s on s.id = e.hole_score_id
       where s.round_id = ${crewRound} and e.edited_by = auth.uid()`,
    );
    expect(logged.n).toBeGreaterThan(0);
  });
});

describe('duel answers', () => {
  // Bea challenged Sam and he accepted. Start a fresh challenge for each case.
  const challenge = () =>
    `insert into duels (challenger_id, opponent_id) values ('${player[USERS.bea]}', '${player[USERS.sam]}');`;
  const fresh = () =>
    `(select id from duels where status = 'pending' and challenger_id = '${player[USERS.bea]}')`;

  it('only the opponent accepts', async () => {
    await expect(
      as(db, USERS.bea, `${challenge()} update duels set status = 'accepted' where id = ${fresh()}`),
    ).rejects.toThrow(DENIED);
  });

  it("refuses setting either player's round by hand", async () => {
    await expect(
      as(
        db,
        USERS.bea,
        `update duels set opponent_round_id = null where challenger_id = '${player[USERS.bea]}'`,
      ),
    ).rejects.toThrow(NOT_GRANTED);
  });

  it('lets the challenger call it off', async () => {
    const rows = await as(
      db,
      USERS.bea,
      `${challenge()} update duels set status = 'canceled' where id = ${fresh()} returning 1`,
    );
    expect(rows).toHaveLength(1);
  });
});

describe('adding people', () => {
  it("refuses an admin adding someone with an account who hasn't joined", async () => {
    // Bea owns the Work League group; Sam isn't in it.
    await expect(
      as(
        db,
        USERS.bea,
        `insert into group_members (group_id, player_id) values ('${GROUPS.workLeague}', '${player[USERS.sam]}')`,
      ),
    ).rejects.toThrow(DENIED);
  });

  it('refuses a scorer adding a stranger to a round', async () => {
    // Sam has never played with Lou.
    await expect(
      as(
        db,
        USERS.sam,
        `insert into rounds (course_id, played_on) values ('${COURSES.missionPines}', current_date + 1);
         insert into round_players (round_id, player_id)
         values ((select id from rounds where scorer_id = auth.uid() and played_on = current_date + 1), '${player[USERS.lou]}')`,
      ),
    ).rejects.toThrow(DENIED);
  });

  it("doesn't reveal who played a round you can't see", async () => {
    const { id } = await one(`select id from rounds where scorer_id = $1 limit 1`, [USERS.gus]);
    const [row] = await as<{ ok: boolean }>(db, USERS.sam, `select is_round_player($1, $2) as ok`, [
      id,
      player[USERS.gus],
    ]);
    expect(row.ok).toBe(false);
  });
});
