---
id: 2
group: "iphone-undo"
dependencies: [1]
status: "completed"
created: 2026-12-16
skills:
  - swiftdata
  - swift-testing
complexity_score: 5
execution_profile: "standard-implementation"
---
# HealthStore: report logged entries and apply an undo

## Objective
Make `WatchLogRequest.apply` report the `syncID`s of entries a food request created, and apply `undoFood` by deleting those entries (and any meal they leave empty) through `HealthRecords`.

## Skills Required
SwiftData and Swift Testing.

## Acceptance Criteria
- [ ] Applying a `food` request returns its failure (or none) and the new entries' `syncID`s.
- [ ] Applying `undoFood` with a list of `syncID`s deletes every `FoodEntry` with each one through `HealthRecords.delete(_:in:)` (food tombstones recorded), then deletes each affected meal left with no entries through `HealthRecords.delete(_ meal:in:)`. Entries already gone are skipped without failing. A meal that still has other entries is kept.
- [ ] No `context.save()`, no undo manager: the caller wraps it in `edit(undoManager: nil)`, as today.
- [ ] If plan 83 added a watch payload that logs entries, it reports its entries too.
- [ ] `WatchLoggingTests` cover: a food log reports its `syncID`s; an undo deletes the entry and records a `PendingHealthDeletion` of kind `.food`; it deletes a meal it emptied and keeps one with other foods; an entry moved to another meal is still deleted; an undo of entries already deleted changes nothing and reports no failure.
- [ ] `scripts/mac-vm/run.sh packages` passes (or exits 75; then CI's macOS job runs them).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`Packages/HealthStore/Sources/HealthStore/WatchLogging.swift`, `HealthSyncRecords.swift` (helpers only, unchanged behaviour), `Packages/HealthStore/Tests/HealthStoreTests/WatchLoggingTests.swift`.

## Input Dependencies
Task 1 (the `undoFood` payload).

## Output Artifacts
The new `apply` signature/result used by `WatchLink` (task 3).

## Implementation Notes
<details>
- `FoodEntry.log` returns `(meal, entries)`; read `entry.syncID` from those. `syncID` is set at insertion and never changes, unlike `persistentModelID`.
- Fetch by syncID with `FetchDescriptor<FoodEntry>(predicate: #Predicate { $0.syncID == target })`, as `HealthRecords.deleteAfterHealthDeletion` does for weights. Delete all matches (sync duplicates).
- Collect the meals before deleting entries; after deleting, a meal is empty when `(meal.entries ?? []).allSatisfy(\.isDeleted)` or similar — check how `Meal.moveIn` (QuickLogging.swift) detects an emptied source meal and reuse that approach.
- Keep the existing parameters (`food`, `weight`) and add e.g. `entries syncIDs: [UUID] = []`; return a small struct (e.g. `WatchApplyResult { failure, loggedEntryIDs }`), or keep `@discardableResult` and update callers. Update existing tests to the new return type.
- Test philosophy: write a few tests, mostly integration, against the in-memory store helpers the file already uses. Cover the critical paths and edge cases listed; don't test SwiftData itself.
</details>
