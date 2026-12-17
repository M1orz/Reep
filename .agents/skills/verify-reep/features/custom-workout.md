# Create a custom workout

A user can create a named workout plan, add a running module, save it, and reopen it from the workout chooser.

## Sub-features

- `workout-open-editor` opens a new plan editor from the mode chooser.
- `workout-add-module` adds a running module to the plan.
- `workout-name` enters a plan name.
- `workout-save` saves the plan and returns to the running flow.
- `workout-reopen` shows the saved plan in the plan picker.

## How to get to it (user POV)

- On the home screen, choose **开始跑步**.
- On the mode screen, choose **自定义训练**.
- In the editor, choose **+ 添加模块**, then **跑**.
- Enter a plan name and choose **保存**.
- Return to **开始跑步**, choose **自定义训练**, and select the saved plan.

## Driving it with reep-verify

Preconditions:

- `reep-verify launch` printed `ready`.
- `reep-verify doctor` printed `ok`.
- The current screen shows `REEP`.
- No workout plan exists because `launch` cleared app data.

- **Open the editor.** Choose **开始跑步**, then **自定义训练**. Run `.agents/skills/verify-reep/bin/reep-verify tap "开始跑步"` and `.agents/skills/verify-reep/bin/reep-verify tap "自定义训练"`. The `新建计划` editor appears.
- **Add a running module.** Choose **+ 添加模块**, then **跑**. Run `.agents/skills/verify-reep/bin/reep-verify tap "+ 添加模块"` and `.agents/skills/verify-reep/bin/reep-verify tap "跑"`. The editor shows one module tile.
- **Name the plan.** Focus the name field and type `verify-intervals`. Run `.agents/skills/verify-reep/bin/reep-verify tap-contains "计划名称"` and `.agents/skills/verify-reep/bin/reep-verify type "verify-intervals"`. The field contains `verify-intervals`.
- **Save the plan.** Choose **保存**. Run `.agents/skills/verify-reep/bin/reep-verify tap "保存"`. The app returns to the running flow and the new plan is selected.
- **Capture the saved flow.** Run `.agents/skills/verify-reep/bin/reep-verify screenshot "workout/saved-plan.png"` and `.agents/skills/verify-reep/bin/reep-verify hierarchy "workout/saved-plan.xml"`. The artifacts show the running screen for the saved plan.
- **Reopen the plan picker.** Return to the home screen, choose **开始跑步**, then **自定义训练**. Run `.agents/skills/verify-reep/bin/reep-verify tap "开始跑步"` and `.agents/skills/verify-reep/bin/reep-verify tap "自定义训练"`. The picker shows `选择训练计划` and `verify-intervals`.
- **Capture persistence.** Run `.agents/skills/verify-reep/bin/reep-verify screenshot "workout/reopened-picker.png"` and `.agents/skills/verify-reep/bin/reep-verify hierarchy "workout/reopened-picker.xml"`.

## Gotchas

- The editor's save button appears only after the plan has at least one module.
- The name field must contain text before **保存** succeeds.
- `type` enters ASCII text. Use an ASCII plan name for verification.
- A newly created plan immediately enters the running flow. Reopen the chooser to prove that it was stored.
