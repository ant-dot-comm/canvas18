/// <reference types="node" />
/**
 * A throwaway Postgres for testing migrations and security rules, no Docker needed.
 * PGlite runs real Postgres in-process. We add the few pieces of Supabase the
 * migrations rely on (auth.users, auth.uid(), the anon and authenticated roles
 * and their default grants), apply every migration in order, then the seed.
 */
import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

import { PGlite } from '@electric-sql/pglite';
import { pgcrypto } from '@electric-sql/pglite/contrib/pgcrypto';

const ROOT = join(__dirname, '..');

const SUPABASE_STUB = `
  create role anon nologin;
  create role authenticated nologin;
  create role service_role nologin bypassrls;
  grant usage on schema public to anon, authenticated, service_role;
  alter default privileges in schema public grant all on tables to anon, authenticated, service_role;
  alter default privileges in schema public grant all on functions to anon, authenticated, service_role;
  alter default privileges in schema public grant all on sequences to anon, authenticated, service_role;

  create schema auth;
  grant usage on schema auth to anon, authenticated, service_role;
  create table auth.users (
    instance_id uuid, id uuid primary key default gen_random_uuid(), aud text, role text, email text,
    email_confirmed_at timestamptz, raw_app_meta_data jsonb default '{}', raw_user_meta_data jsonb default '{}',
    created_at timestamptz default now(), updated_at timestamptz default now()
  );
  create function auth.uid() returns uuid language sql stable as $$
    select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid
  $$;
  grant execute on function auth.uid() to anon, authenticated, service_role;
`;

export type Db = PGlite;

/** A fresh database with every migration applied, and the seed unless `seed: false`. */
export async function createDb({ seed = true } = {}): Promise<Db> {
  const db = new PGlite({ extensions: { pgcrypto } });
  await db.exec('create extension pgcrypto;');
  await db.exec(SUPABASE_STUB);
  const dir = join(ROOT, 'migrations');
  for (const file of readdirSync(dir)
    .filter((f) => f.endsWith('.sql'))
    .sort()) {
    try {
      await db.exec(readFileSync(join(dir, file), 'utf8'));
    } catch (error) {
      throw new Error(`Migration ${file} failed: ${(error as Error).message}`);
    }
  }
  if (seed) await db.exec(readFileSync(join(ROOT, 'seed.sql'), 'utf8'));
  return db;
}

/**
 * Runs SQL as a signed-in user (or signed out, with `null`), the way a request
 * through the Supabase API would, then rolls everything back so tests stay
 * independent. Resolves with the rows of the last statement, or rejects with
 * the database's error. Without params, `sql` may hold several statements.
 */
export async function as<T = Record<string, unknown>>(
  db: Db,
  userId: string | null,
  sql: string,
  params: unknown[] = [],
): Promise<T[]> {
  let rows: T[] = [];
  const done = Symbol('rollback');
  try {
    await db.transaction(async (tx) => {
      await tx.exec(`set local role ${userId ? 'authenticated' : 'anon'}`);
      await tx.query(`select set_config('request.jwt.claim.sub', $1, true)`, [userId ?? '']);
      if (params.length) {
        rows = (await tx.query<T>(sql, params)).rows;
      } else {
        const results = await tx.exec(sql);
        rows = (results.at(-1)?.rows ?? []) as T[];
      }
      throw done;
    });
  } catch (error) {
    if (error !== done) throw error;
  }
  return rows;
}

/** Seeded test accounts (see supabase/seed.sql). */
export const USERS = {
  sam: '11111111-0000-0000-0000-000000000001',
  bea: '11111111-0000-0000-0000-000000000002',
  gus: '11111111-0000-0000-0000-000000000003',
  lou: '11111111-0000-0000-0000-000000000004',
  tia: '11111111-0000-0000-0000-000000000005',
} as const;

export const GROUPS = {
  saturdayCrew: '33333333-0000-0000-0000-000000000001',
  workLeague: '33333333-0000-0000-0000-000000000002',
  myrtleBeach: '33333333-0000-0000-0000-000000000003',
} as const;

export const COURSES = {
  missionPines: '22222222-0000-0000-0000-000000000001',
  canyonNine: '22222222-0000-0000-0000-000000000002',
} as const;
