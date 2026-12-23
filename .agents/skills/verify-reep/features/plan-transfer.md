# Export and import workout plans

A user can share a saved workout plan as a JSON file and import a plan file from another Reep installation.

## Sub-features

- `workout-export` shares one saved plan from the plan picker.
- `workout-import` selects, validates, previews, and saves a plan file.
- `workout-import-invalid` rejects an invalid file without changing saved plans.

## How to get to it (user POV)

- On the home screen, choose **开始跑步**.
- On the mode screen, choose **自定义训练** and open a saved plan's **更多** menu.
- Choose **导出分享**, then complete or dismiss the system share sheet.
- To import, choose **导入训练计划** on the mode screen.
- Select a `.json` file, review the preview, and choose **导入** or **取消**.

## Driving it with reep-verify

Preconditions:

- `reep-verify launch` printed `ready`.
- `reep-verify doctor` printed `ok`.
- A plan named `verify-intervals` exists, or create it through the custom workout journey first.

- **Open the plan picker.** Choose **开始跑步**, then **自定义训练**. The saved plan appears in the bottom sheet.
- **Open the export menu.** Choose the plan's **更多** control, then **导出分享**. The system share sheet opens.
- **Dismiss the share sheet.** Return to the mode screen without sending a file. The saved plan remains available.
- **Open the import flow.** Choose **导入训练计划**. The system file picker opens.
- **Select a valid file and preview it.** Select a file containing a Reep workout plan. The preview shows the plan name and module summary.
- **Confirm the import.** Choose **导入**. The success message appears and the imported plan appears when reopening **自定义训练**.
- **Capture the imported state.** Run `reep-verify screenshot "workout/imported-plan.png"` and `reep-verify hierarchy "workout/imported-plan.xml"`.
- **Reject invalid input.** Import a file with invalid JSON or an unsupported module. The error message appears and the existing plan list is unchanged.

## Gotchas

- The file picker and share sheet are system UI and cannot be driven by `reep-verify`; complete those steps manually.
- A plan with no local plans still exposes **导入训练计划** on the mode screen.
- Import creates a new local plan and never overwrites an existing id.
- A duplicate-content import asks for confirmation before creating another copy.
