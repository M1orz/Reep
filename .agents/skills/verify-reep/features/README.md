# Reep verification map

This directory is the maintained source for verifying Reep's user-facing behavior. Read the index before driving the app, then use the matching feature file as the recipe.

## Baseline preconditions

- Use a dedicated Android emulator with `com.reep.reep` installable by Flutter.
- Set `REEP_DEVICE` to that emulator serial.
- Set `REEP_EVIDENCE` to a new directory under `build/verify-reep/`.
- Run `.agents/skills/verify-reep/bin/reep-verify launch`.
- Require the `ready` line from `launch`.
- Run `.agents/skills/verify-reep/bin/reep-verify doctor`.
- Start every recipe from the fresh home screen created by `launch`.
- Never drive an app instance that this verification run did not start.

## Driving conventions

- Use the visible UI text as the selector.
- Use `reep-verify tap` for exact text and `reep-verify tap-contains` for list rows with extra summary text.
- Use `reep-verify wait` after navigation or a state change.
- Use `reep-verify screenshot`, `reep-verify hierarchy`, and `reep-verify logcat` for evidence.
- Treat commands as literal. Keep quoted Chinese UI text unchanged.
- Do not use coordinates or internal state setters.

## Proof and skip reporting

- Capture the user action and the resulting state, not only the final screen.
- Capture a screenshot and UI hierarchy for each important state.
- Confirm saved data by reopening it through the normal navigation path.
- Use logcat only to explain a failure or a background error.
- Report an unreachable path with the attempted command and the unmet precondition.
- Do not report a skipped entry point as verified through a different path.

## Feature entry contract

Each feature file starts with an H1 title and one paragraph describing the user-visible behavior. It then uses exactly four H2 sections in this order.

1. `Sub-features` lists short IDs with one line for each behavior.
2. `How to get to it (user POV)` lists every user entry point.
3. `Driving it with reep-verify` starts with `Preconditions:` and uses labeled bullets that pair each user action with an exact command and observable result.
4. `Gotchas` lists traps that can waste or invalidate a verification run.

Keep implementation details out of the map. Name only user paths, stable handles, required state, commands, and observable proof.

## Features

- [Start a free run](./start-free-run.md) covers mode selection, the running screen, pause, resume, and finish.
- [Home live location map](./home-live-map.md) covers the dark home map, live position, permission, and lifecycle.
- [Create a custom workout](./custom-workout.md) covers creating a plan, adding a module, saving it, and reopening it.
- [Export and import workout plans](./plan-transfer.md) covers sharing a plan file and importing it through the system file picker.
- [Review history and a run](./history-detail.md) covers opening history, opening a run detail, and deleting a record.
