---
id: 7
group: "app"
dependencies: [5, 6]
status: "completed"
created: 2026-12-03
skills:
  - swiftui
complexity_score: 5
---
# Mac menu commands for quick logging

## Objective
Expose Copy and Paste of meals, Log Again Today, Log Meal Again Today and Favourite through the menu bar with keyboard shortcuts, acting on the focused window.

## Skills Required
SwiftUI `Commands` and focused values.

## Acceptance Criteria
- [x] ⌘C / ⌘V copy the meal containing the Log selection and paste onto the focused Log's day, only while the Log list has focus; text fields keep normal copy and paste.
- [x] A Food menu with Log Again Today (⌘D), Log Meal Again Today (⇧⌘D) and Add to / Remove from Favourites (⇧⌘L), disabled when they don't apply (no selection, meal on today, selection spanning meals).
- [x] Commands reach the focused window through focused values; two windows paste onto their own day.
- [x] Undo names each action.
- [x] CI compiles the app on macOS and iOS.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftUI `Commands`, `@FocusedValue`, `focusedSceneValue` and view-scoped `focusedValue`.

## Input Dependencies
Tasks 5 and 6.

## Output Artifacts
`HealthTracker/Log/QuickLogCommands.swift`, registered in `HealthTrackerApp`.

## Implementation Notes
<details>

- If SwiftUI's copy and paste hooks can't target the in-app clipboard, use explicit Edit-menu items with ⌘C/⌘V that are enabled only through a view-scoped focused value on the Log list, and record the deviation in the plan.
</details>
