---
id: 2
group: "persistence"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swiftdata
  - swift-testing
complexity_score: 5
execution_profile: "demanding"
---
# Add FoodEntry.isQuickCalories in SchemaV14, with backup and undo coverage

## Objective
Mark quick entries durably: `FoodEntry.isQuickCalories: Bool = false` in a new `SchemaV14`, a lightweight V13 → V14 stage, an optional backup field, and undo coverage (plan: "Schema, backup and undo").

## Skills Required
SwiftData versioned schemas under CloudKit rules; Swift Testing in HealthStore.

## Acceptance Criteria
- [x] `Packages/HealthStore/Sources/HealthStore/SchemaV14.swift` copies SchemaV13 with `FoodEntry.isQuickCalories: Bool = false` (doc comment: a calories-only entry with no Food, written only by the quick-calories helpers); version 14.0.0; the doc comment says what changed. Public typealiases and `HealthStoreContainer` move to V14 the way SchemaV13 did over V12 (follow that commit's pattern: `git log -p --follow Packages/HealthStore/Sources/HealthStore/SchemaV13.swift | head`).
- [x] `HealthStoreMigrationPlan` lists `SchemaV14` and a lightweight `migrateV13toV14` with a doc comment.
- [x] `HealthBackup.FoodEntry` (HealthCore) gains `isQuickCalories: Bool?` (written only when true). `BackupExporter` maps it; `BackupRestorer` restores it and does not link a food when it is true. `currentFormatVersion` unchanged; committed v1 and v2 fixtures still pass.
- [x] `BackupTests.theBackupCoversEveryStoredProperty` lists `isQuickCalories`; a round-trip test keeps the flag.
- [x] `UndoableModels.swift`: `FoodEntry.UndoValues` captures and applies `isQuickCalories`; `ModelUndoTests.undoCoversEveryStoredProperty` passes.
- [x] `docs/backup-format.md` Food entry paragraph documents `isQuickCalories` (absent means false; such an entry has no `foodID`).
- [x] `cd Packages/HealthCore && swift test` passes on Linux; `scripts/mac-vm/run.sh packages` passes (or exit 75: CI checks it).

## Technical Requirements
CLAUDE.md rules: CloudKit-safe (defaulted, additive), every schema change adds a VersionedSchema and extends the backup. No warnings.

## Input Dependencies
None.

## Output Artifacts
The stored flag, used by tasks 3–6.

## Implementation Notes
<details>
- Check migration tests in `Packages/HealthStore/Tests` for a V12→V13 test and add the V13→V14 equivalent (an existing entry reads `isQuickCalories == false`).
- `HealthBackup` lives in `Packages/HealthCore/Sources/HealthCore/Backup/HealthBackup.swift`; keep the init's new parameter defaulted to nil.
- Meaningful tests only ("write a few tests, mostly integration"): test custom business logic, critical workflows and data transformations, edge cases and error conditions, and integration points. Do not test framework behaviour, trivial getters or static configuration. Combine related scenarios.
</details>
