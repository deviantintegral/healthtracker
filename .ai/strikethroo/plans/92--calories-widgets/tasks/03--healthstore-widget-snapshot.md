---
id: 3
group: "healthstore"
dependencies: [1]
status: "completed"
created: 2026-12-29
skills:
  - swift
  - swiftdata
complexity_score: 3
execution_profile: "standard-implementation"
---
# HealthStore: build the widget snapshot

## Objective
Build a `WidgetSnapshot` from `DaySummary.load`, the function Today uses.

## Skills Required
swift, swiftdata

## Acceptance Criteria
- [x] `WidgetSnapshotStore.snapshot(…)` returns the day's figures and macros without writing anything.
- [x] A package test compares it with `DaySummary` for Active Energy, incomplete and unlisted macros, and no goal; CI's macOS job runs it and passes.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`Packages/HealthStore/Sources/HealthStore/WidgetSnapshotStore.swift` and `WidgetSnapshotStoreTests.swift`. No UI frameworks.

## Input Dependencies
Task 1's `WidgetSnapshot`.

## Output Artifacts
The builder task 4 calls.

## Implementation Notes
<details>
Follow `WatchSnapshotStore` and `WatchLoggingTests`. Write a few tests, mostly integration. Test custom logic, critical paths, edge cases, error conditions and integration points. Don't test framework or library behaviour, trivial accessors or static configuration. Combine related scenarios in one test.
</details>
