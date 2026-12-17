---
id: 2
group: "day-log"
dependencies: [1]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
complexity_score: 7
complexity_notes: "One file (LogView.swift) holds every piece the Today mode touches (selection, inspector, focused values, sheets); splitting would leave a half-wired screen between tasks."
execution_profile: "standard-implementation"
---
# Run the Log's day view in a Today mode

## Objective
Give `LogView` a Today mode used by `TodayView`: fixed day, no day bar, Today's title, Today's summary rows above the meals and Nutrients below, one selection (`LogSelection.summary(TodayRow)`), Today's inspector panes for summary rows, and the empty-meal header fix (A10).

## Skills Required
SwiftUI lists, selection, focused values and inspectors on iOS and macOS.

## Acceptance Criteria
- [ ] The Log mode behaves exactly as before (same modifiers, day bar, tips, focused values, newItem handling).
- [ ] Today shows figures, Calories, today's meals (with the Log's rows, menus, sheets, inspector), then Nutrients; no Meals-type rows, no Weight Goal row.
- [ ] Today publishes no `logDay`; it publishes `logPasteboard`, `logSelectionActions` and favourites as the Log does; summary rows never enable them.
- [ ] Today's empty meals that follow the clock show only the type name, no energy; VoiceOver "Dinner, nothing logged".
- [ ] `scripts/mac-vm/run.sh build` passes warning-free.

## Technical Requirements
`HealthTracker/Log/LogView.swift`, `HealthTracker/Today/TodayView.swift`, `HealthTracker/Sections/SectionView.swift`.

## Input Dependencies
Task 1's section views.

## Output Artifacts
The Today screen.

## Implementation Notes
<details>
- Mode enum `LogView.Mode { case log, today(LoggedDay) }`. `TodayView` wraps `LogView(mode: .today(day), newItem: .constant(nil), inspectorShown:)`.
- DayMealsList gains leading/trailing content (AnyView is fine in a List section) supplied only in Today mode.
- Today summary views live in `Today/` and tag rows `LogSelection.summary(row)`; make `LogSelection` internal.
- Inspector: one `.summary(row)` selected → `TodayInspector`; otherwise existing logic; Today-mode empty hint covers both.
- Keep `TodayTip` on the figures; `LogTip` only on the Log's New Meal button. Today's toolbar has New Meal too.
- Context menu for summary rows: none, except the Mac primary action on `.summary(.goal)` (task 3 wires the action).
- Avoid `Binding(get:set:)` for focused values/inspector bindings (#194).
</details>
