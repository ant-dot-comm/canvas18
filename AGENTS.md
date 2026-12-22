# Canvas18

Canvas18 is a playful golf scorecard app for friend groups, tournaments and leagues. Tagline: "Every round is a painting. The course is your canvas, every shot is a stroke."

- **Tone:** fun, not a serious stats tracker. In-app copy uses art and golf double meanings (stroke, rough, draw, fade, gallery, sign your work).
- **Look:** painted. Paper grain, hand-drawn marks, palette-knife fairways. "Paint first, chrome never."
- **Not in scope:** handicaps, slope and rating, manual course entry, 6-hole rounds.

This is an Expo/React Native app (iOS first, Android and web from the same code) on Supabase. Build it like a studio building for a client: one way to do each thing, small reviewed changes, written decisions.

## Read before you work

| Doing this                        | Read                                           |
| --------------------------------- | ---------------------------------------------- |
| Adding or moving any code         | [docs/architecture.md](docs/architecture.md)   |
| Building or changing a component  | [docs/components.md](docs/components.md)       |
| Tokens, theming, the painted look | [docs/design-system.md](docs/design-system.md) |
| Database, auth, data fetching     | [docs/data.md](docs/data.md)                   |
| Branches, commits, PRs, done      | [docs/workflow.md](docs/workflow.md)           |
| Why something is the way it is    | [docs/decisions/](docs/decisions/)             |

## Hard rules

1. **Layers only import downward:** `app` → `features` → `ui` → `ui/tokens`. `lib/helpers` is plain functions. ESLint enforces this; never silence it.
2. **Components are dumb.** Props in, callbacks out. No fetching, no navigation, no global state, no raw colours or sizes. Logic lives in `features/<area>/hooks`.
3. **Server data goes through TanStack Query hooks** built on `features/<area>/api.ts`. No `useEffect` + `useState` fetching in screens.
4. **Required skills:**
   - `impeccable` for every UI change (tokens, components, screens, copy): shape before building, critique and polish after.
   - `code-review` (medium) on every change to foundations: `src/ui`, `src/lib`, shared hooks, data layer, migrations. Fix findings or say in the PR why one doesn't apply.
5. **Definition of done:** `npm run check` passes (format, lint, typecheck, tests), new helpers and hooks have tests, new `ui/` components are in the gallery, `CHANGELOG.md` has an entry, docs are updated if a rule or folder changed.
6. **Supabase:** every schema change is a new file in `supabase/migrations/`; never edit an applied migration. Every table has row-level security. The database enforces every rule the app checks (limits, columns, who may do what), with a test in `supabase/tests/`. Keep `supabase/seed.sql` working on a fresh database.
7. **Git:** work on a branch, never commit to `main`. Ask before pushing `main`.
8. **Ask, don't assume:** a question from the owner gets an answer, not a change. Make changes, commits and pushes only when asked.

## Commands

```bash
npx expo install <package>  # ALWAYS use instead of npm install for app packages: picks SDK-compatible versions
npx expo start              # dev server
npx expo run:ios            # development build in the iOS Simulator (needed for native modules)
npm run check               # format check + lint + typecheck + tests: run before calling anything done
npm run format              # Prettier, whole repo
npm test                    # Jest once (app, then database); npm run test:watch while working
npm run test:db             # database tests only: migrations, seed, security rules
```

## Expo has changed — do not trust your training data

Expo ships breaking changes every SDK release. APIs you remember are likely renamed, moved, or removed. Before writing any code that touches an Expo, EAS, or React Native API:

1. Read the major version of the `expo` package in `package.json`.
2. Fetch the matching versioned docs: `https://docs.expo.dev/versions/v<major>.0.0/`
3. For anything else, fetch https://docs.expo.dev/llms.txt — an index of all Expo docs with corrections to common LLM misconceptions. Follow its links to the specific page you need; never answer from memory.

- **Routing:** Expo Router. Routes live in `src/app/`; every file there is a screen, `_layout.tsx` files define navigators. Import `Link`, `router`, `useLocalSearchParams` from `expo-router`. Docs: https://docs.expo.dev/router/introduction.md
- **Native folders:** `ios/` and `android/` are generated (Continuous Native Generation). Never create or edit them by hand; configure native behaviour in `app.json` and config plugins.
- **Dev builds:** Expo Go only has its bundled native modules. After adding a library with native code, rebuild: `npx expo run:ios` locally, or `eas build --profile development`.
- **EAS:** cloud builds, submits and OTA updates (`npx eas-cli@latest <command>`). Docs: https://docs.expo.dev/eas/index.md
- Prefer recommended Expo modules over third-party libraries. Docs: https://docs.expo.dev/versions/latest/index.md
