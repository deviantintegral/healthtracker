---
id: 4
group: "moving-foods"
dependencies: [1, 2]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
  - xcuitest
complexity_score: 6
complexity_notes: "Three entry points (compact and selectable context menus, Mac Food menu) over one existing write path; kept as one task because they share the target list and tests."
execution_profile: "standard-implementation"
---
# Move To submenu and Food > Move To with ⌃⌘1–4

## Objective
Let a logged food be moved to another meal of the day in one step on every platform (A8), and give the Mac a menu-bar command with shortcuts.

## Skills Required
SwiftUI menus and focused values, XCUITest.

## Acceptance Criteria
- [ ] A "Move To" submenu in the entry context menu of the compact list and of the selectable list lists task 1's targets (meal name, time added when two share a name); each item has an accessibility identifier.
- [ ] Choosing a target calls `LogView.transfer(_:moving: true, into:)` (saved: `Meal.moveIn`; empty: `Meal.paste(_:moving:intoNewMealAt:…)`), one undoable change named "Move".
- [ ] The Mac Food menu has the same Move To submenu for the focused window's Log selection, with ⌃⌘1 Breakfast, ⌃⌘2 Lunch, ⌃⌘3 Dinner, ⌃⌘4 Snack on the items task 1 marks; the shortcut items call task 2's helper for the shown day; the foods' own meal is disabled; the menu is disabled outside the Log.
- [ ] Cut, Copy and Paste are unchanged.
- [ ] Gate tests: iPhone Move To moves a food and undo puts it back; Mac ⌃⌘2 moves the selected food to Lunch.
- [ ] Every menu on the Mac VM checked: ⌃⌘1–4 clash with nothing; `build`, `ios --changed`, `macos --changed` pass (or exit 75).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
No new write path in views: only `transfer` or task 2's helper. Title "Move To" (`docs/ui-text.md` rule 2).

## Input Dependencies
Tasks 1 and 2; plan 69's shared meal list.

## Output Artifacts
Context menu and Food menu changes (`LogView.swift` or plan 69's shared list, `QuickLogCommands.swift`), gate tests.

## Implementation Notes
<details>
`FoodCommands` in `HealthTracker/Log/QuickLogCommands.swift` reads `logSelectionActions`; extend that focused value with the Move To targets and actions. A target deleted while the menu is open must move nothing (resolve with `Meal.withID`/`EmptyMeal.savedMeal`).

Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases of core functionality and integration points. Don't test framework behaviour, trivial getters or obvious code. Combine related scenarios into a few tests.
</details>
