---
id: 3
group: "persistence"
dependencies: [2]
status: "completed"
created: 2026-12-29
skills:
  - swiftdata
  - swift-testing
complexity_score: 6
execution_profile: "demanding"
---
# Back up and restore nutrient goals in format version 4

## Objective
Carry the goals through backup, restore and Fresh Start (plan: "Backup, restore and Fresh Start").

## Skills Required
swiftdata, swift-testing

## Acceptance Criteria
- [x] `HealthBackup.nutrientGoals` is an optional array of `NutrientGoal` records (`nutrient`, `amount`, `cleared`, `effectiveFrom`, `timeZone`, `createdAt`, `updatedAt`). `currentFormatVersion` is 4.
- [x] A damaged amount is skipped and counted, never read as cleared. Versions 1, 2 and 3 fixtures pass, and `backup-v4.htbackup` is committed and re-encodes to its own bytes.
- [x] The exporter and restorer map every attribute, unknown nutrients and cleared goals included. `BackupTests.theBackupCoversEveryStoredProperty` lists them.
- [x] Settings' backup section counts a nutrient goal as data. The restore warning and Fresh Start list say "goals".
- [x] `docs/backup-format.md` describes version 4.
- [x] `swift test` in `Packages/HealthCore` passes.

## Technical Requirements
AGENTS.md "Backups". Decoding stays lenient per field.

## Input Dependencies
Task 2's model and raw-string `set` overload.

## Output Artifacts
Backup format version 4.

## Implementation Notes
<details>
<summary>Details</summary>

- Follow `calorieGoals` and `restaurantMenus` in `HealthBackup.swift`, `HealthBackupCodec.swift` (doc comments name the versions), `BackupRestorePlan.swift`, `BackupExporter.swift` and `BackupRestorer.replaceGoals`.
- Restorable: `nutrient` not empty, `effectiveFrom` present, and `cleared == true` or a finite `amount` of zero or more.
- Restore oldest first by `updatedAt`, through the helper, then put back `createdAt` and `updatedAt`, then delete the goals not restored.
- Summary: add `nutrientGoals` to the counts and `recordCount`. No new row in the restore sheet.
- Fixture: follow the comments in `BackupFormatTests.swift` on how v3 was written. Include a protein goal, a sodium limit, a cleared one and one for an unknown nutrient.
- UI strings: `RestoreSheet.swift`, `FreshStartSheet.swift`, `DataSettingsSection.swift` (its `@Query` list and `isEmpty`).

Meaningful tests only ("write a few tests, mostly integration"): custom business logic, critical workflows and data transformations, edge cases and error conditions, integration points. No tests of framework behaviour, trivial getters or static configuration. Combine related scenarios.

</details>
