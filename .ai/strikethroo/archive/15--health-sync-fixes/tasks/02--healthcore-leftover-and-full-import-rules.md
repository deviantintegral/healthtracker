---
id: 2
group: "healthcore-rules"
dependencies: []
status: "completed"
created: 2026-12-04
skills:
  - swift
  - swift-testing
complexity_score: 4
---
# HealthCore rules: food leftovers and full weight import (#45, #47)

## Objective
Add the pure rules for stranded nutrient samples (#45) and for pruning Health-origin weights after a full re-import (#47) to HealthCore's reconcilers, tested on Linux.

## Skills Required
Swift (Foundation only) and Swift Testing.

## Acceptance Criteria
- [ ] `FoodSampleSyncIdentifier` moves from HealthSync to HealthCore unchanged.
- [ ] `FoodReconciler` reports revoked types (remembered minus allowed) and the types to remember (union); a never-allowed type is never revoked.
- [ ] A Codable `FoodLeftovers` value records types per food sync identifier (merging), lists the per-type sample deletions due for the allowed types in a stable order, and drops a type once its deletion is applied.
- [ ] `WeightReconciler.reconcileFullImport(current:appEntries:)` adds `.deleteImported` for Health-origin entries whose sample is missing, skips pruning when `current` has no other-source samples, never prunes app-origin entries, and still merges and upserts as `reconcileIncoming` does.
- [ ] `cd Packages/HealthCore && swift test` passes.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`Packages/HealthCore/Sources/HealthCore/HealthSync/{FoodReconciler,WeightReconciler,HealthSyncTypes}.swift`, tests in `FoodAndActivityReconciliationTests.swift` and `WeightReconciliationTests.swift`. Foundation only.

## Input Dependencies
None.

## Output Artifacts
Public API used by `HealthSyncState` storage (task 3) and the engine (task 4).

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration. Test the custom logic and edge cases (merging leftovers, due only when allowed, the guard against unreadable weights, app-origin never pruned, duplicate imports merge rather than delete). Do not write tests for trivial getters, simple CRUD or third-party functionality.
</details>
