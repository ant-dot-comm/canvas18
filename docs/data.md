# Data: Supabase and TanStack Query

## Shape of a feature's data code

```
features/rounds/
  api.ts          getRound(id), saveScore(input): typed Supabase calls, throw on error
  hooks/
    use-round.ts        useQuery({ queryKey: roundKeys.detail(id), queryFn: () => getRound(id) })
    use-save-score.ts   useMutation({ mutationFn: saveScore, onSuccess: invalidate round })
  keys.ts         roundKeys = { all: ['rounds'], detail: (id) => ['rounds', id] }
```

- **`api.ts`** is the only place that calls `supabase`. Functions are small, typed with the generated database types, and throw on error so TanStack Query sees the failure.
- **Hooks** wrap `api.ts` in `useQuery` and `useMutation`. Screens use hooks; components never do.
- **Query keys** come from a `keys.ts` per feature, never inline arrays, so invalidation stays correct.
- **After a mutation**, invalidate the keys it affects (or update the cache when the UI must change instantly, like entering a score).
- The query cache is cleared on sign-out (in `src/lib/auth.tsx`), so one account never sees another's cached data.
- The query client lives in `src/lib/query`. Data stays fresh for 30 seconds, and stale queries refetch when the app returns to the foreground.

## Auth

Session state lives in `src/lib/auth.tsx` (`AuthProvider`, `useAuth`). Sign-in methods: Apple, Google and an email code. No passwords.

## Supabase rules

- Every schema change is a new migration in `supabase/migrations/`; never edit an applied one.
- Every table has row-level security. A PR that adds a table adds its policies too.
- **The database enforces every rule the app checks.** Anyone signed in can call the API directly with their own login, so app checks are for friendly messages; the database is the real rule. That means:
  - Limits on typed text and numbers live in `src/lib/helpers/text-rules.ts` (`LIMITS`) and in a check constraint with the same values. Change both in the same PR.
  - Players can write only the columns the app writes. A new table starts with no write access for `authenticated` and none at all for `anon`; its migration grants the columns (`grant insert (a, b) on t to authenticated`). Ids, timestamps, creators, results and badges come from defaults, triggers or server functions.
  - Anything with logic (finishing a round, settling a duel or event, transferring a group) is a `security definer` function that checks the caller, never a direct table write.
- Every policy or limit gets a test in `supabase/tests/` that tries the request a player might send around the app.
- `supabase/seed.sql` must keep working on a fresh database. Never run it against production.
- Generated types (`supabase gen types`) live in `src/lib/supabase/` and are regenerated with every migration.

## Testing data code

- Test hooks with `renderHookWithProviders` from `src/test/utils.tsx`, and mock the feature's `api.ts` with `jest.mock`. Check loading, success and error states.
- Don't hit a real Supabase project from unit tests.
- Database tests (`npm run test:db`) run every migration and the seed in PGlite, a real Postgres inside Node, then send requests as a signed-in or signed-out player with `as(db, userId, sql)` from `supabase/tests/harness.ts`. `rules.test.ts` checks the app and the database agree on every limit; `security.test.ts` checks requests that skip the app are refused.
