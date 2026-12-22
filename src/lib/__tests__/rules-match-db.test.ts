/// <reference types="node" />
import { readFileSync } from 'fs';
import { join } from 'path';

import { ROUND_FORMATS, SCORE_LIMITS, TEXT_LIMITS } from '@/lib/rules';

/**
 * The database enforces the same rules as the app. These tests read the migrations and fail if a
 * limit in src/lib/rules.ts no longer matches the check constraint that guards it.
 */
const migrations = ['20261220000000_initial_schema.sql', '20261222000000_data_guardrails.sql']
  .map((file) => readFileSync(join(__dirname, '../../../supabase/migrations', file), 'utf8'))
  .join('\n')
  .replace(/\s+/g, ' ');

function expectSql(fragment: string) {
  expect(migrations).toContain(fragment);
}

describe('app rules match the database', () => {
  it.each([
    ['nickname', 'char_length(public.clean_text(nickname)) between'],
    ['playerName', 'char_length(public.clean_text(name)) between'],
    ['groupName', 'char_length(public.clean_text(name)) between'],
    ['eventName', 'char_length(public.clean_text(name)) between'],
    ['renditionStyle', 'char_length(public.clean_text(style)) between'],
  ] as const)('%s length', (field, sql) => {
    const { min, max } = TEXT_LIMITS[field];
    expectSql(`${sql} ${min} and ${max}`);
  });

  it.each([
    ['realName', 'char_length(real_name) <='],
    ['groupDescription', 'char_length(description) <='],
    ['teamName', 'char_length(team) <='],
  ] as const)('%s max length', (field, sql) => {
    expectSql(`${sql} ${TEXT_LIMITS[field].max}`);
  });

  it('score limits', () => {
    expectSql(`strokes between ${SCORE_LIMITS.strokes.min} and ${SCORE_LIMITS.strokes.max}`);
    expectSql(`putts between ${SCORE_LIMITS.putts.min} and ${SCORE_LIMITS.putts.max}`);
    expectSql('putts is null or putts <= strokes');
  });

  it('round formats', () => {
    const list = ROUND_FORMATS.map((f) => `'${f}'`).join(', ');
    expectSql(`format in (${list})`);
    expectSql(`events_format_known check ( format in (${list})`);
    expectSql(`duels_format_known check ( format in (${list})`);
  });
});
