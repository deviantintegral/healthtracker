---
id: 2
group: "store-helpers"
dependencies: []
status: "completed"
created: 2026-12-06
skills:
  - swiftdata
  - unit-testing
complexity_score: 5
complexity_notes: "Shares FoodEntry.move's body with Siri's move and must keep its behaviour; tests run only on a Mac."
execution_profile: "demanding"
---
# HealthStore paste and move helpers

## Objective
Replace `Meal.paste(onto:)` with `Meal.paste(_:)` (re-log source entries into this meal, after its entries), add `Meal.moveIn(_:)` (move entries into this meal, keeping `createdAt`, bumping `healthSyncVersion`, deleting emptied source meals), and a helper that inserts a meal for an empty meal and pastes or moves into it in the same edit. Siri's `FoodEntry.move(to:)` uses the shared move body.

## Skills Required
SwiftData models and Swift Testing.

## Acceptance Criteria
- [ ] `Meal.paste(_:now:in:)` re-logs through `FoodEntry.relog`, in order, with new `createdAt` after `now`.
- [ ] `Meal.moveIn(_:in:)` keeps identifiers and `createdAt`, bumps `healthSyncVersion` once per moved entry, skips entries already in the meal, deletes a source meal left empty.
- [ ] A new-meal helper inserts the meal only when there is something to paste or move.
- [ ] Siri's `move(to:)` keeps its behaviour (existing tests pass).
- [ ] HealthStore `QuickLoggingTests` updated: paste into an existing meal, paste into a new meal, move (emptied source, `createdAt` kept), and undo of each.
- [ ] `scripts/mac-vm/run.sh packages` (or CI) passes.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`Packages/HealthStore/Sources/HealthStore/QuickLogging.swift`, `SpokenLogging.swift`, tests in `Packages/HealthStore/Tests/HealthStoreTests/QuickLoggingTests.swift`.

## Input Dependencies
None.

## Output Artifacts
Public helpers the Log calls inside `ModelContext.edit(undoManager:_:)`; plan 45 reuses `Meal.moveIn`.

## Implementation Notes
<details>
Compute which source meals would be emptied before moving, so the result doesn't depend on when SwiftData updates the inverse relationship. Write a few meaningful tests ("write a few tests, mostly integration"); don't test SwiftData itself.
</details>
