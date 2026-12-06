---
id: 3
group: "log-ui"
dependencies: [1, 2]
status: "completed"
created: 2026-12-06
skills:
  - swiftui
complexity_score: 6
complexity_notes: "Several menus in one view file plus the Mac Edit commands; kept together because they share the clipboard actions."
execution_profile: "standard-implementation"
---
# Log menus, clipboard and Mac Edit commands

## Objective
Replace `MealClipboard` with an app-wide Log clipboard holding the HealthCore value; add Copy, Cut and Paste to both food context menus, Paste to every meal's three-dot menu (empty meals too), dim cut rows, remove the toolbar Paste Meal button, and turn Edit > Copy Meal / Paste Meal into Copy, Cut and Paste for the Log selection (⌘C, ⌘X, ⌘V). Make Today and the Trends inspector refresh when entries move into their day.

## Skills Required
SwiftUI menus, `Commands` and focused values.

## Acceptance Criteria
- [ ] Food context menus (single-row and selection) have Copy, Cut, Paste after Log Again Today; selection Paste only when the chosen entries share a meal.
- [ ] Meal and empty-meal three-dot menus have Paste, disabled with nothing pasteable; `EmptyMealSection`'s comment is updated.
- [ ] Paste is one undoable change named "Paste" or "Move"; cut content clears after a paste; pasting into an empty meal stores it with its first entry.
- [ ] The `log-paste-meal` toolbar button is gone.
- [ ] Mac: Edit menu items before the system's pasteboard group, each with its shortcut only while enabled, withheld while a sheet or inspector field is active; ⌘V disabled with nothing selected.
- [ ] Today and the Trends inspector observe their meals' entries.
- [ ] `scripts/mac-vm/run.sh build` reports no warnings.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/Log/LogView.swift`, `QuickLogCommands.swift`, `EntryForm.swift` (shared saved-meal lookup), `HealthTracker/App/HealthTrackerApp.swift`, `HealthTracker/Today/TodayView.swift`, `HealthTracker/Trends/TrendsInspector.swift`.

## Input Dependencies
Tasks 1 and 2.

## Output Artifacts
The Log UI the UI tests drive.

## Implementation Notes
<details>
Keep `MealPasteboardCommands`' structure and comment (shortcut only while enabled, items before `.pasteboard`). Use stored bindings, never fresh `Binding(get:set:)` for focused values (#194).
</details>
