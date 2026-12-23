# Changelog

All notable changes to Canvas18 are recorded here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added

- Project rules for agents and people: a slimmer `AGENTS.md`, `CLAUDE.md`, and guides in `docs/` (architecture, components, design system, data, workflow, decisions).
- Prettier, with ESLint layer rules that stop the design system and helpers from importing app, data or routing code.
- Jest with `jest-expo` and React Native Testing Library, shared test utilities, and the first tests (nickname rules, `Button`).
- TanStack Query client and provider for server data. The cache is cleared on sign-out.
- A tracked `src/types/expo.d.ts` so typechecking works on a fresh clone and in CI.
- `npm run check` (format, lint, typecheck, tests), a pre-commit hook for changed files, a PR template, and CI on pull requests.
- Database lockdown (`supabase/migrations/20261222000000_harden_data.sql`): text and number limits enforced by the database, column permissions so players can only write what the app writes, signed-out visitors can't write anything, and tighter rules for group owners, adding people, round tags, scores, duels, invites and renditions. Rounds are finished with `finish_round()`; once final, scores can be changed (and each change is logged) but not added or removed.
- Shared limits in `src/lib/helpers/text-rules.ts`, used by the app's checks and matched by the database.
- Database tests (`npm run test:db`): every migration and the seed run in an in-memory Postgres, and requests that skip the app are tried and must be refused.
- Putts can never be more than strokes, a round with scores can only switch to a layout that keeps those holes, and invites made under the old open rules are removed.

### Changed

- Formatted the codebase with Prettier. No behaviour changes.
- Names are cleaned before saving: control characters are removed, and names from Apple or Google are cut to fit. Emoji count as one character in nickname limits.
- Player search treats `%` and `_` as plain letters.
- One look: a deep green painted ground with cream paint cards and tab bar that cast shadows, ignoring the phone's light or dark setting (decision 0004). Docs and the PR template no longer ask for light and dark checks.

## Before this changelog

- Expo app with Supabase schema and security rules, sign-in with Apple, Google and an email code, profile setup with a nickname picker, and a profile tab.
- iOS signing set to the Canvas18 Apple Developer team.
