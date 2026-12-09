---
id: 5
group: "iphone-link"
dependencies: [1]
status: "completed"
created: 2026-12-09
skills:
  - watchconnectivity
  - swift
complexity_score: 4
execution_profile: "standard-implementation"
---
# iPhone: push complication updates when the figures change

## Objective
In `HealthTracker/Watch/WatchLink.swift`, after sending the application context as today, also send the snapshot with `transferCurrentComplicationUserInfo` when the watch has an active complication and the complication's figures changed since the last complication push, within watchOS's daily budget.

## Skills Required
WatchConnectivity on iOS, Swift.

## Acceptance Criteria
- [ ] `sendSnapshot()` keeps calling `updateApplicationContext` unchanged.
- [ ] When `session.isComplicationEnabled`, `WatchComplication.needsPush(snapshot, lastPushed:)` is true and `session.remainingComplicationUserInfoTransfers > 0`, it calls `session.transferCurrentComplicationUserInfo([WatchMessageKey.snapshot: data])` and records the pushed figures. With 0 transfers left it sends nothing extra (the application context still goes).
- [ ] The decision itself is HealthCore's (task 1); `WatchLink` only wires it.
- [ ] Compiles warning-free (`scripts/mac-vm/run.sh build`; exit 75: record and move on).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Read the whole of `WatchLink.swift` first (`snapshotData(units:)`, `sendSnapshot()`, `sentUnits`, `logger`).
- The last pushed figures are in memory; resetting on launch only costs one extra push.

## Input Dependencies
Task 1 (`WatchComplication.Figures`, `needsPush`).

## Output Artifacts
The iPhone side of the complication refresh.

## Implementation Notes
<details>
- `snapshotData(units:)` returns encoded `Data`; to decide, either refactor it to return the snapshot too or decode the data with `WatchSnapshot.decode`. Prefer the refactor if it's small.
- Log a debug line when the budget is exhausted so it's diagnosable.
</details>
