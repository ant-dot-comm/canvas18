# Changelog

All notable changes to Canvas18 are recorded here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added

- Project rules for agents and people: a slimmer `AGENTS.md`, `CLAUDE.md`, and guides in `docs/` (architecture, components, design system, data, workflow, decisions).
- Prettier, with ESLint layer rules that stop the design system and helpers from importing app, data or routing code.
- Jest with `jest-expo` and React Native Testing Library, shared test utilities, and the first tests (nickname rules, `Button`).
- TanStack Query client and provider for server data. The cache is cleared on sign-out.
- A tracked `src/types/expo.d.ts` so typechecking works on a fresh clone and in CI.
- Database guardrails: check constraints matching the app's limits, column-level write permissions, and tighter policies for invites, group roles, round tags, scores, duels and renditions.
- `src/lib/rules.ts`, shared text and score limits, with a test that fails if the app and database rules drift apart.
- `npm run check` (format, lint, typecheck, tests), a pre-commit hook for changed files, a PR template, and CI on pull requests.

### Security

- Closed a gap where anyone could create an invite to any group and use it to join.
- Guests' account links, round share links, duel winners and group owners can no longer be changed by direct API calls.
- Sign-up trims and caps names sent by Apple or Google so a new account always gets valid rows.

### Changed

- Formatted the codebase with Prettier. No behaviour changes.

## Before this changelog

- Expo app with Supabase schema and security rules, sign-in with Apple, Google and an email code, profile setup with a nickname picker, and a profile tab.
- iOS signing set to the Canvas18 Apple Developer team.
