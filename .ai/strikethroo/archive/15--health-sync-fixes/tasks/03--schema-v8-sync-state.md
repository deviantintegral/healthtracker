---
id: 3
group: "schema"
dependencies: [1, 2]
status: "completed"
created: 2026-12-04
skills:
  - swiftdata
  - swift-testing
complexity_score: 4
---
# SchemaV8: remembered dietary types and leftovers on HealthSyncState

## Objective
Add `SchemaV8`, a copy of V7 whose device-local `HealthSyncState` gains two optional JSON columns (allowed dietary types and food leftovers), with a lightweight V7→V8 stage.

## Skills Required
SwiftData versioned schemas; Swift Testing on macOS.

## Acceptance Criteria
- [ ] `SchemaV8.swift` differs from `SchemaV7.swift` only in the version, docs, the two optional `HealthSyncState` columns and their accessors.
- [ ] V7 is frozen (typealiases move to V8); every `extension SchemaV7.X` and `HealthStoreContainer` use V8; `HealthStoreMigrationPlan` lists V8 with a lightweight V7→V8 stage.
- [ ] A V7→V8 migration test keeps existing sync state and saves the new columns.
- [ ] No backup or undo change (HealthSyncState is excluded from both). `swift test --package-path Packages/HealthStore` passes on the Mac VM.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`Packages/HealthStore/Sources/HealthStore/*`, `Packages/HealthStore/Tests/HealthStoreTests/MigrationTests.swift`, README schema references.

## Input Dependencies
Task 1 (same `MigrationPlan.swift`), task 2 (`FoodLeftovers`).

## Output Artifacts
`HealthSyncState.allowedDietaryTypes` and `HealthSyncState.foodLeftovers`.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration. One migration test; no tests for trivial accessors beyond the round trip in it, simple CRUD or third-party functionality.

Follow commit 827d965 (the V7 bump) for the pattern.
</details>
