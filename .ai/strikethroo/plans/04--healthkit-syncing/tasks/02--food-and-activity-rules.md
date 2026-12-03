---
id: 2
group: "reconciliation"
dependencies: [1]
status: "completed"
created: 2026-12-03
skills:
  - swift
  - unit-testing
complexity_score: 5
---
# Food write and Active Energy reconciliation rules in HealthCore

## Objective
Add the rules that turn FoodEntries into Health food correlations (and deletions), and Active Energy daily statistics into `DailyActivity` upserts, with Linux tests.

## Skills Required
Swift, unit testing with Swift Testing.

## Acceptance Criteria
- [ ] Food: an entry whose version is newer than its last written version produces a write action carrying a correlation description: one sample per mapped nutrient (via `Nutrient.healthKitIdentifier`), the food name and meal time as metadata, and the entry's sync identifier and version.
- [ ] Food: a tombstone for a FoodEntry (including entries removed with their Meal) produces a delete by sync identifier.
- [ ] Nutrients without a HealthKit identifier (trans fat, added sugars) are left out, and a test lists the unmapped nutrients explicitly.
- [ ] Active Energy: daily statistics produce one upsert per day keyed by plan 3's `LoggedDay` and the importing device's time zone identifier; a test covers a DST transition day.
- [ ] `cd Packages/HealthCore && swift test` exits 0.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Foundation only. Reuse task 1's sync identifier, tombstone and version conventions and plan 3's `Nutrient`, `NutrientValues`, `LoggedDay`.

## Input Dependencies
Task 1 (shared sync types).

## Output Artifacts
`FoodReconciler` and `ActivityReconciler` (or equivalent) consumed by tasks 5 and 6.

## Implementation Notes
<details>

- `AppFoodEntrySnapshot { id: UUID; version: Int; lastWrittenVersion: Int?; name: String; mealTime: Date; nutrients: NutrientValues }`.
- `FoodCorrelationDescription { syncIdentifier: String; version: Int; date: Date; foodName: String; samples: [(healthKitIdentifier: String, unit: NutrientUnit, amount: Double)] }`. Use plan 3's units (kcal, g, mg, µg); task 5 maps them to `HKUnit`.
- Skip nutrients with nil or zero amounts? Write only nutrients present in the snapshot (a known 0 is still data: write it).
- Activity: input `[(date: Date, kilocalories: Double)]` from a statistics collection (start of each day in the device's time zone). Output `[ActivityUpsert { day: LoggedDay; timeZoneIdentifier: String; kilocalories: Double }]`. Build `LoggedDay(date:timeZone:)` from the statistics start date in the given time zone.
- DST test: use `America/Toronto` 2026-03-08 (23-hour day) and 2026-11-01 (25-hour day); the bucket start dates map to the right LoggedDays.
- Tests per the test philosophy: a few integration-style cases, not one per nutrient. Copy: "write a few tests, mostly integration; don't test framework behaviour or trivial getters".
</details>
