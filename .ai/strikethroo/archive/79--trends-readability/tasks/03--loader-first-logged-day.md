---
id: 3
group: "loader"
dependencies: [1]
status: "completed"
created: 2026-12-16
skills:
  - swiftdata
complexity_score: 3
execution_profile: "standard-implementation"
---
# HealthStore: pass the first logged day to the report

## Objective
Give `TrendReport.make` the first day any food was logged, so the clamp knows whether history starts inside the range.

## Skills Required
SwiftData fetches in HealthStore.

## Acceptance Criteria
- [x] `TrendLoader.report` fetches the earliest meal that has entries (sorted by `timestamp` ascending; normally the first result) and passes its `loggedDay` as the first logged day; `nil` when there are none.
- [x] `TrendLoaderTests` gains one test: a meal before the range gives an unclamped report; a first meal inside a 6 Months range gives `visibleBuckets` starting at its week.
- [x] `scripts/mac-vm/run.sh packages` passes (exit 75 means no VM: leave to CI).

## Technical Requirements
`Packages/HealthStore/Sources/HealthStore/TrendLoader.swift`, `Packages/HealthStore/Tests/HealthStoreTests/TrendLoaderTests.swift`. Read-only; no `edit(undoManager:)` needed.

## Input Dependencies
Task 1's `make` parameter and `visibleBuckets`.

## Output Artifacts
A loader whose reports carry the clamp; used by Trends and (unchanged numbers) Siri.

## Implementation Notes
<details>
<summary>Details</summary>

- Use a `FetchDescriptor<Meal>` with `sortBy: [SortDescriptor(\.timestamp)]` and a small `fetchLimit`, skipping meals with no entries (empty meals are normally never stored, but sync can leave one). If none of the first few have entries, fall back to a full sorted fetch, or accept `nil`; document the choice.
- Do the fetch in both branches of `report` (the empty-days early return can pass `nil`).
- Test philosophy: write a few tests, mostly integration. Test custom business logic and integration points; don't test framework behaviour.
</details>
