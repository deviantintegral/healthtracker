---
id: 3
group: "store"
dependencies: [1, 2]
status: "completed"
created: 2026-12-03
skills:
  - swiftdata
  - unit-testing
complexity_score: 5
---
# Trend range loader in HealthStore

## Objective
Load everything a range needs in a few SwiftData fetches, map it to HealthCore inputs and return the `TrendReport`. Read-only.

## Skills Required
SwiftData fetching, Swift Testing on macOS.

## Acceptance Criteria
- [x] One public function (for example `TrendLoader.report(range:today:firstWeekday:timeZone:in:)`) fetches meals in the range's widened window (the `DayWindow` approach, then filtered by each meal's `loggedDay`), all calorie goals, `DailyActivity` in the range via a duplicate-safe `DailyActivityStore` read, and all weights.
- [x] It never writes or inserts.
- [x] HealthStore tests (in-memory containers) cover: meals in other time zones near midnight, duplicate `DailyActivity` rows, a goal change mid-range, an empty store, and a Year-sized data set loading in reasonable time.
- [x] No change to `SchemaV2.swift`, `SchemaV3.swift` or `MigrationPlan.swift`.
- [x] `swift test --package-path Packages/HealthStore` passes on macOS CI.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftData only; no UI imports (CLAUDE.md). Reuse `DayWindow`, `DailyActivityStore`, `CalorieGoal.record`.

## Input Dependencies
Tasks 1 and 2 (HealthCore types).

## Output Artifacts
`TrendLoader` used by task 4.

## Implementation Notes
<details>

- `DayWindow` gains a range variant: first day's start − 14 h to the day after the last day + 14 h.
- `DailyActivityStore.activities(from:through:in:)` returns `[LoggedDay: Double]`, picking the most recently updated record per day, like `records(for:)`.
- Weights: one fetch of all `WeightEntry`, mapped to `WeighIn(date:kilograms:)`.
- Tests can't run on Linux; CI is the compiler. Test philosophy: write a few tests, mostly integration. Test custom business logic, data transformations and edge cases; don't test framework behaviour, trivial getters or obvious functionality.
</details>
