# Architecture

Canvas18 is organised in layers. Each layer may import only from the layers below it. ESLint enforces the rules marked "enforced"; the rest are enforced in review.

```
src/
  app/            ROUTES ONLY (Expo Router). Read params, pick a feature screen, render it.
  features/       One folder per product area. Owns logic and data.
    <area>/
      screens/      Wires hooks to components. One screen per route.
      components/   Pieces only this feature uses. Still dumb.
      hooks/        useThing(): TanStack Query hooks and UI state for the feature.
      api.ts        Typed Supabase calls for this feature. Nothing else talks to Supabase.
      index.ts      What other code may import from the feature.
  ui/             THE DESIGN SYSTEM. Knows nothing about golf data, Supabase or routes.
    tokens/         Colour, type, space, radius, motion, elevation, textures.
    primitives/     Box, Stack, Text, Pressable, Icon, Surface (paper).
    components/     Button, TextField, Card, Avatar, Sheet… built from primitives.
    index.ts        The only path features import from: `@/ui`.
  lib/
    supabase/       Client and generated database types.
    query/          TanStack Query client and provider.
    helpers/        Pure functions: scoring maths, formatting, names, dates. Unit-tested.
    hooks/          Generic hooks with no app knowledge (useDebounce, useColorScheme).
  test/           Test utilities (renderWithProviders, stubs). Never imported by app code.
  types/          Shared app types not owned by one feature.
```

## Import rules

| Layer              | May import                                                 | May not import                                                                                                         |
| ------------------ | ---------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------- |
| `app/`             | `features/`, `ui/`, `lib/query`                            | `lib/supabase`, `@supabase/*`, `@tanstack/react-query` (enforced: warning until step 2 of the restructure, then error) |
| `features/<area>/` | `ui/`, `lib/`, its own files, another feature's `index.ts` | another feature's internal files                                                                                       |
| `ui/`              | `ui/tokens`, `lib/helpers`                                 | `features/`, `app/`, data layer, `expo-router` (enforced)                                                              |
| `lib/helpers/`     | other helpers                                              | React, React Native, data layer, routing (enforced)                                                                    |

## Where does new code go?

- **It renders something and could appear in any app?** `ui/components` (or `ui/primitives` if it's a building block).
- **It renders something only one feature needs?** `features/<area>/components`.
- **It fetches, saves or holds feature state?** `features/<area>/hooks` (and `api.ts` for the Supabase call).
- **It's a pure calculation or formatter?** `lib/helpers`, with a test next to it.
- **It's a screen?** `features/<area>/screens/thing-screen.tsx`, plus a thin route file in `app/` that renders it.

## Naming

- Files: `kebab-case.tsx`. Components: `PascalCase`. Hooks: `useCamelCase`. One exported component per file.
- Tests live next to the code in `__tests__/<name>.test.ts(x)`.
- Imports use the `@/` alias (`@/ui`, `@/lib/helpers/score`), never long relative paths across folders.

## Current state

The code from the first sprint (sign-in, setup, profile) still lives in `src/components`, `src/constants`, `src/hooks` and `src/lib`. Moving it into this layout is the next step and is tracked in `CHANGELOG.md`. New code goes straight into the new layout.
