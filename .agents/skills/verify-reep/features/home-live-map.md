# Home live location map

The home screen shows a dark real map behind its content and updates the user's position while the home screen is visible.

## Sub-features

- `home-map-background` shows the dark map behind the home content.
- `home-location-permission` handles location permission without blocking the home screen.
- `home-location-live` updates the position marker and accuracy area.
- `home-location-lifecycle` stops the home location stream when another page or the background is active.

## How to get to it (user POV)

- Open Reep and stay on the home screen.
- Grant location permission when the map requests it.
- Move to a location with a known GPS fix.
- Open history, a run detail, or start a run, then return to the home screen.

## Driving it with reep-verify

Preconditions:

- `reep-verify launch` printed `ready`.
- `reep-verify doctor` printed `ok`.
- The emulator has location enabled.

- **Open the home screen.** The dark map appears behind the home content.
- **Handle permission.** Grant location permission. The location overlay disappears and the position marker appears after a GPS fix.
- **Check live updates.** Move the emulator location. The marker moves without restarting the home screen.
- **Check navigation lifecycle.** Open history and return. The home map remains usable and does not keep a second visible location stream running.
- **Check background lifecycle.** Background and resume the app. The map can recover its position without a crash.

## Gotchas

- A location fix is required before the marker appears; a dark map alone is not a successful live-position proof.
- The map uses GCJ-02 coordinates and converts GPS WGS-84 coordinates before rendering.
- Do not verify a physical device unless `REEP_ALLOW_PHYSICAL=1` is set.
