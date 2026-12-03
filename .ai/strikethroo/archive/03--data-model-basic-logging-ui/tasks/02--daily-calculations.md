---
id: 2
group: "healthcore"
dependencies: [1]
status: "completed"
created: 2026-12-03
skills:
  - swift
  - swift-testing
complexity_score: 4
---
# Daily totals, goal selection, remaining calories and meal-type defaults

## Objective
Add HealthCore's daily calculations: the logged-day key (local day in the meal's recorded time zone), grouping and summing entry snapshots with incomplete-nutrient reporting, the goal in effect for a day, remaining calories, and the meal-type default by time of day.

## Skills Required
swift, swift-testing.

## Acceptance Criteria
- [x] `LoggedDay` (year, month, day; Hashable, Comparable, Codable) and `LoggedDay(date:timeZone:)` using a Gregorian calendar in that zone.
- [x] `DailyNutrition.total(of: [NutrientValues])` returns totals plus the set of nutrients unknown for at least one entry (`incomplete`).
- [x] `CalorieGoalSelector.goal(for day:, in goals: [(effectiveFrom: LoggedDay, kilocalories: Double)])` returns the goal with the latest effective day on or before `day`, or nil.
- [x] `RemainingCalories.compute(goal:eaten:active:)` returns `.noGoal` without a goal, otherwise `goal − eaten + (active ?? 0)`.
- [x] `MealType` (breakfast, lunch, dinner, snack; String raw values, Codable) with `MealType.default(forHour:)`: 04:00–10:59 breakfast, 11:00–14:59 lunch, 17:00–20:59 dinner, otherwise snack. Documented in code.
- [x] Linux tests cover: grouping across time zones and a DST transition; totals with missing nutrients; goal selection (before first goal, on the effective day, between goals); remaining with and without goal/activity; meal-type defaults at each boundary hour.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Foundation only. Files under `Packages/HealthCore/Sources/HealthCore/Daily/`.

## Input Dependencies
Task 01 (`NutrientValues`, `Nutrient`).

## Output Artifacts
Used by HealthStore query helpers (task 04) and the Today/Log UI.

## Implementation Notes
<details>
Test philosophy, "write a few tests, mostly integration": test custom logic, critical transformations and edge cases; skip trivial getters and framework behaviour; combine related scenarios.

- Goals are stored with an effective-from date; the HealthStore layer maps them to `LoggedDay` in the current zone before calling the selector.
- `RemainingCalories` result: `enum RemainingCalories: Equatable { case noGoal; case value(Double) }` with fields for the inputs if useful to the UI.
</details>
