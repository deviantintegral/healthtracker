---
id: 3
group: "healthstore"
dependencies: [1]
status: "completed"
created: 2026-12-09
skills:
  - swiftdata
  - unit-testing
complexity_score: 6
complexity_notes: "Schema versions follow a mechanical precedent (SchemaV12 from V11); the single-record helpers copy DailyActivityStore.upsert. Splitting further would separate the models from the helpers that are their only write path."
execution_profile: "demanding"
---
# HealthStore: SchemaV13 with WeightGoal and UserProfile, helpers and undo

## Objective
Add `SchemaV13` (copy of V12 plus `WeightGoal` and `UserProfile`), a lightweight V12→V13 migration stage, single-record read/write helpers with sync-duplicate handling, and undo coverage.

## Skills Required
SwiftData with CloudKit constraints; swift-testing.

## Acceptance Criteria
- [ ] `SchemaV13.swift` follows how `SchemaV12` was added; typealiases move to V13; `HealthStoreMigrationPlan` lists V13 with a `.lightweight` stage from V12.
- [ ] `WeightGoal`: `goalKilograms`, `startKilograms`, optional `targetDay` (stored like other per-day records, with `timeZoneIdentifier`), `createdAt`, `updatedAt`. `UserProfile`: optional `birthDate`, `sexRaw`, `heightCentimetres`, `createdAt`, `updatedAt`. All optional or defaulted, no unique attributes.
- [ ] Helpers: `WeightGoal.current(in:)`, `WeightGoal.set(...)` (records start kg when the goal weight changes, keeps it when only the date changes), `WeightGoal.clear(in:)`, `UserProfile.current(in:)`, `UserProfile.update(...)`. Reads pick latest `updatedAt`, then oldest `createdAt`; writes update that record and delete duplicates. Accessors convert to HealthCore's `WeightGoalRecord` / `BodyProfile`.
- [ ] Both models' stored properties are in `UndoableModels.swift`; `ModelUndoTests.undoCoversEveryStoredProperty` passes.
- [ ] HealthStore tests cover duplicate resolution, set/clear, and undo of a set through `ModelContext.edit(undoManager:_:)`.
- [ ] `BackupTests.theBackupCoversEveryStoredProperty` is expected to fail until task 4; do not stub it out here.
- [ ] Mac: `scripts/mac-vm/run.sh packages` passes apart from that backup coverage test (exit 75 = no VM; note it).

## Technical Requirements
`Packages/HealthStore/Sources/HealthStore/` (`SchemaV12.swift`, `MigrationPlan.swift`, `UndoableModels.swift`, `DailyActivityStore.swift` as the pattern, `Queries.swift` for `CalorieGoal.set`), `HealthStoreContainer.swift` if it lists models. No SwiftUI/UIKit/AppKit imports. CLAUDE.md storage rules apply.

## Input Dependencies
Task 1's `WeightGoalRecord`, `BodyProfile`, `BodySex`.

## Output Artifacts
Persisted models and helpers used by tasks 4, 5, 7, 8.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases and integration points; not framework behaviour, trivial getters/setters or obvious code. Combine related scenarios into one test where it reads well.

- Run `git log --oneline -- Packages/HealthStore/Sources/HealthStore/SchemaV12.swift` and `git show` that commit to see every place a new schema touches (migration plan, typealiases, container, tests that list versions, Sample Data, `BackupRestorer.eraseAll`).
- Mirror how `CalorieGoal` stores its day and time zone for `targetDay`.
- HealthStore can't build on Linux; use the Mac VM.
</details>
