---
id: 4
group: "healthstore"
dependencies: [3]
status: "completed"
created: 2026-12-03
skills:
  - swiftdata
  - swift-testing
complexity_score: 4
---
# Query helpers, DailyActivity upsert and the day summary

## Objective
Add HealthStore query helpers (a day's meals, foods by search text, weights in a range, the goal for a day, activity for a day), the duplicate-tolerant `DailyActivity` upsert, and a `DaySummary` that combines them with HealthCore's calculations for Today.

## Skills Required
swiftdata, swift-testing.

## Acceptance Criteria
- [x] `FetchDescriptor` helpers: `Meal.on(_ day: LoggedDay)` (meals whose logged day in their own time zone matches), `Food.matching(_ text:)` (name/brand, case-insensitive, sorted by name), `WeightEntry.newestFirst`, `CalorieGoal.all`.
- [x] `DailyActivityStore.upsert(day:timeZone:activeKilocalories:in:)` updates the existing record for the day or inserts one, merges duplicates (keeps the most recently updated, deletes the rest), and `activity(for:in:)` picks the same deterministic winner.
- [x] `DaySummary.load(day:in:)` returns eaten energy, nutrient totals with incomplete set, the goal in effect, active energy (nil when absent) and `RemainingCalories`.
- [x] HealthStore tests cover: meals on a day across time zones; food search; goal in effect; upsert insert/update; duplicate merge; `DaySummary` arithmetic with and without goal/activity.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Files `Packages/HealthStore/Sources/HealthStore/Queries.swift`, `DailyActivityStore.swift`, `DaySummary.swift`.

## Input Dependencies
Task 03.

## Output Artifacts
Used by the Today, Log, Foods and Weight screens and by plan 4's importer.

## Implementation Notes
<details>
Test philosophy, "write a few tests, mostly integration": favour one integration test per helper over per-method tests.

- `Meal.on(day)` can't express "local day in the row's own zone" as a SwiftData predicate. Fetch a ±14 h window around the day's UTC bounds with a predicate, then filter in memory with `LoggedDay(date:timeZone:)`.
- Goals map to `LoggedDay` in the current time zone for selection.
</details>
