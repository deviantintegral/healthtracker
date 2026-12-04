---
id: 2
group: "aggregation"
dependencies: [1]
status: "completed"
created: 2026-12-03
skills:
  - swift
  - unit-testing
complexity_score: 4
---
# Weight trend and combined trend report in HealthCore

## Objective
Add the time-weighted exponentially smoothed weight trend and a single `TrendReport` that combines the weight, calorie and macro series for a range.

## Skills Required
Swift (numeric algorithms), unit testing with Swift Testing.

## Acceptance Criteria
- [x] Weigh-ins are averaged per day (in a given time zone), then smoothed with factor 0.1 per day: after a gap of `d` days the new day's weight is `1 − 0.9^d`.
- [x] The trend is seeded from all history before the range; the range's first trend point is the trend in effect at the range start when earlier history exists.
- [x] Daily ranges list every raw weigh-in and the trend at each weigh-in day; weekly ranges give the mean of each week's weigh-ins and the trend at the last day of the week (today for the current week).
- [x] Summary: the trend's change from range start (or its first point in the range when history is shorter) to today; flags for "no weights at all" and "no weights in this range". Today's weigh-ins are included.
- [x] `TrendReport` combines range, buckets, calories, macros and weight, and offers the selection lookup for a day.
- [x] `cd Packages/HealthCore && swift test` exits 0 with tests for one weigh-in, several weigh-ins in a day, multi-day gaps, seeding from earlier history and weekly buckets.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Foundation only. Values in kg.

## Input Dependencies
Task 1's `TrendRange`, `TrendBucket` and series types.

## Output Artifacts
`WeightTrend`, `WeighIn`, `TrendReport` used by task 3 (loader) and task 4 (charts).

## Implementation Notes
<details>

- File `Packages/HealthCore/Sources/HealthCore/Trends/WeightTrend.swift` and `TrendReport.swift`.
- Smoothing: `trend₀ = mean₀`; for each later day `trend += (1 − 0.9^d) × (mean − trend)`.
- "Trend at day X" is the last smoothed value on or before X; nil when there's no weigh-in yet.
- Test philosophy: write a few tests, mostly integration. Test custom business logic, data transformations and edge cases; don't test framework behaviour, trivial getters or obvious functionality. Combine related scenarios into one test where possible.
</details>
