# 0003: In-app component gallery instead of Storybook

**Date:** 2026-12-21 · **Status:** accepted

**Context.** Components need to be reviewed on their own, in every variant, light and dark. Storybook is the usual tool, but on Expo/React Native it's an extra app with its own config that tends to break on SDK upgrades.

**Decision.** Build a development-only `/dev/gallery` route that renders every `ui/` component in every variant. Figma holds the matching design reference.

**Consequences.** No extra tooling; components are reviewed on a real device with real fonts and touch, and the gallery also runs on the web build. If a public Storybook is wanted later (for example for the portfolio case study), it can be added without changing components.
