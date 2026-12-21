# 0002: TanStack Query for server data

**Date:** 2026-12-21 · **Status:** accepted

**Context.** Without a data layer, every screen hand-writes `useState` + `useEffect` loading, error and refresh logic, and components drift into fetching data themselves.

**Decision.** Use TanStack Query (`@tanstack/react-query`) for everything that comes from Supabase. Supabase calls live in `features/<area>/api.ts`; hooks wrap them in `useQuery` and `useMutation`; screens pass results into dumb components.

**Consequences.** Caching, loading and error states, refetch on foreground and cache updates after saves come for free and work the same everywhere. Hooks are tested with a fresh query client and a mocked `api.ts`.
