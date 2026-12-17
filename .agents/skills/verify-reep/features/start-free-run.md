# Start a free run

A user can start an unstructured run, watch live distance, time, and pace, pause, resume, and finish.

## Sub-features

- `free-open-mode` opens the mode chooser from the home screen.
- `free-select` starts a free run from the chooser.
- `free-live` shows the running screen with distance, time, and pace.
- `free-pause` changes the running control from pause to resume.
- `free-resume` returns the running control to pause.
- `free-finish` leaves the running screen and returns to the home screen.

## How to get to it (user POV)

- On the home screen, choose **开始跑步**.
- On the mode screen, choose **自由跑**.
- On the running screen, choose **暂停**, then **继续**.
- Choose **结束** to finish.

## Driving it with reep-verify

Preconditions:

- `reep-verify launch` printed `ready`.
- `reep-verify doctor` printed `ok`.
- The current screen shows `REEP`.
- `$REEP_EVIDENCE` is set.

- **Open the mode chooser.** Choose **开始跑步**. Run `.agents/skills/verify-reep/bin/reep-verify tap "开始跑步"`. The screen changes to `选择跑步模式`.
- **Start a free run.** Choose **自由跑**. Run `.agents/skills/verify-reep/bin/reep-verify tap-contains "自由跑"`. The running screen appears with `暂停`, `距离 · 公里`, `时长`, and `配速`.
- **Capture the live state.** Run `.agents/skills/verify-reep/bin/reep-verify screenshot "free-run/live.png"` and `.agents/skills/verify-reep/bin/reep-verify hierarchy "free-run/live.xml"`. The artifacts show the running controls and live labels.
- **Pause the run.** Choose **暂停**. Run `.agents/skills/verify-reep/bin/reep-verify tap "暂停"`. The center control changes to `继续` and `结束` appears.
- **Capture the paused state.** Run `.agents/skills/verify-reep/bin/reep-verify screenshot "free-run/paused.png"`. The screenshot shows `继续` and `结束`.
- **Resume the run.** Choose **继续**. Run `.agents/skills/verify-reep/bin/reep-verify tap "继续"`. The center control changes back to `暂停`.
- **Finish the run.** Pause once more, then choose **结束**. Run `.agents/skills/verify-reep/bin/reep-verify tap "暂停"` followed by `.agents/skills/verify-reep/bin/reep-verify tap "结束"`. The app returns to the home screen with `REEP` and `开始跑步`.
- **Capture the final state.** Run `.agents/skills/verify-reep/bin/reep-verify screenshot "home/after-free-run.png"` and `.agents/skills/verify-reep/bin/reep-verify hierarchy "home/after-free-run.xml"`.

## Gotchas

- The running page starts GPS immediately. If the Android permission sheet appears, choose **WHILE USING THE APP** with `.agents/skills/verify-reep/bin/reep-verify tap "WHILE USING THE APP"` before waiting for `暂停`.
- A run shorter than 10 meters is not saved. Finish proof must not claim a saved history record unless the distance reached 10 meters.
- The map is off by default. Do not make map visibility a precondition for this feature.
- Cleanup clears app data after the proof. Keep the evidence directory outside the app.
