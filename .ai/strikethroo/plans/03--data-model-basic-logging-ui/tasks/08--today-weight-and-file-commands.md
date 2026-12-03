---
id: 8
group: "app"
dependencies: [5, 6, 7]
status: "completed"
created: 2026-12-03
skills:
  - swiftui
  - swiftdata
complexity_score: 5
---
# Today and Weight screens, and File menu commands

## Objective
Replace the Today and Weight placeholders, and add File > New Meal (⌘N), New Food and New Weight Entry, moving New Window to ⌥⌘N.

## Skills Required
swiftui (Commands), swiftdata.

## Acceptance Criteria
- [x] Today: eaten energy, goal, active energy ("No activity data" when absent), remaining calories ("No goal set" when absent), and nutrient totals in label order with an incomplete-data indicator, all from `DaySummary` and in the chosen units. Remaining has identifier `today-remaining`.
- [x] Weight: entries newest first in the chosen unit; add/edit sheet entering in the displayed unit, stored as kg; delete via swipe/context menu/Delete key. Identifiers `add-weight`, `weight-value`, `weight-save`.
- [x] `NewItemCommands`: replaces the `.newItem` group with New Window (⌥⌘N, `openWindow`), New Meal (⌘N), New Food, New Weight Entry; each opens its form as a sheet in the focused window through a focused value, and is disabled with no focused window.
- [x] The iOS settings gear stays on Today.
- [x] CI builds the app.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/Today/TodayView.swift`, `HealthTracker/Weight/WeightView.swift`, `HealthTracker/Weight/WeightForm.swift`, `HealthTracker/App/NewItemCommands.swift`. `RootView` hosts the sheets driven by a focused `NewItemRequest` binding.

## Input Dependencies
Tasks 05–07.

## Output Artifacts
Completed screens and commands.

## Implementation Notes
<details>
No unit tests (UI). The smoke test checks Today's remaining value.
</details>
