# 0001: Layered architecture with dumb components

**Date:** 2026-12-21 · **Status:** accepted

**Context.** Canvas18 should read like a studio built it for a client: easy to navigate, hard to tangle. The first sprint mixed data calls, navigation and UI in single screen files (sign-in is 216 lines).

**Decision.** Split code into `app` (routes) → `features` (logic and data per product area) → `ui` (design system) → `ui/tokens`, with `lib/helpers` for pure functions. Components are dumb: props in, callbacks out. ESLint blocks the imports that would break the layers.

**Consequences.** More files, but each has one job. Components can be built and reviewed in isolation (gallery, Figma), and data logic can be tested without rendering screens. Existing code moves into the layout in a follow-up PR.
