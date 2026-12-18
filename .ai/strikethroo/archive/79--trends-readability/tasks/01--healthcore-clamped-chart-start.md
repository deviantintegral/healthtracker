---
id: 1
group: "healthcore-rules"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swift
  - swift-testing
complexity_score: 4
execution_profile: "standard-implementation"
---
# HealthCore: clamp the charts' start to the first day with data

## Objective
Decide in HealthCore's `TrendReport` which buckets the Trends charts draw, so a history that starts inside the range doesn't leave the charts half empty (finding C10), without changing any number.

## Skills Required
Swift (HealthCore, Foundation only) and Swift Testing on Linux.

## Acceptance Criteria
- [x] `TrendReport.make` accepts an optional first logged day (default `nil`, so existing callers compile) and exposes `visibleBuckets` (a suffix of `buckets`) and the chart start day.
- [x] No clamp when the first day with data (earliest weigh-in or the first logged day, whichever is earlier) is on or before the range's first day, or when there is no data. Calorie goals and Active Energy alone never clamp.
- [x] Clamped start = the bucket holding the first day with data, moved earlier to keep at least 7 days on Month and 4 weeks on 6 Months and Year. Week is never clamped. The minimums are named constants beside `TrendRange`.
- [x] `inspectedBucket`, `bucket(before:)` and `bucket(after:)` use `visibleBuckets`.
- [x] `buckets`, every series and every summary (`calories.summary`, `macros.shares`, `weight.change`) are identical with and without the clamp.
- [x] `cd Packages/HealthCore && swift test` passes, including the new tests.

## Technical Requirements
`Packages/HealthCore/Sources/HealthCore/Trends/TrendReport.swift`, `TrendRange.swift`; tests in `Packages/HealthCore/Tests/HealthCoreTests/` (a new `TrendClampTests.swift` or the existing `TrendInspectionTests.swift`).

## Input Dependencies
None.

## Output Artifacts
`TrendReport.visibleBuckets`, the chart start, the new `make` parameter (used by task 3 and task 5).

## Implementation Notes
<details>
<summary>Details</summary>

- Plan 79, "HealthCore: the clamped chart start" and Plan Clarifications rows on clamping, minimum span and "Does clamping change any number?".
- The earliest weigh-in: `weighIns` already holds all history; convert dates with `LoggedDay(date:timeZone:)` and ignore any after `today`, as `WeightSeries.make` does.
- Minimum span: for daily ranges, the visible start is at most `today.adding(days: -(7 - 1))`; for weekly, at most 4 buckets back (the last 4 buckets). Compute as `min(bucketOfFirstData, bucketAtMinimum)` by index into `buckets`.
- Keep the report `Equatable`; add stored properties rather than recomputing in views. Views will only read them.
- Test philosophy: write a few tests, mostly integration. Test custom business logic and edge cases; don't test framework behaviour or trivial getters. Cover in a handful of tests: history before the range (no clamp); clamp to a weigh-in vs a logged day (earlier wins); goals/activity alone don't clamp; Month 7-day and Year 4-week minimums; weekly history starting mid-week; Week never clamped; inspector stepping stops at the first visible bucket; summaries and `weight.change` equal with and without the first-logged-day input.
</details>
