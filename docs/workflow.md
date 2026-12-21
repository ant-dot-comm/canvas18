# Workflow

## The path of a change

1. **Figma first** for anything visual: wireframe, then agree the direction.
2. **Branch** from the current base: `feat/<thing>`, `fix/<thing>`, `chore/<thing>`, `docs/<thing>`.
3. **Shape with `impeccable`** (UI work), then build bottom-up: tokens → primitives → components → feature hooks → screen.
4. **Test** helpers and hooks; add new components to the gallery.
5. **Check:** `npm run check` (format, lint, typecheck, tests).
6. **Review:** run `code-review` on foundation changes. Fix findings or explain in the PR.
7. **Changelog:** add a line under `## [Unreleased]` in `CHANGELOG.md`.
8. **PR:** small and focused, using the template. Screenshots or a recording for anything visual.

## Commits

[Conventional Commits](https://www.conventionalcommits.org): `type(scope): summary`, written in the imperative.

- `feat(scorecard): add hole-by-hole stroke entry`
- `fix(auth): stop the Google button spinning after cancel`
- `chore(deps): update Expo to 58.2`
- Types: `feat`, `fix`, `refactor`, `style`, `test`, `docs`, `chore`, `ci`.

A pre-commit hook formats and lints only the files you changed.

## Definition of done

- `npm run check` passes locally and in CI
- New helpers and hooks have tests; new components are in the gallery
- `code-review` run on foundation changes; `impeccable` pass on UI changes
- `CHANGELOG.md` updated; docs updated if a rule, folder or decision changed
- No `console.log`, no commented-out code, no unused exports

## Versions and releases

- `app.json` `version` follows semantic versioning (`1.0.0`, `1.1.0`, `1.1.1`) and changes only for releases.
- Store build numbers are set by EAS (auto-increment) once EAS builds are set up.
- At release, the `[Unreleased]` section of `CHANGELOG.md` becomes the version's section.

## Decisions

Anything someone might later ask "why did we do it this way?" about gets a short record in `docs/decisions/NNNN-title.md`: context, decision, consequences. Keep them to a screen.
