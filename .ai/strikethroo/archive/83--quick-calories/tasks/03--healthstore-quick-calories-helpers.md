---
id: 3
group: "persistence"
dependencies: [1, 2]
status: "completed"
created: 2026-12-16
skills:
  - swiftdata
  - swift-testing
complexity_score: 5
execution_profile: "demanding"
---
# Add HealthStore helpers to log, edit and re-log quick entries

## Objective
Make HealthStore the only writer of quick entries: `FoodEntry.logQuickCalories`, `FoodEntry.setQuickCalories`, quick items in Siri's `FoodEntry.log`, `relog` keeping the flag, and Save as Recipe drafts skipping quick entries (plan: "HealthStore helpers").

## Skills Required
SwiftData models and helpers; Swift Testing on a Mac VM.

## Acceptance Criteria
- [x] `FoodEntry.logQuickCalories(_ value: QuickCalories, into meal: Meal, createdAt: Date = .now, in context:) -> FoodEntry`: builds from `QuickCalories` (`displayName`, basis, serving sizes, nutrients, amount), no brand, no food, `isQuickCalories = true`; inserts and sets the meal. Precondition/throw on `!value.isValid`. Nothing saves (callers use `edit(undoManager:)`).
- [x] `FoodEntry.setQuickCalories(_ value: QuickCalories) throws`: throws on a non-quick entry or invalid value; rewrites name, snapshot and amount; bumps `healthSyncVersion` once only when something changed.
- [x] `FoodEntry.quickCalories: QuickCalories?` reads the stored value back (nil for non-quick entries), for the edit form.
- [x] `FoodEntry.relog` copies `isQuickCalories`.
- [x] `SpokenLogItem` can carry a `QuickCalories` instead of a food and amount (e.g. `init(quickCalories:)` with `food` optional, or an enum); `FoodEntry.log(_:into:…)` makes quick items with the same builder as `logQuickCalories`, keeping the "check every item before inserting" rule. Update its callers (`SiriActions.log` reads names via the item).
- [x] `RecipeIngredientDraft.drafts(from:)` skips quick entries.
- [x] Tests in `Packages/HealthStore/Tests` cover: logging into a meal and its `DaySummary` total (+520 kcal for 260 × 2); `syncSnapshot` nutrients (energy 520, macros scaled); `setQuickCalories` bumps the version once, no bump when unchanged, throws on a food's entry and on an entry whose food was deleted; `relog`/`Meal.paste`/`Meal.moveIn` keep the flag; `drafts(from:)` leaves quick entries out; undo of a log and an edit restores the prior state.
- [x] `scripts/mac-vm/run.sh packages` passes (exit 75: leave to CI and say so).

## Technical Requirements
Files: `HealthSyncRecords.swift` (edit helper, next to `refreshSnapshot`), `QuickLogging.swift` (`relog`), `SpokenLogging.swift`, `RecipeStore.swift`. The `FoodEntry` memberwise init is internal to HealthStore, so the builder lives here.

## Input Dependencies
Task 1 (`QuickCalories`), task 2 (`isQuickCalories`).

## Output Artifacts
Helpers used by the app (tasks 5, 6) and Siri (task 4).

## Implementation Notes
<details>
- A quick entry never has a food; `setQuickCalories` may assert `food == nil` as part of the "is quick" check.
- Health sync needs no change: `syncSnapshot` already scales the snapshot. Only test it.
- Meaningful tests only ("write a few tests, mostly integration"): test custom business logic, critical workflows and data transformations, edge cases and error conditions, and integration points. Do not test framework behaviour, trivial getters or static configuration. Combine related scenarios.
</details>
