---
id: 6
group: "app"
dependencies: [3, 5]
status: "completed"
created: 2026-12-03
skills:
  - swiftui
complexity_score: 6
complexity_notes: "Log Again, copy/paste and the confirmation all live in LogView and share its state; the Mac menu commands are split out (task 7)."
---
# Log Again, Copy Meal and Paste in the Log

## Objective
Add Log Again Today to entries, Log Meal Again Today and Copy Meal to meal headers, a Paste Meal toolbar button backed by an in-app clipboard, the Log Again confirmation with Show Today, and entry selection on the Mac.

## Skills Required
SwiftUI lists, menus, overlays and accessibility.

## Acceptance Criteria
- [x] Entry context menu: Log Again Today on every day. Meal header menu: Log Meal Again Today only for meals not on today, and Copy Meal.
- [x] Paste Meal toolbar button, enabled only when the clipboard holds a meal that still exists; pastes onto the shown day.
- [x] `MealClipboard` is app-wide, in memory, shared by every window, and never touches the system pasteboard.
- [x] From a day other than today, Log Again shows a self-dismissing confirmation ("Added to today's Breakfast") with Show Today, announced to VoiceOver. No confirmation on today.
- [x] On macOS, entry rows are selectable (meal headers are not); the list context menu and double-click act on the selection.
- [x] Each action is one `modelContext.edit(undoManager:)` call with an undo action name.
- [x] CI compiles the app on iOS and macOS, and LoggingFlowTests still passes.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftUI; HealthStore helpers from task 3.

## Input Dependencies
Tasks 3 and 5.

## Output Artifacts
Updated `LogView`; `MealClipboard`; identifiers `meal-actions-<Type>`, `log-paste-meal`, `log-again-confirmation`, `log-again-show-today` for task 8. Selection and actions exposed for task 7.

## Implementation Notes
<details>

- Keep the single `.sheet` on LogView (nested sheets don't present on macOS).
- Keep `entry-row-<name>` on the row; LoggingFlowTests uses it.
</details>
