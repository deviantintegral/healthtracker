---
id: 2
group: "store"
dependencies: []
status: "completed"
created: 2026-12-09
skills:
  - swiftdata
  - swift-testing
complexity_score: 4
execution_profile: "demanding"
---
# HealthStore tests for the drop write paths, with undo

## Objective
Confirm, and cover with HealthStore tests, that the write paths a drop uses (`Meal.moveIn`, `Meal.paste(_:)`, `Meal.paste(_:moving:intoNewMealAt:…)`) behave as plan 45 requires when run inside `ModelContext.edit(undoManager:_:)`, including Undo. Add only tests for cases plan 44's tests don't already cover; add no new store helper unless a gap is found.

## Skills Required
SwiftData and Swift Testing (HealthStore tests run on a Mac only).

## Acceptance Criteria
- [x] Read `Packages/HealthStore/Tests/HealthStoreTests/QuickLoggingTests.swift` and list which of these are already covered: a move keeps entry identifiers, snapshot and `createdAt`, bumps `healthSyncVersion` by one and deletes an emptied source meal; a move into a new meal from an empty meal; a copy into a meal lands after existing entries through `FoodEntry.relog`; Undo of a move restores the deleted source meal with its entries; Undo of a copy removes the copies.
- [x] Add tests for the uncovered cases (at least: Undo of a move that emptied and deleted its source meal brings that meal back with the entry, and Undo of a move into a new meal removes the new meal), using an in-memory container and a real `UndoManager` with `context.edit(undoManager:)`, as existing undo tests in the package do.
- [x] Tests compile without warnings. They run on the Mac VM with `scripts/mac-vm/run.sh packages` (exit 75 = no VM; then say unverified and CI runs them).

## Technical Requirements
HealthStore test conventions (`@Test`, `@MainActor`, in-memory `ModelContainer` helper used by neighbouring tests). Look at `ModelUndoTests.swift` for how undo is driven in tests.

## Input Dependencies
None (plan 44's helpers exist on `main`).

## Output Artifacts
Tests in `Packages/HealthStore/Tests/HealthStoreTests/QuickLoggingTests.swift`.

## Implementation Notes
<details>
- Helpers live in `Packages/HealthStore/Sources/HealthStore/QuickLogging.swift` (`Meal.paste`, `Meal.moveIn`, static `Meal.paste(_:moving:intoNewMealAt:...)`) and `SpokenLogging.swift` (`FoodEntry.move(_:into:in:)`).
- After `undoManager.undo()`, re-fetch models (undo re-creates deleted models with new identifiers; use `context.liveModel` or fetch by name).
- If a test exposes a real bug in a helper, fix the helper minimally and say so in the completion notes.
- Test philosophy: write a few tests, mostly integration; test custom business logic and edge cases; don't test framework behaviour or trivial getters; combine related scenarios.
</details>
