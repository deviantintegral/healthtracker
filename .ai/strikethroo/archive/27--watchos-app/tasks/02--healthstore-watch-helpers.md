---
id: 2
group: "iphone"
dependencies: [1]
status: "completed"
created: 2026-12-05
skills:
  - swiftdata
  - unit-testing
complexity_score: 4
---
# HealthStore watch helpers

## Objective
Add the HealthStore side: build a `WatchSnapshot` from the store, and apply a food or weight request (food by `PersistentIdentifier`, amount, tap time) through `SpokenLogTarget` with `FoodEntry.log`, and `WeightEntry.log`. No WatchConnectivity.

## Skills Required
SwiftData, Swift Testing.

## Acceptance Criteria
- [ ] HealthStore tests cover: a food request logged into the right meal at the tap time, a deleted food, an amount that no longer fits, a weight request saved as an app-origin `WeightEntry` at the tap time, an out-of-range weight rejected, and the snapshot's totals, foods and last weight.
- [ ] `swift test --package-path Packages/HealthStore -Xswiftc -warnings-as-errors` passes on the Mac VM.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Uses `DaySummary`, `Food.favorites`, `Food.recents`, `Food.suggestedAmount`, `WeightEntry.newestFirst`.

## Input Dependencies
Task 1.

## Output Artifacts
`HealthStore/WatchLogging.swift`, used by task 3.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration, against an in-memory container; cover the critical paths and error conditions only. Nothing here saves: the caller wraps calls in `edit(undoManager:)`.
</details>
