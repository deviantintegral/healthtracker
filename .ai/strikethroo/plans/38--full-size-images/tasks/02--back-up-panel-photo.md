---
id: 2
group: "storage"
dependencies: [1]
status: "completed"
created: 2026-12-06
skills:
  - swift-codable
  - swift-testing
complexity_score: 5
execution_profile: "demanding"
---
# Back up the panel photo

## Objective
Carry `Food.panelPhotoData` in backups as `HealthBackup.Food.panelPhoto`, a JPEG archive entry `photos/food-<n>-panel.jpg` in the version-2 `.htbackup` zip (plan 36's naming), and base64 in version-1 JSON decoding, without bumping `currentFormatVersion`.

## Skills Required
Codable backup format in HealthCore (Linux-tested); SwiftData mapping in HealthStore.

## Acceptance Criteria
- [x] `HealthBackup.Food.panelPhoto: Data?` (init parameter defaulted to nil, decoded leniently like `thumbnail`) in `Packages/HealthCore/Sources/HealthCore/Backup/HealthBackup.swift`.
- [x] `HealthBackupCodec` writes a food's panel as `photos/<foodname>-panel.jpg` (e.g. `photos/food-12-panel.jpg`, using the same per-food name as its thumbnail, assigned for any food with a thumbnail *or* a panel) and reads it back. Version 1 JSON carries it as base64 like `thumbnail`.
- [x] `BackupExporter` maps `food.panelPhotoData` → `panelPhoto`; `BackupRestorer` maps it back (next to `thumbnail`, line ~161).
- [x] `BackupTests.theBackupCoversEveryStoredProperty` lists `panelPhotoData`; a round-trip test restores a food's panel from an archive.
- [x] HealthCore tests: panel present (archive entry name and round trip), absent in older files/fixtures, lenient on a bad value. Committed fixtures keep passing.
- [x] `docs/backup-format.md`: `panelPhoto` on the Food record (the scanned nutrition panel, a JPEG, absent for recipes, for foods saved before this change and in older files), the `photos/food-<n>-panel.jpg` entry, and that `thumbnail` is up to 1024 px for photos saved after this change.
- [x] Verification: `cd Packages/HealthCore && swift test` passes on Linux; HealthStore `BackupTests` pass on a Mac VM or CI.

## Technical Requirements
Follow #180's code in `HealthBackupCodec.swift` (photo entry naming, `field:` paths like `foods/\(index)/panelPhoto`, the safe/duplicate name handling). Adding an optional field does not bump `currentFormatVersion`.

## Input Dependencies
Task 1's `Food.panelPhotoData`.

## Output Artifacts
Backup support for the panel photo.

## Implementation Notes
<details>
- Read `HealthBackupCodec.swift` fully first: the archive is encoded by replacing photo `Data` with a path string in the JSON, and decoding resolves the path back to data. Find how `thumbnail` is replaced (field paths `foods/<i>/thumbnail`) and add `panelPhoto` alongside, in both directions. The `foodNames` helper currently filters foods with a thumbnail; change it to foods with a thumbnail or panel.
- Look at `Packages/HealthCore/Tests` for the existing archive tests of #180 and extend them rather than writing a new suite.
- Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases; do not test framework functionality, trivial getters/setters or obvious code. Combine related scenarios.
- HealthStore tests run only on a Mac: `scripts/mac-vm/run.sh sh swift test --package-path Packages/HealthStore --filter Backup` (exit 75 = no VM free; leave it to CI).
- Commit as `feat(backup): …` with the brief's trailers.
</details>
