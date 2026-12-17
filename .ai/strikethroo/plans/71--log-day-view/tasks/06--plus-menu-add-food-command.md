---
id: 6
group: "log-day-view"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swiftui
  - xcuitest
complexity_score: 4
execution_profile: "standard-implementation"
---
# The Log's + menu and File > Add Food to ‹Meal›…

## Objective
Make the Log's toolbar + a menu with "Add Food to ‹Meal›" first and "New Meal…" second (A14), with a matching Mac File menu command.

## Skills Required
SwiftUI toolbar menus and commands, XCUITest.

## Acceptance Criteria
- [ ] The toolbar + is a `Menu` (plus icon, labelled "Add") with "Add Food to ‹Meal›" and "New Meal…"; ‹Meal› is the current hour's type (`MealType.default(forHour:)`), targeting the day's latest saved meal of that type (`EmptyMeals.savedMeal`) or that type's empty meal; it opens `.addEntry` or `.addToEmptyMeal`.
- [ ] `add-meal` stays on New Meal…; the menu and Add Food get their own identifiers; the four UI tests that tap `add-meal` use one helper.
- [ ] Mac File menu: "Add Food to ‹Meal›…" after New Meal, for the focused window's Log, disabled elsewhere, with ⇧⌘A unless it clashes in the built app (then another free shortcut, recorded in the PR). New Meal keeps ⌘N.
- [ ] `LogTip` stays on the + menu with its message updated under `docs/ui-text.md`.
- [ ] Sheet presentation keeps `.observes(sheet == nil)`.
- [ ] Gate tests: + > Add Food opens Add Food for the expected meal; Mac File menu command opens it.
- [ ] `build`, `ios --changed`, `macos --changed` pass (or exit 75).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
One function picks the meal for both the toolbar and the command (share it with the reminder path in `LogView`'s `.task(id: newItem)` if practical).

## Input Dependencies
Plan 69 merged.

## Output Artifacts
`LogView.swift`, `NewItemCommands.swift` (a new `NewItem` case or focused value), `ScreenTips.swift`, UI test helper.

## Implementation Notes
<details>
Tests tapping `add-meal`: `WelcomeTests`, `EmptyMealsTests`, `SmokeTests`, `TrendsTests`. On the Mac, a toolbar `Menu` shows as a pull-down; confirm the tip anchors on it.

Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases of core functionality and integration points. Don't test framework behaviour, trivial getters or obvious code. Combine related scenarios into a few tests.
</details>
