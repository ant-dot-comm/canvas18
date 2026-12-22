# Design system

Canvas18 looks painted: paper grain, hand-drawn marks, palette-knife fairways. "Paint first, chrome never." The design system is how that look stays consistent from the first button to the last screen.

## Source of truth

- **Figma** holds the Brand, Foundations, Components, Wireframes and Flows pages. It's where design is explored and agreed.
- **Code (`src/ui/tokens`)** is the source of truth for values the app uses. Token names match the Figma variables exactly, so a designer and a developer say the same word for the same thing.
- When they disagree, fix Figma or the code in the same PR, and note it in `CHANGELOG.md`.

## Tokens

Tokens are plain TypeScript objects, grouped by kind, with light and dark values where they differ:

| Group     | Examples                                                | Notes                                                                                                                           |
| --------- | ------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------- |
| `color`   | `paper`, `ink`, `fairway`, `sky`, `sand`, `flag`, `sun` | Named for what they are in the painting, not "primary/secondary". Semantic aliases (`text`, `surface`, `accent`) point at them. |
| `type`    | `display`, `title`, `body`, `label`, `score`            | Family, size, line height and weight together.                                                                                  |
| `space`   | `xs`…`xl`                                               | 4pt base.                                                                                                                       |
| `radius`  | `soft`, `brush`, `pill`                                 |                                                                                                                                 |
| `motion`  | `quick`, `settle`                                       | Durations and easing; respect Reduce Motion.                                                                                    |
| `texture` | `paperGrain`, `brushEdge`                               | Image or SVG assets used by `Surface` and painted components.                                                                   |

## The gallery

`/dev/gallery` is a development-only route that renders every `ui/` component in every variant, in light and dark. It's how components get reviewed in the simulator and on a phone, and it's the page `impeccable` critiques. It's not included in store builds.

## Working with `impeccable`

- **Before building:** shape the component or screen (hierarchy, states, copy) against the painted direction.
- **After building:** critique in the gallery, then polish. Record any rule it produces here so it applies everywhere.

## Status

Tokens, primitives and the gallery are not built yet; `src/constants/theme.ts` holds the starter values from the Expo template. Building them is step 4 of the foundations plan.
