---
id: 6
group: "healthsync"
dependencies: [4, 5]
status: "completed"
created: 2026-12-03
skills:
  - swift-concurrency
  - swiftdata
complexity_score: 7
complexity_notes: "The engine is the integration point of rules, store and gateway; its tests are what prove backfill, retry idempotency and partial authorization, so they stay in the same task."
---
# HealthSync engine and its tests against the fake gateway

## Objective
Implement the actor that runs one sync pass (weights both ways, food writes, Active Energy import, tombstones) and test it end to end against `FakeHealthGateway` and an in-memory store.

## Skills Required
Swift concurrency (actors, ModelActor), SwiftData.

## Acceptance Criteria
- [x] `HealthSyncEngine` is an actor (or `@ModelActor`) whose `run()` serialises passes: load anchors from `HealthSyncState`, query changes (all history when no anchor), apply task 1/2's actions to SwiftData and the gateway, process and remove tombstones, record `lastWrittenHealthVersion`, then save anchors and the last sync date.
- [x] Types the user hasn't authorised are skipped without failing the pass.
- [x] Tests (CI, `swift test --package-path Packages/HealthSync`) cover: first-run backfill of weights and Active Energy; an incremental run that imports only new samples and applies a Health deletion; an app weight edit producing a rewrite with a higher version and no duplicate in the fake; a pass interrupted after Health writes but before saving anchors and versions, re-run with no duplicates; partial authorization; and the contents of a written food correlation (mapped nutrients, food name, meal time, sync identifier and version).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Uses task 4's helpers for every store write. Errors are reported in a `SyncResult` (counts, skipped types, error) for the Settings UI.

## Input Dependencies
Tasks 4 and 5.

## Output Artifacts
`HealthSyncEngine` used by the app coordinator (task 8).

## Implementation Notes
<details>

- Use a `ModelContext` created on the engine's own executor (`@ModelActor`) from the shared container; save once per pass section.
- Interrupted-run test: give the fake a "fail after N writes" switch; run, expect a thrown error, then run again with the switch off and assert the fake holds exactly one sample per sync identifier at the latest version.
- Ordering inside a pass: tombstones → outgoing writes → incoming weights → Active Energy. Outgoing before incoming means own samples come back via the anchor and are recognised and skipped.
- Expose progress (e.g. `AsyncStream<Progress>` or a callback) for the first backfill so Settings can show it.
- Tests per the test philosophy ("write a few tests, mostly integration"): scenario tests through the public `run()`, not tests of private steps.
</details>
