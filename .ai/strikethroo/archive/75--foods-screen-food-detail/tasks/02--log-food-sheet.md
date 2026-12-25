---
id: 2
group: "food-detail"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swiftui
  - swiftdata
complexity_score: 4
execution_profile: "standard-implementation"
---
# Log… sheet

## Objective
Add the sheet that logs a food or recipe to today from Foods (plan 75, "Log… sheet"): the amount form prefilled like Add Food plus a Meal picker, written through `Meal.spokenTarget` and `FoodEntry.log` in one undoable edit.

## Skills Required
SwiftUI forms; SwiftData writes through the project's HealthStore helpers.

## Acceptance Criteria
- [ ] New `HealthTracker/Foods/LogFoodSheet.swift`: `LogFoodSheet(food:undoManager:)` in a `NavigationStack`, title the food's name, Cancel in `.cancellationAction`.
- [ ] It shows `AmountForm` (`HealthTracker/Log/EntryForm.swift`) with `initial: food.suggestedAmount`, plus a Meal picker (`log-food-meal`, Breakfast, Lunch, Dinner, Snack, using `MealType`'s existing display names) defaulting to `MealType.default(forHour:)` for the current hour.
- [ ] If `AmountForm` can't host the picker, it gains one optional leading section parameter (`@ViewBuilder`, default `EmptyView`), with no other change to `AmountForm`; existing callers compile unchanged.
- [ ] Save runs exactly one `modelContext.edit(undoManager: undoManager)` containing `Meal.spokenTarget(meal: chosen, day: nil, in: modelContext)` and `FoodEntry.log([SpokenLogItem(food: food, amount: amount)], into: target, in: modelContext)`, then dismisses. A thrown error logs nothing and leaves the sheet open.
- [ ] `grep -n "insert\|\.delete(" HealthTracker/Foods/LogFoodSheet.swift` finds nothing.
- [ ] If plan 72's Undo banner is on `main`, show it after logging using that plan's API and wording; otherwise nothing extra.
- [ ] macOS: a sensible minimum frame like `EntryAmountEditor`'s.
- [ ] App code can't be built on Linux: say so.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Uses `Meal.spokenTarget` and `FoodEntry.log` from `Packages/HealthStore/Sources/HealthStore/SpokenLogging.swift` (rule: HealthCore `SpokenLogTarget.make`). No HealthCore or HealthStore change. Warning-free.

## Input Dependencies
None (merge `main` first: plans 68 and 70 may have changed `AmountForm`).

## Output Artifacts
`LogFoodSheet`, presented by task 3 through `FoodSheet.log`.

## Implementation Notes
<details>
- `git fetch && git merge origin/main` before editing `EntryForm.swift`; plans 68 and 70 edit `AmountForm`. Keep your change to the optional section only.
- Read `EntryForm.add`/`log` and `EntryAmountEditor` for how a sheet passes the presenting window's undo manager (a sheet's own may not be its window's on macOS).
- `MealType` display names: grep `extension MealType` in `HealthTracker/` for a `title`/`name` used by the Meal form.
- Timestamp rules come from `SpokenLogTarget` (current time for the hour's type, the usual time otherwise, never later than now); don't recompute them in the view.
- The amount's Save button identifier stays `entry-save`, so tests can reuse `setAmount` and press `entry-save`.
</details>
