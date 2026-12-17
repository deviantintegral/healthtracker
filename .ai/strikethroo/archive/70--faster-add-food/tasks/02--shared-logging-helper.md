---
id: 2
group: "healthstore"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swiftdata
  - unit-testing
complexity_score: 4
execution_profile: "standard-implementation"
---
# Shared HealthStore helper for logging a food into a meal

## Objective
Move the write in `EntryForm.log(amount:food:)` into one HealthStore helper on `FoodEntry`, so Add Food's amount-screen log and its one-tap log share one path that the macOS package job tests. Plan 70, "Shared logging helper".

## Skills Required
SwiftData through HealthStore helpers; Swift Testing on the HealthStore package.

## Acceptance Criteria
- [ ] A public HealthStore function logs a `Food` at an `EntryAmount` into either an existing `Meal` or a new meal described by plain values (meal type, timestamp, time zone, note), returning the entry (and the meal it used), and throws `ScalingError` before inserting anything when the amount doesn't scale.
- [ ] It uses `FoodEntry.make(food:amount:)`; it does not call `edit(undoManager:)` itself (callers wrap it).
- [ ] HealthStore tests (in-memory container) cover: into a saved meal; into a new meal; a second log passed the meal the first created (one meal, two entries); a second log after that meal was deleted (a new meal); a non-scaling amount leaves no entry or meal.
- [ ] `swift test --package-path Packages/HealthStore` passes on a Mac VM (`scripts/mac-vm/run.sh packages`; exit 75 means no VM, rely on CI).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- HealthStore never imports SwiftUI/UIKit/AppKit. `EmptyMeal` is app UI state, so the helper takes plain values, not `EmptyMeal`.
- No schema, backup or Health change: entries get their default `syncID` and `healthSyncVersion` as today.
- Put it next to the existing logging helpers (`QuickLogging.swift` or `SpokenLogging.swift` in `Packages/HealthStore/Sources/HealthStore/`).

## Input Dependencies
None.

## Output Artifacts
The helper, called by task 4 for both the amount-screen log and the quick-log button.

## Implementation Notes
<details>
Current code to move: `HealthTracker/Log/EntryForm.swift`, `log(amount:food:)`: it makes the entry, picks the meal (`.meal(saved)` or `.emptyMeal(empty)` → `empty.savedMeal(in:)` else `Meal(timestamp: empty.time(), timeZone: .current, mealType: empty.mealType, note: empty.note)` inserted), inserts the entry and sets `entry.meal`. Validate the amount first (as `FoodEntry.log(_:into:…)` in `SpokenLogging.swift` does with `ServingScaler.factor`) because `make` links the entry to the food, which inserts it into the food's context.

A deleted meal: check `meal.isDeleted` / liveness the same way other helpers do (`live(_:as:in:)` in `ModelUndo.swift` is internal to HealthStore and fetches); if the passed meal is gone, insert a new one from the plain values.

Test philosophy: write a few tests, mostly integration. Test custom logic, critical workflows, edge cases and error conditions; don't test framework behaviour, trivial getters or obvious code. Combine related scenarios.
</details>
