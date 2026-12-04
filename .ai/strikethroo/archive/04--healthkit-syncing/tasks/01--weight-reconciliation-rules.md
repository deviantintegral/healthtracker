---
id: 1
group: "reconciliation"
dependencies: []
status: "completed"
created: 2026-12-03
skills:
  - swift
  - unit-testing
complexity_score: 6
complexity_notes: "Two sync directions plus tombstones and duplicate merging in one rule set; kept together because they share the snapshot and action types and must agree on own-sample recognition."
---
# Weight reconciliation rules and shared sync types in HealthCore

## Objective
Add the Foundation-only value types every sync rule shares, and the weight reconciliation rules for both directions, with Linux tests.

## Skills Required
Swift (pure value types and functions), unit testing with Swift Testing.

## Acceptance Criteria
- [x] `Packages/HealthCore/Sources/HealthCore/HealthSync/` holds the shared types: a sync identifier namespace, the app's sync metadata (identifier and version), a Health sample snapshot, a pending-deletion (tombstone) snapshot and an action enum.
- [x] Health → app: samples not from this app produce an upsert keyed by the sample UUID; a reported deletion of such a sample produces a delete of the matching entry; two app entries with the same sample UUID produce a merge that keeps one deterministic winner.
- [x] App → Health: an app-origin entry whose version is newer than the last written version produces a write; a tombstone produces a delete by sync identifier; Health-origin entries never produce any app → Health action.
- [x] Own samples (sync identifier in the app's namespace) are never imported as new entries.
- [x] `cd Packages/HealthCore && swift test` exits 0 and the new tests cover each rule above.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Foundation only; no HealthKit, SwiftData or UI imports (CLAUDE.md). Swift 6 strict concurrency: all types `Sendable`, `Equatable`.

## Input Dependencies
None. Uses plan 3's HealthCore conventions.

## Output Artifacts
Shared sync types and `WeightReconciler` (or equivalent) used by task 2 (food and activity rules), task 5 (gateway value types) and task 6 (engine).

## Implementation Notes
<details>

- Sync identifier: `"ca.furrypaws.healthtracker." + kind + "." + uuid.uuidString` where kind is `weight` or `food`. Provide `HealthSyncIdentifier.make(kind:id:)` and `parse(_:) -> (kind, UUID)?`; "own sample" means `parse` succeeds.
- Snapshot types (suggested names):
  - `HealthSampleSnapshot { sampleUUID: UUID; syncIdentifier: String?; syncVersion: Int?; date: Date; value: Double; sourceName: String }`.
  - `AppWeightSnapshot { id: UUID; origin: .app | .health(sampleUUID: UUID, sourceName: String); version: Int; lastWrittenVersion: Int?; date: Date; kilograms: Double }`. Where `lastWrittenVersion` lives is task 3's decision; the rule just receives it.
  - `HealthTombstone { syncIdentifier: String; kind }`.
- Actions: `enum WeightAction { upsertFromHealth(HealthSampleSnapshot), deleteImported(sampleUUID), mergeDuplicates(keep: UUID, remove: [UUID]), writeToHealth(AppWeightSnapshot), deleteFromHealth(syncIdentifier) }`.
- Functions: `reconcileIncoming(added: [HealthSampleSnapshot], deletedSampleUUIDs: [UUID], appEntries: [AppWeightSnapshot]) -> [WeightAction]` and `reconcileOutgoing(appEntries:, tombstones:) -> [WeightAction]`. Deterministic winner for merges: the lowest `id.uuidString` (document it).
- A deletion reported for an own sample is ignored on the incoming side (the app already deleted it or will rewrite it).
- Tests (follow "write a few tests, mostly integration"): one suite per direction with table-style cases; cover own-sample skip, version rewrite (version 3 vs last written 2 → write; equal → nothing), tombstone delete, Health-origin entries untouched outgoing, duplicate merge. Don't test trivial initialisers.
</details>
