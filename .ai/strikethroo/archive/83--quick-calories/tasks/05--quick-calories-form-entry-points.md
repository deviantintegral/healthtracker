---
id: 5
group: "app-ui"
dependencies: [3]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
complexity_score: 6
complexity_notes: "One new form reached from four places (Add Food toolbar and empty states, meal menus, Mac command). Single skill; split from editing (task 6) to keep it reviewable."
execution_profile: "standard-implementation"
---
# Add the Quick Calories form and its logging entry points

## Objective
`QuickCaloriesForm` logs a quick entry into a meal, reached from Add Food (toolbar button, No Foods and no-results states), every meal's ⋯ menu, and Food > Log Quick Calories… (⌥⌘E) on the Mac (plan: "App: form and entry points").

## Skills Required
SwiftUI on iOS and macOS (forms, toolbars, menus, commands, focused values).

## Acceptance Criteria
- [x] New `HealthTracker/Log/QuickCaloriesForm.swift`: fields Name (placeholder "Quick Calories"), Energy (user's energy unit; kJ converted to kcal), Servings (default 1, ½ stepper as plan 68's amount stepper if merged), Protein, Carbohydrate, Fat (g, optional); a total line ("Total · 520 kcal", via `energyUnit.format`) when Servings isn't 1. Confirm "Log", disabled until `QuickCalories.isValid`; Cancel. Takes an `EntryDestination`, optional prefilled name, and the presenting window's undo manager; logs in one `modelContext.edit(undoManager:)` named "Log Quick Calories", resolving an empty meal like `EntryForm.log`. Accessibility identifiers: `quick-calories-name`, `-energy`, `-servings`, `-protein`, `-carbohydrate`, `-fat`, `-log`.
- [x] Add Food (`EntryForm`): a "Quick Calories" toolbar button (`flame` icon, identifier `entry-quick-calories`) beside Scan Food that pushes the form inside the navigation stack; the No Foods and no-results states get a "Quick Calories" action (prefilled with the search text). If plan 70 already added one to the no-results view, wire it instead of adding a second. Read the presentation state in the body (`.observes(...)`, issue #34). After logging, behave as Add Food does after logging a food.
- [x] Saved and empty meals' "Meal Actions" menus (`LogView.swift`) get "Log Quick Calories…" (identifier `meal-quick-calories`), presenting the form as a new `LogSheet` case for that meal.
- [x] Mac: Food menu (`FoodCommands` in `QuickLogCommands.swift`) gets "Log Quick Calories…" with ⌥⌘E, enabled when `newItem` is available. It sets a new `NewItem.quickCalories`; `LogView` resolves it to the selected meal, else today's meal for the current hour (or an `EmptyMeal` slot of that type), as it handles `NewItem.addFood`, and the section switches to the Log. Works per window.
- [x] Save Meal as Recipe (menu item and command) is unavailable when the chosen entries are all quick entries.
- [x] Text follows `docs/ui-text.md`. `scripts/mac-vm/run.sh build` passes with no warnings (exit 75: CI).

## Technical Requirements
App code can't be built on Linux; verify on a Mac VM or CI. Use `QuickCalories` for validation and totals (no maths in the view). Respect `NewItem.section` (`.log`).

## Input Dependencies
Task 3 (`FoodEntry.logQuickCalories`), task 1 (`QuickCalories`).

## Output Artifacts
`QuickCaloriesForm` (reused in edit mode by task 6) and entry points for task 7's UI tests.

## Implementation Notes
<details>
- Existing patterns: `EntryForm` (destination, undo manager, `navigationDestination`), `NewItemCommands` and `LogView`'s handling of `newItem` near line 150, `LogSheet` enum near line 680.
- On macOS, give the sheet a min frame like `EntryForm`; Return triggers Log via `.confirmationAction`.
</details>
