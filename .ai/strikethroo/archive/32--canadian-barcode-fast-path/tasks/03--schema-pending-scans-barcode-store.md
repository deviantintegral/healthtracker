---
id: 3
group: "healthstore"
dependencies: [1]
status: "completed"
created: 2026-12-05
skills:
  - swiftdata
  - swift-testing
complexity_score: 6
---
# Schema: Food.barcode, PendingScan and BarcodeFoodStore

## Objective
Add the next VersionedSchema with an optional `Food.barcode` and a CloudKit-safe `PendingScan` model, a lightweight migration stage, `BarcodeFoodStore.food(for:in:)`, PendingScan helpers (apply a correction, save a draft, dismiss), and undo coverage.

## Skills Required
swiftdata, swift-testing

## Acceptance Criteria
- [ ] The new schema version lists PendingScan; `HealthStoreMigrationPlan` has its stage; MigrationTests cover it.
- [ ] `BarcodeFoodStore` returns the oldest Food with the barcode, or creates one from a `BarcodeProduct`, without saving.
- [ ] Applying a correction goes only through `Food.replaceLabel` and deletes the PendingScan; saving a draft sets `Food.barcode` and deletes it; each is one undoable edit.
- [ ] `ModelUndoTests.undoCoversEveryStoredProperty` passes (`scripts/mac-vm/run.sh packages` or CI).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`Packages/HealthStore`. Never imports SwiftUI.

## Input Dependencies
Task 1's types.

## Output Artifacts
Food.barcode, PendingScan, BarcodeFoodStore and PendingScan helpers.

## Implementation Notes
<details>

Complexity 6: schema, migration and undo all change together. PendingScan: createdAt, modifiedAt, deviceID, barcode, isCorrection, food (to-one; `Food.pendingScans` is the inverse with a cascade rule), front and panel JPEGs (external storage), stateRaw (waiting, scanning, ready, failed) and resultData (StoredScanResult JSON). Code uses the typealiases.

Test philosophy (copied from task generation): write a few tests, mostly integration. Test custom business logic, critical workflows, data transformations, edge cases in core functionality and integration points. Don't test framework behaviour, trivial getters/setters, static configuration or simple CRUD.
</details>
