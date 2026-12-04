---
id: 3
group: "healthstore"
dependencies: [1]
status: "completed"
created: 2026-12-03
skills:
  - swiftdata
complexity_score: 6
complexity_notes: "Restore touches every model plus Health tombstones and sync state; kept as one task because export, restore and the safety backup share one mapping and one test fixture."
---
# HealthStore exporter, restorer and safety backup

## Objective
Map between the SwiftData models and `HealthBackup`, replace all data from a document in one save with rollback, keep a safety backup before every restore, and enforce with a test that every stored attribute is mapped.

## Skills Required
SwiftData.

## Acceptance Criteria
- [ ] `BackupExporter` builds a `HealthBackup` from a `ModelContext`, read-only, with deterministic food identifiers.
- [ ] `BackupRestorer` deletes every synced model, inserts the document's records (goals through `CalorieGoal.set`, activity through `DailyActivityStore.upsert`), keeps sync IDs and versions, records `PendingHealthDeletion` tombstones for app-written records the restore removes, resets the device-local Health query anchors, and leaves the context rolled back if it throws.
- [ ] `BackupService` (a model actor) exports, and restores after writing the current data to a `SafetyBackupStore`; it refuses to restore if the safety backup can't be written. Restoring the safety backup takes a new safety backup first.
- [ ] HealthStore tests: export → restore into an empty store → export again gives an identical document and identical `DaySummary` values; a failed restore leaves data untouched; the safety backup holds the pre-restore data and restoring it brings that data back; the schema completeness test fails for any unmapped entity, attribute or relationship.
- [ ] `swift test --package-path Packages/HealthStore` passes on macOS CI.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
No schema change. HealthStore never imports SwiftUI, UIKit or AppKit.

## Input Dependencies
Task 1.

## Output Artifacts
`Packages/HealthStore/Sources/HealthStore/Backup*.swift`, `SafetyBackupStore`, tests.

## Implementation Notes
<details>

- Test philosophy: write a few tests, mostly integration. Test custom logic, data transformations, edge cases and error conditions; don't test framework behaviour, trivial getters or static configuration. Combine related scenarios.
- Keep `HealthSyncState`'s written versions: `HealthSyncVersion.toWrite` then rewrites a restored record whose version is behind what this device wrote.
- `PendingHealthDeletion` and `HealthSyncState` are excluded from the backup on purpose; list them in the completeness test's exclusions with the reason.
- Fetches include pending changes by default, so the helpers don't see records deleted earlier in the same restore.
</details>
