---
id: 3
group: "healthstore"
dependencies: [2]
status: "completed"
created: 2026-12-05
skills:
  - swift
  - swiftdata
complexity_score: 3
execution_profile: "standard-implementation"
---
# Safety backups as .htbackup alongside legacy .json

## Objective
`SafetyBackupStore` writes `Safety Backup <stamp>.htbackup`, lists and prunes `.json` and `.htbackup` copies together by timestamp, and decodes both.

## Skills Required
swift, swiftdata

## Acceptance Criteria
- [x] New safety copies use the `htbackup` extension. `files()` includes both extensions, sorted newest first by stamp (file name without extension), and pruning keeps the newest `limit` across both.
- [x] The new-name loop compares stamps, not whole file names, so `.json` and `.htbackup` copies order correctly.
- [x] HealthStore tests: existing backup round trips go through the archive (thumbnails and pending-scan photos survive); a store holding only `.json` safety copies lists and restores them; a mix of both lists in order and prunes to five.
- [x] `scripts/mac-vm/run.sh packages` (or CI) passes the HealthStore tests with no warnings.

## Technical Requirements
HealthStore only; `BackupExporter` and `BackupRestorer` mapping untouched.

## Input Dependencies
Task 2 (encode returns archive bytes; decode reads both).

## Output Artifacts
Updated `Packages/HealthStore/Sources/HealthStore/BackupService.swift` and `Packages/HealthStore/Tests/HealthStoreTests/BackupTests.swift`.

## Implementation Notes
<details>
Stamp is the last path component minus the prefix, with `deletingPathExtension`. Sort by stamp descending, ties by extension (htbackup first). For legacy `.json` copies in tests, JSON-encode a `HealthBackup` with `formatVersion = 1` using the codec's v1 settings (it is plain Codable with base64 photos), or expose a test-only v1 encoder from HealthCore if task 2 provided one. HealthStore can't build on Linux: run `scripts/mac-vm/run.sh packages` (exit 75 means no VM; then rely on CI).

Test philosophy: write a few tests, mostly integration. Test custom logic, edge cases and error conditions; don't test framework behaviour; combine related scenarios.
</details>
