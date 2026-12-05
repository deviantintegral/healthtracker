---
id: 1
group: "healthstore"
dependencies: []
status: "completed"
created: 2026-12-04
skills:
  - swiftdata
  - swift-testing
complexity_score: 5
---
# Fresh Start erase in HealthStore

## Objective
Add a public, documented HealthStore API that writes a safety copy and empties the store (Active Energy included) with the restore's rules, so the app and plan 25 can reuse it.

## Skills Required
SwiftData (`ModelActor`, deletes, rollback) and Swift Testing.

## Acceptance Criteria
- [ ] `BackupRestorer.eraseAll(removingHealthSamples:in:)` removes foods, recipe ingredients, meals, food entries, app-origin weights, calorie goals and every `DailyActivity`, clears `HealthSyncState.lastSyncDate`, keeps Health-origin weights, earlier tombstones, written versions and anchors, saves once and rolls back on error. It shares the removal code with `replaceAll`, whose `removeAppRecords` gains a tombstone flag (restores always pass true).
- [ ] Tombstones for removed app weights and entries only when `removingHealthSamples` is true.
- [ ] `BackupService.freshStart(removingHealthSamples:)` (no default) writes a safety copy first and throws `safetyBackupFailed` (store unchanged) if it can't.
- [ ] HealthStore tests cover both modes: everything removed, Health weights and earlier tombstones kept, tombstones only in remove mode, last sync date cleared and written versions kept, safety copy written, failure leaves the store unchanged, restoring the copy brings everything back including Active Energy.
- [ ] `swift test --package-path Packages/HealthStore` passes on a Mac VM or CI.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`Packages/HealthStore/Sources/HealthStore/BackupRestorer.swift`, `BackupService.swift`, `Tests/HealthStoreTests/BackupTests.swift`.

## Input Dependencies
None.

## Output Artifacts
`BackupService.freshStart()` and `BackupRestorer.eraseAll(in:)`.

## Implementation Notes
<details>
Implement `eraseAll` as the empty-backup replace plus deleting every `DailyActivity` before the single save, by giving the internal replace an option that removes Active Energy. Don't duplicate removal code.

Test philosophy: write a few tests, mostly integration. Test custom logic, critical workflows, edge cases and error conditions. Don't test framework functionality, trivial CRUD or obvious behaviour. Combine scenarios.
</details>
