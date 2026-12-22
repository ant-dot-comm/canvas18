# Components

## Dumb by default

A component in `ui/` or `features/<area>/components`:

- **Takes props, reports events.** Data comes in as props; user actions go out as callbacks (`onPress`, `onChange`, `onSubmit`).
- **Doesn't fetch, save, navigate or read global state.** That's the job of hooks and screens.
- **Holds only UI state it owns:** open/closed, focused, pressed. Never server data.
- **Styles only from tokens.** No hex values, no magic numbers. If a token is missing, add it to `ui/tokens` first.

Screens are where things get wired: a screen calls feature hooks and passes their results into dumb components.

```tsx
// features/profile/screens/profile-screen.tsx
export function ProfileScreen() {
  const profile = useProfile();
  const save = useSaveNickname();
  return <NicknameCard nickname={profile.data?.nickname} saving={save.isPending} onSave={save.mutate} />;
}
```

## Building on each other

Build bottom-up, and reuse before adding:

1. **Tokens:** `color.ink`, `space.md`, `radius.brush`.
2. **Primitives:** `Text`, `Box`, `Stack`, `Pressable`, `Surface`.
3. **Components:** `Button` = `Pressable` + `Text` + tokens. `TextField` = `Box` + `Text` + input.
4. **Patterns:** `SignInOptions` = a `Stack` of `Button`s.

Before writing a new component, check `ui/` and the gallery for one that does the job with a new variant.

## Props conventions

- Variants are props, not new components: `variant="primary" | "secondary"`, `size="sm" | "md"`, `tone="default" | "danger"`.
- Booleans read as states: `disabled`, `busy`, `selected`. Not `isDisabled`.
- Callbacks start with `on`. Render props and children over config objects.
- Spread remaining props to the root element so callers can pass `testID`, `accessibilityHint` and style overrides.
- Every prop has a type, and non-obvious ones have a one-line `/** doc */`.

## Component checklist

A `ui/` component is done when it has:

- [ ] Typed, documented props, with variants as props
- [ ] Only token-based styles; no light/dark branching (the app has one dark look)
- [ ] Accessibility: role, label, state (disabled, busy, selected), touch target of at least 44pt
- [ ] Pressed, disabled and loading states where they apply
- [ ] An entry in the component gallery showing every variant
- [ ] A test for behaviour (presses, disabled, states), not snapshots
- [ ] An `impeccable` critique pass, plus `code-review` before commit
