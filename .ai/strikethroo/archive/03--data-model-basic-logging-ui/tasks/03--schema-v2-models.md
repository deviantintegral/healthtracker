---
id: 3
group: "healthstore"
dependencies: [1, 2]
status: "completed"
created: 2026-12-03
skills:
  - swiftdata
  - swift-testing
complexity_score: 5
---
# SchemaV2 models replacing the probe schema

## Objective
Replace `SchemaV1` and `ProbeRecord` with `SchemaV2` holding `Food`, `Meal`, `FoodEntry`, `WeightEntry`, `CalorieGoal` and `DailyActivity`, following the CloudKit rules, and remove the DEBUG probe tools from the app.

## Skills Required
swiftdata, swift-testing.

## Acceptance Criteria
- [x] `SchemaV2` (version 2.0.0) is the only schema; `HealthStoreMigrationPlan.schemas == [SchemaV2.self]`; `SchemaV1`, `ProbeRecord` and `DeveloperSettingsSection` are deleted, and nothing references them.
- [x] Models: `Food` (name, brand?, notes?, `labelBasis`, `servingSizes`, `nutrients` as Codable attributes, createdAt, modifiedAt, `entries` inverse, delete rule `.nullify`); `Meal` (timestamp, timeZoneIdentifier, mealType raw string, note?, `entries` cascade); `FoodEntry` (amount as Codable `EntryAmount`, snapshot name, brand, `snapshotBasis`, `snapshotServingSizes`, `snapshotNutrients` (the label's values), computed scaled `nutrients`, optional `food`, optional `meal`); `WeightEntry` (timestamp, kilograms, note?); `CalorieGoal` (effectiveFrom, kilocalories); `DailyActivity` (day date, timeZoneIdentifier, activeKilocalories, updatedAt).
- [x] Every stored property is optional or defaulted; every relationship optional with an inverse; no unique attributes; no `.deny`.
- [x] `FoodEntry.make(food:amount:)` snapshots the food's name, brand, basis, servings and nutrient values; changing the amount re-scales from the snapshot. If the amount isn't convertible, it throws.
- [x] HealthStore tests (macOS CI): create/fetch/delete for each model; deleting a Food nullifies entries' `food` and keeps snapshots; deleting a Meal cascades to its entries; editing an entry's amount re-scales; undo of an insert and of an edit.
- [x] `grep -rnE '@Attribute\(\.unique|deleteRule: \.deny' Packages/HealthStore` prints nothing.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- `Packages/HealthStore/Sources/HealthStore/SchemaV2.swift` (models nested in `SchemaV2`, with top-level type aliases).
- Codable attributes stored directly (SwiftData composite attributes). Keep the value types flat with stable keys.

## Input Dependencies
Tasks 01–02 (HealthCore value types).

## Output Artifacts
Models used by task 04 (query helpers) and all UI tasks.

## Implementation Notes
<details>
Test philosophy, "write a few tests, mostly integration": test critical workflows and data transformations; skip trivial getters and framework behaviour; combine scenarios.

- Enum-valued properties stored as raw strings with a computed typed accessor (`mealTypeRaw` + `mealType`), defaulting to `snack`.
- Plan 3 replaces V1 outright as a one-time exception (no production data).
- Keep the CloudKit test from plan 2 (configuration targets the container).
</details>
