---
id: 2
group: "healthcore-format"
dependencies: [1]
status: "completed"
created: 2026-12-03
skills:
  - swift
complexity_score: 3
---
# CSV builders for the food log and weights

## Objective
Build the food log and weights CSV files from a `HealthBackup` document in HealthCore.

## Skills Required
Swift string building, RFC 4180.

## Acceptance Criteria
- [ ] Food log: one row per food entry, ordered by meal time then entry creation, with the meal's local date (`yyyy-MM-dd`), time (`HH:mm`) and time zone, meal type, food name and brand, amount and unit, and one column per `Nutrient` in catalogue order named with its fixed metric unit (for example `Energy (kcal)`), scaled to the amount eaten. Unknown nutrients are empty cells; meals with no entries give no rows.
- [ ] Weights: date, time and time zone in the exporting device's time zone (passed in), kilograms, note and source.
- [ ] RFC 4180 quoting (commas, quotes, newlines), CRLF line ends, `.` decimal separator regardless of locale.
- [ ] Tests cover quoting, decimal formatting, empty unknown nutrients, column order and empty meals; `cd Packages/HealthCore && swift test` exits 0.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Foundation only. Use `ServingScaler` to scale; an entry whose amount no longer scales leaves its nutrient cells empty.

## Input Dependencies
Task 1's `HealthBackup` types.

## Output Artifacts
`Packages/HealthCore/Sources/HealthCore/Backup/BackupCSV.swift` and tests.

## Implementation Notes
<details>

- Test philosophy: write a few tests, mostly integration. Test custom logic, data transformations, edge cases and error conditions; don't test framework behaviour, trivial getters or static configuration. Combine related scenarios.
- Format numbers by rounding to two decimals and trimming trailing zeros; never use a locale-aware formatter.
- Build dates from `Calendar` components in the relevant time zone, not `DateFormatter`.
</details>
