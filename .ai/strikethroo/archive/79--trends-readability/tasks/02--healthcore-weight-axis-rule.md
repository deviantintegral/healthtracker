---
id: 2
group: "healthcore-rules"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swift
  - swift-testing
complexity_score: 3
execution_profile: "standard-implementation"
---
# HealthCore: weight chart y-axis rule by range

## Objective
Make `WeightSeries`' y-axis rule show detail on Week and Month and the full gap to the Goal Weight on 6 Months and Year (finding C9), and say which edge a left-out goal lies beyond.

## Skills Required
Swift (HealthCore) and Swift Testing on Linux.

## Acceptance Criteria
- [x] Weekly ranges: the range spans readings, trend and goal with the existing margin (today's behaviour).
- [x] Daily ranges: the range fits readings and trend (same margin) and includes the goal only when the span with it is at most twice the data's span, the data's span counted as at least 1 kg. Otherwise the goal is left out and the series reports the edge (above or below).
- [x] Without a goal, the result is as today (the view fits the data).
- [x] `WeightGoalTextTests`' axis cases are updated, and new cases cover: near goal on Month (included), far goal below and above on Month (left out, correct edge), any goal on Year (included), a single weigh-in, no goal.
- [x] `cd Packages/HealthCore && swift test` passes.

## Technical Requirements
`Packages/HealthCore/Sources/HealthCore/Trends/WeightTrend.swift` (`chartRangeKilograms` and a new edge value, e.g. an enum `WeightGoalEdge { case above, below }`); tests in `WeightGoalTextTests.swift` or `WeightTrendTests.swift`.

## Input Dependencies
None.

## Output Artifacts
The range-aware axis range in kg and the goal edge, read by task 5.

## Implementation Notes
<details>
<summary>Details</summary>

- Plan 79, "HealthCore: the weight chart's y-axis" and the "exact y-axis rule" and "unit" clarification rows. Work in kg; the view converts.
- Granularity: the series is built from buckets; store whether they are weekly (e.g. from `buckets.first?.isWeek`) when `make` runs.
- Update the doc comment on `goalKilograms` ("The chart's y-axis always includes it") to describe the new rule.
- Example check: weigh-ins 82 → 79 kg on Month with a 75 kg goal: data span 3, span with goal 7 > 6, so left out, edge below (this matches the WeightGoal UI seed).
- Test philosophy: write a few tests, mostly integration. Test custom business logic and edge cases; don't test framework behaviour or trivial getters.
</details>
