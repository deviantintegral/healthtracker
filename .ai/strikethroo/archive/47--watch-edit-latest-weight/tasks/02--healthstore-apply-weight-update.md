---
id: 2
group: "healthstore"
dependencies: [1]
status: "completed"
created: 2026-12-06
skills:
  - swiftdata
  - swift-testing
complexity_score: 5
execution_profile: "demanding"
---
# Fill the latest weight and apply updateWeight in HealthStore

## Objective
`WatchSnapshotStore.snapshot` fills `latestWeight` (identifier via the existing `identifier` closure, `isEditable` when `origin == .app`), and `WatchLogRequest.apply` gains a `weight: PersistentIdentifier?` parameter that updates the weight's kilograms through `WeightEntry.update`.

## Skills Required
swiftdata, swift-testing

## Acceptance Criteria
- [x] `apply(food:weight:timeZone:in:)`: `updateWeight` returns `.weightNotFound` for a nil or missing weight, `.weightNotEditable` when `update` throws `HealthRecordError.readOnly`, and otherwise calls `WeightEntry.update(kilograms:)` only (timestamp and note unchanged, sync version bumped).
- [x] HealthStore tests cover the snapshot field (app and Health origin), apply, a missing weight, a Health-origin weight, an unchanged timestamp and note, and an idempotent repeat through the ledger.
- [x] `scripts/mac-vm/run.sh packages` passes (or CI's HealthStore job).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftData, HealthStore's `HealthSyncRecords.swift` helpers. No direct property writes.

## Input Dependencies
Task 1.

## Output Artifacts
The `apply` signature `WatchLink` calls.

## Implementation Notes
<details>
Tests go in `WatchLoggingTests.swift`. Test philosophy: write a few tests, mostly integration; cover the critical path and error conditions, not trivial getters.
</details>
