# Review history and a run

A user can open saved runs, inspect one run's distance, duration, pace, and track, then delete it from history.

## Sub-features

- `history-open` opens history from the home screen.
- `history-total` shows the accumulated distance.
- `history-detail` opens one saved run.
- `history-back` returns from detail to history.
- `history-delete` removes a run with a swipe.

## How to get to it (user POV)

- On the home screen, choose the history icon or the `全部` link.
- Choose a run row to open its detail.
- Choose the back control to return to history.
- Swipe a run row from right to left to delete it.

## Driving it with reep-verify

Preconditions:

- `reep-verify launch` printed `ready`.
- `reep-verify doctor` printed `ok`.
- The app has at least four saved runs with at least 10 meters of distance each.
- The home screen shows `REEP` and the `全部` link is visible.

- **Open history.** Choose **全部** on the home screen. Run `.agents/skills/verify-reep/bin/reep-verify tap "全部"`. The history page appears with `历史记录`.
- **Confirm the list.** Run `.agents/skills/verify-reep/bin/reep-verify wait "历史记录"` and `.agents/skills/verify-reep/bin/reep-verify screenshot "history/list.png"`. The screen shows `历史记录` and the saved run row.
- **Open a run.** Choose the newest saved run row. Run `.agents/skills/verify-reep/bin/reep-verify tap-contains "km" --first`. The detail screen shows the run date, distance, `用时`, `平均配速`, and a track map.
- **Capture detail proof.** Run `.agents/skills/verify-reep/bin/reep-verify screenshot "history/detail.png"` and `.agents/skills/verify-reep/bin/reep-verify hierarchy "history/detail.xml"`.
- **Return to history.** Choose the back control. Run `.agents/skills/verify-reep/bin/reep-verify tap-contains "历史"`. The history list reappears. If the back icon has no accessible text, report the missing handle instead of tapping coordinates.
- **Delete the run.** Swipe the first run row from right to left. Run `.agents/skills/verify-reep/bin/reep-verify swipe-contains "km" --first`. The row is dismissed and the list reloads.
- **Confirm deletion.** Run `.agents/skills/verify-reep/bin/reep-verify wait "暂无记录"` when no runs remain, then `.agents/skills/verify-reep/bin/reep-verify screenshot "history/empty.png"`.

## Gotchas

- The home history icon has no visible text. This recipe uses the `全部` link and requires four saved runs.
- `swipe-contains "km" --first` targets the newest row because history is sorted newest first.
- This feature requires four saved runs. A fresh `launch` has no records, so seed them through the real running flow first.
- The detail screen needs at least two track points to draw a map. Short or GPS-denied runs show the map fallback text instead.
- Deletion uses a right-to-left swipe. Confirm the row disappears before claiming deletion.
