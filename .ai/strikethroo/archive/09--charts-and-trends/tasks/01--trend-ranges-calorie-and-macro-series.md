---
id: 1
group: "aggregation"
dependencies: []
status: "completed"
created: 2026-12-03
skills:
  - swift
  - unit-testing
complexity_score: 6
complexity_notes: "Ranges, weekly buckets, calorie and macro series share the bucket and today-exclusion rules, so they are kept together; the weight trend is split out into task 2."
---
# Trend ranges, calorie series and macro series in HealthCore

## Objective
Add the Foundation-only range model (Week, Month, 6 Months, Year with day and week buckets) and the calorie and macro series with their range summaries and selection lookups, with Linux tests.

## Skills Required
Swift (pure value types), unit testing with Swift Testing.

## Acceptance Criteria
- [x] `TrendRange` has Week (7 days), Month (last 30 days), 6 Months (26 weekly buckets) and Year (52 weekly buckets), all ending on the given `today`. Weekly buckets start on a `firstWeekday` parameter (1 = Sunday … 7 = Saturday) and the last bucket is the current, partial week.
- [x] Calorie series: per bucket, eaten kcal (nil when nothing logged), budget (goal + Active Energy, activity 0 when missing, nil without a goal) and goal. Weekly buckets average eaten over logged days and budget/goal over days with a goal.
- [x] Calorie summary: average eaten per logged day, average budget, on-budget days out of logged days with a goal.
- [x] Macro series: protein, carbohydrate and fat grams per bucket, averaged over logged days, with an incomplete flag per macro; range shares from 4/4/9 kcal per gram that add up to 100 %.
- [x] Today is drawn (its daily point exists) but excluded from every average, the macro shares and the on-budget count, including the current week's bucket average.
- [x] A lookup returns the bucket (and its values) containing a given day, for the selection label.
- [x] `cd Packages/HealthCore && swift test` exits 0, with tests for: day and week lists (a week crossing a year boundary, a Monday-first week), averages skipping unlogged days, budget with and without goal or activity, goal change mid-range, weekly buckets, macro grams, incomplete flags and shares, and today's exclusion.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Foundation only (CLAUDE.md). All types `Sendable` and `Equatable`. Reuse `LoggedDay`, `DailyNutritionTotal`, `GoalRecord` and `CalorieGoalSelector`. Values stay metric (kcal, g).

## Input Dependencies
None. Uses plan 3's `Daily` types.

## Output Artifacts
`TrendRange`, `TrendBucket`, `TrendDayInput`, calorie and macro series types used by task 2's combined report, task 3's loader and task 4's charts.

## Implementation Notes
<details>

- New files under `Packages/HealthCore/Sources/HealthCore/Trends/`.
- Add `LoggedDay.weekday` (Gregorian, 1 = Sunday) and `LoggedDay.days(to:)` (whole days between two days) computed in UTC so DST never matters.
- `TrendRange: String, CaseIterable, Codable, Sendable, Identifiable` with `title`, `isWeekly`, `buckets(endingOn:firstWeekday:) -> [TrendBucket]` and `days(...)`. A `TrendBucket` has `start` and `end` (`LoggedDay`, inclusive) and its `days`; for daily ranges a bucket is one day. The week containing a day starts `(weekday - firstWeekday + 7) % 7` days earlier.
- `TrendDayInput(day:nutrition:goalKilocalories:activeKilocalories:)`; `nutrition == nil` means nothing logged. Provide `TrendDayInput.make(days:entries:goals:activity:)` that builds inputs from per-day entry nutrients, goal records (via `CalorieGoalSelector`) and per-day Active Energy.
- Calorie rules: a day's eaten kcal is `nutrition.totals[.energy] ?? 0` when logged. Budget = goal + (active ?? 0). Averages and counts skip `today`.
- Macro rules: a logged day with no value for a macro counts it as 0 g and flags it incomplete; `DailyNutritionTotal.incomplete` also flags it. Shares: sum of grams × kcal/g over logged days (not today), divided by the three macros' combined energy; nil when that energy is 0.
- Test philosophy: write a few tests, mostly integration. Test custom business logic, data transformations and edge cases; don't test framework behaviour, trivial getters or obvious functionality. Combine related scenarios into one test where possible.
</details>
