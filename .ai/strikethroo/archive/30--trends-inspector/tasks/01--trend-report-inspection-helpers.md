---
id: 1
group: "healthcore"
dependencies: []
status: "completed"
created: 2026-12-06
skills:
  - swift
  - swift-testing
complexity_score: 3
execution_profile: "standard-implementation"
---
# TrendReport inspection helpers

## Objective
Add the rules the Trends inspector needs to `TrendReport` in HealthCore: which bucket it shows (the clicked one, else the latest) and the buckets before and after it, so Previous and Next step through `report.buckets`.

## Skills Required
Swift (Foundation-only HealthCore) and Swift Testing on Linux.

## Acceptance Criteria
- [ ] `TrendReport.inspectedBucket(_ selected: TrendBucket?) -> TrendBucket?` returns `selected` when it is one of `buckets`, else the latest bucket (nil only with no buckets).
- [ ] `TrendReport.bucket(before:)` and `bucket(after:)` return the neighbouring bucket, or nil at either end or for a bucket outside the range.
- [ ] Linux tests cover day and week ranges, both ends, and a selection from another range.
- [ ] `cd Packages/HealthCore && swift test` passes.

## Technical Requirements
`Packages/HealthCore/Sources/HealthCore/Trends/TrendReport.swift`; tests in `Packages/HealthCore/Tests/HealthCoreTests/`.

## Input Dependencies
None.

## Output Artifacts
Public `TrendReport` methods used by the Trends inspector and its menu commands.

## Implementation Notes
<details>
Keep HealthCore Foundation-only. Write the failing test first. Test philosophy: "write a few tests, mostly integration"; test custom logic and edge cases only, not trivial getters.
</details>
