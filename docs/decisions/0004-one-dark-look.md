# 0004: One look, no light or dark mode

**Date:** 2026-12-22 · **Status:** accepted

**Context.** The first brand drafts used a cream "paper" background. Antoni wants Canvas18 to feel like deep green paint with light lettering on top, and doesn't want a light/dark switch.

**Decision.** The app has a single appearance: dark green surfaces, light foreground. It ignores the phone's appearance setting (`userInterfaceStyle: "dark"` in `app.json`, so keyboards and system sheets match). Each color token has one value. `paper` stays as a token for the rare light surface, such as a card or a share image.

**Consequences.** Half the color work and half the gallery and screenshot checks. Contrast is designed once for light-on-dark. The starter theme's light and dark colours in `src/constants/theme.ts` are replaced when the approved Figma tokens land.

**Update 2026-12-22.** Antoni chose cream paint (`paper`) as the main surface for cards and the tab bar, on the deep green ground, and raised pieces cast shadows. This replaces "`paper` stays as a token for the rare light surface". It is still one look with no mode switch.
