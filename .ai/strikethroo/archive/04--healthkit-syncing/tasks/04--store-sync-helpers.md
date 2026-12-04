---
id: 4
group: "persistence"
dependencies: [3]
status: "completed"
created: 2026-12-03
skills:
  - swiftdata
  - unit-testing
complexity_score: 5
---
# HealthStore helpers for versioned edits, tombstones and Health weight upserts

## Objective
Give the app and the engine one place to edit, delete and import synced records so versions, tombstones and duplicate merging are never forgotten.

## Skills Required
SwiftData, unit testing.

## Acceptance Criteria
- [ ] Editing an app-origin weight (value, date or note) or a FoodEntry (amount, snapshot, or its Meal's time) through the helpers increments `healthSyncVersion`.
- [ ] Deleting an app-origin WeightEntry, a FoodEntry, or a Meal through the helpers inserts one `PendingHealthDeletion` per affected record, in the same undoable edit. Deleting or editing a Health-origin weight through the helpers is refused (throws or returns false).
- [ ] `WeightEntry.upsertFromHealth(sampleUUID:date:kilograms:sourceName:in:)` inserts or updates by sample UUID and deletes duplicates with the same sample UUID, keeping a deterministic winner.
- [ ] Snapshot conversions to task 1/2's value types (`AppWeightSnapshot`, `AppFoodEntrySnapshot`) exist on the models.
- [ ] HealthStore tests cover the upsert merge (two entries with one sample UUID become one), version bump on edit, and tombstones on cascade delete of a Meal.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Builds on plan 3's `Queries.swift`/`DailyActivityStore.swift` patterns. No UI imports.

## Input Dependencies
Task 3 (SchemaV3). Task 1/2 value types for the snapshot conversions (soft: add conversions once those types exist; they are in HealthCore and task 3 doesn't need them).

## Output Artifacts
Helpers used by the engine (task 6) and the UI edit sites (task 9).

## Implementation Notes
<details>

- Suggested API (adjust names to fit plan 3's style):
  - `WeightEntry.update(kilograms:timestamp:note:)` bumps the version; `FoodEntry.setAmount` (plan 3) and the snapshot refresh bump it; `Meal` time change bumps every entry.
  - `HealthRecords.delete(_ weight: WeightEntry, in: ModelContext) throws`, `delete(_ entry: FoodEntry, in:)`, `delete(_ meal: Meal, in:)`: insert tombstones for app-origin records, then delete. Health-origin weights throw `HealthRecordError.readOnly`.
  - `PendingHealthDeletion.all(in:)` and `remove(_:in:)` for the engine.
- The deterministic winner in the upsert should match task 1's rule (lowest `syncID.uuidString`).
- Meal cascade: SwiftData cascades entries, so create the entries' tombstones before deleting the Meal.
- Tests per the test philosophy: integration-style through an in-memory container; no tests of trivial setters.
</details>
