---
id: 1
group: "healthcore"
dependencies: []
status: "completed"
created: 2026-12-06
skills:
  - swift
  - swift-testing
complexity_score: 4
execution_profile: "standard-implementation"
---
# Latest weight in the snapshot, the update request and its failures in HealthCore

## Objective
Give `WatchSnapshot` the latest weight's identifier, kilograms, time and editability, add `WatchLogRequest.Payload.updateWeight(id:kilograms:)` with the weight range check, add `WatchLogFailure.weightNotFound` and `.weightNotEditable`, and a helper for the "Last" line's text. All in HealthCore's `Watch/` folder, tested on Linux.

## Skills Required
swift, swift-testing

## Acceptance Criteria
- [x] `WatchSnapshot.latestWeight: LatestWeight?` (`id`, `kilograms`, `timestamp`, `isEditable`) replaces `latestWeightKilograms`. The format version stays 2 (plan 46 bumped it in this unreleased cycle; the plan's rule says the second plan keeps the first's number).
- [x] `WatchLogRequest.Payload.updateWeight(id:kilograms:)`; `validationFailure` returns `.weightOutOfRange` for it like `.weight`. `WatchLogRequest.currentFormatVersion` stays 1.
- [x] `WatchLogFailure.weightNotFound` ("This weight was deleted on your iPhone.") and `.weightNotEditable` ("Weights from Apple Health can't be changed here.").
- [x] A helper makes the "Last" line: "Last: 72.4 kg · Today 7:42", or the date for an earlier day.
- [x] `cd Packages/HealthCore && swift test -Xswiftc -warnings-as-errors` passes with tests for the round trip, validation, messages and the line's text.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Foundation only. Keep `Codable` additions optional so plan 48 can extend the snapshot.

## Input Dependencies
None.

## Output Artifacts
The new types used by HealthStore, `WatchLink` and the watch app.

## Implementation Notes
<details>
Follow the existing `WatchSnapshot`/`WatchLogRequest` style. Tests go in `WatchMessageTests.swift`. Test philosophy: write a few tests, mostly integration; test custom logic and edge cases, not framework behaviour.
</details>
