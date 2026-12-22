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
- **The database is the real guard.** Anyone signed in can call the API directly with the public key, so every rule the app checks must also be enforced in the database. App checks only exist to give a friendly message first.
  - Value rules (lengths, ranges, allowed values) are check constraints. Their numbers live in `src/lib/rules.ts` too, and `rules-match-db.test.ts` fails if the two drift. A new limit goes in both places in the same PR.
  - Column permissions: `anon` and `authenticated` have no blanket insert or update. Each table grants only the columns people should write. A new table or column is locked until a migration grants it.
  - Policies need a `with check`, not only `using`, so an edit can't move a row somewhere the person couldn't create it.
  - Anything that links accounts, sets owners, picks winners or settles results goes through a `security definer` function that checks permissions itself, never a direct table write.
  - Scores are written with insert and update on `strokes`, `putts` and `gir` only. A score's round, player and hole never change, so don't use a full-row upsert. Use insert, or an update of those columns.
- Attack-test new policies before merging: sign in as a test user who shouldn't have access and try the write.
- `supabase/seed.sql` must keep working on a fresh database. Never run it against production.
- Generated types (`supabase gen types`) live in `src/lib/supabase/` and are regenerated with every migration.

## Testing data code

- Test hooks with `renderHookWithProviders` from `src/test/utils.tsx`, and mock the feature's `api.ts` with `jest.mock`. Check loading, success and error states.
- Don't hit a real Supabase project from unit tests.
