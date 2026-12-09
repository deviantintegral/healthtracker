---
id: 4
group: "healthstore"
dependencies: [3]
status: "completed"
created: 2026-12-09
skills:
  - swiftdata
  - backup-format
complexity_score: 5
execution_profile: "demanding"
---
# Backup: weightGoal and userProfile

## Objective
Extend the backup format with optional `weightGoal` and `userProfile`, mapped in the exporter and restorer, erased by Fresh Start, covered by the backup coverage test, and documented.

## Skills Required
Swift Codable formats in HealthCore; SwiftData mapping in HealthStore.

## Acceptance Criteria
- [ ] `HealthBackup` gains optional `weightGoal` and `userProfile`; `currentFormatVersion` stays 2; version-1 and version-2 fixtures still decode.
- [ ] `BackupExporter` writes them; `BackupRestorer` replaces them like other app records; a backup without them restores as no goal and no profile; Fresh Start empties them.
- [ ] `BackupTests.theBackupCoversEveryStoredProperty` lists every new property and passes; a round-trip test with a goal and profile passes.
- [ ] `BackupRestorePlan` skips a goal missing its goal weight.
- [ ] `docs/backup-format.md` documents both fields.
- [ ] Linux: `cd Packages/HealthCore && swift test` passes. Mac: `scripts/mac-vm/run.sh packages` passes (or exit 75 noted).

## Technical Requirements
`Packages/HealthCore/Sources/HealthCore/Backup/`, `Packages/HealthStore/Sources/HealthStore/Backup{Exporter,Restorer,Service}.swift`, HealthStore `BackupTests`, `docs/backup-format.md`. Not recipe data: `SharedRecipe` untouched.

## Input Dependencies
Task 3's models.

## Output Artifacts
Backup support for the new models.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases and integration points; not framework behaviour, trivial getters/setters or obvious code. Combine related scenarios into one test where it reads well.

- Follow how the most recent optional backup field was added (`git log --oneline -- Packages/HealthCore/Sources/HealthCore/Backup/HealthBackup.swift`).
- Store `targetDay` the way the backup stores other days (e.g. `CalorieGoal`).
</details>
