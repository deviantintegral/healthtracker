---
id: 4
group: "backup"
dependencies: [3]
status: "completed"
created: 2026-12-05
skills:
  - swift
  - swiftdata
complexity_score: 4
---
# Backup: barcode and pending scans

## Objective
Extend HealthBackup with an optional `Food.barcode` and an optional list of pending scans (photos base64), map them in BackupExporter and BackupRestorer, update docs/backup-format.md, and list the new properties in `BackupTests.theBackupCoversEveryStoredProperty`.

## Skills Required
swift, swiftdata

## Acceptance Criteria
- [ ] `currentFormatVersion` is unchanged and the committed fixtures still decode (`swift test` in HealthCore).
- [ ] `theBackupCoversEveryStoredProperty` passes on the Mac VM or CI.
- [ ] Pending scans are left out of CSV export.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
HealthCore Backup, HealthStore BackupExporter and BackupRestorer, docs/backup-format.md.

## Input Dependencies
Task 3.

## Output Artifacts
Backup support for the new data.

## Implementation Notes
<details>

A restore replaces pending scans like the other app records; a pending correction relinks to its restored food.

Test philosophy (copied from task generation): write a few tests, mostly integration. Test custom business logic, critical workflows, data transformations, edge cases in core functionality and integration points. Don't test framework behaviour, trivial getters/setters, static configuration or simple CRUD.
</details>
