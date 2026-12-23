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

### Changed

- Formatted the codebase with Prettier. No behaviour changes.
- One look: a deep green painted ground with cream paint cards and tab bar that cast shadows, ignoring the phone's light or dark setting (decision 0004). Docs and the PR template no longer ask for light and dark checks.

## Before this changelog

- Expo app with Supabase schema and security rules, sign-in with Apple, Google and an email code, profile setup with a nickname picker, and a profile tab.
- iOS signing set to the Canvas18 Apple Developer team.
