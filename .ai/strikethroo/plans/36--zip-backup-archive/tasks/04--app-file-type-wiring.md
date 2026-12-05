---
id: 4
group: "app"
dependencies: [2]
status: "in-progress"
created: 2026-12-05
skills:
  - swiftui
  - uniform-type-identifiers
complexity_score: 4
execution_profile: "standard-implementation"
---
# Declare .htbackup and use it for export and restore

## Objective
Declare the `ca.furrypaws.healthtracker.backup` type and document type in `HealthTracker/Info.plist`, and make export, restore and the UI-test folder use `.htbackup` while restore still accepts `.json`.

## Skills Required
swiftui, uniform-type-identifiers

## Acceptance Criteria
- [x] `Info.plist`: `UTExportedTypeDeclarations` (identifier `ca.furrypaws.healthtracker.backup`, extension `htbackup`, conforms to `public.zip-archive` and `public.data`, description "HealthTracker Backup"); `CFBundleDocumentTypes` for it (role Viewer, `LSHandlerRank` Owner, name "HealthTracker Backup"); `LSSupportsOpeningDocumentsInPlace` NO.
- [x] `UTType.healthTrackerBackup` (exported) in the app target; `BackupFile` uses it; `fileExporter` uses it; the restore `fileImporter` allows `[.healthTrackerBackup, .json]`.
- [x] `BackupFiles.writeBackup` uses `htbackup`; `newestBackup` looks for `htbackup`.
- [x] Not-a-backup message: "“\(name)” isn’t a HealthTracker backup. Choose a backup saved with Export Backup (a .htbackup file, or .json from an earlier version)."
- [ ] `BackupUITests` export and restore still pass, and attach a screenshot of the export confirmation naming the `.htbackup` file on iOS and macOS.
- [ ] Warning-free build; targeted `BackupUITests` pass on the Mac VM (`scripts/mac-vm/run.sh macos -only-testing:HealthTrackerUITests/BackupUITests`, and `ios`), or in CI if no VM is free.

## Technical Requirements
`project.yml` already points at `HealthTracker/Info.plist`; don't change it. Never commit `.xcodeproj`.

## Input Dependencies
Task 2 (`HealthBackupCodec.encode` returns archive bytes).

## Output Artifacts
`HealthTracker/Info.plist`, `HealthTracker/Backup/BackupFiles.swift`, `HealthTracker/Backup/BackupFlow.swift`, `HealthTrackerUITests/BackupUITests.swift`.

## Implementation Notes
<details>
`extension UTType { static let healthTrackerBackup = UTType(exportedAs: "ca.furrypaws.healthtracker.backup", conformingTo: .zip) }`. Check whether other targets share this Info.plist (`grep -n Info.plist project.yml`). Check BackupUITests for assertions on `.json` names. UI tests: use shared helpers (`scroll(to:in:)`, `waitUntilSettled`, the wait helpers), never swipe or sleep.

Test philosophy: write a few tests, mostly integration. Test custom logic, edge cases and error conditions; don't test framework behaviour; combine related scenarios.
</details>
