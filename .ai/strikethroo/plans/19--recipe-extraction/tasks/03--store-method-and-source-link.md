---
id: 3
group: "healthstore"
dependencies: []
status: "completed"
created: 2026-12-05
skills:
  - swiftdata
  - swift
complexity_score: 5
---
# Store a recipe's method and source link

## Objective
Add `Food.recipeMethod` and `Food.recipeSourceURL` in a new schema version, and carry them through `RecipeStore.save`, undo, Merge Duplicates and the backup format.

## Skills Required
SwiftData, Swift.

## Acceptance Criteria
- [ ] New `SchemaV9` (copy of V8 plus two optional `Food` attributes), lightweight V8→V9 stage, container and type aliases moved, V8 frozen.
- [ ] `RecipeStore.save` takes `method` and `sourceURL`, blank method stores `nil`, same undoable change.
- [ ] `UndoableModels` captures both; `DuplicateFoods` fills them from a donor and reports the fill.
- [ ] `HealthBackup.Food` gains both as optionals, exporter and restorer map them, `theBackupCoversEveryStoredProperty` lists them, `docs/backup-format.md` describes them; `currentFormatVersion` unchanged.
- [ ] HealthStore tests for migration, save/clear/undo, delete-undo, merge fill and backup round trip (run on the Mac VM or CI). HealthCore `swift test` exits 0.

## Technical Requirements
SwiftData `VersionedSchema`, CloudKit-compatible attributes.

## Input Dependencies
None.

## Output Artifacts
Schema V9, `RecipeStore.save(..., method:, sourceURL:)`.

## Implementation Notes
<details>
Follow CLAUDE.md's schema and backup rules and the V7→V8 commit (984310e) as the pattern. Test philosophy: write a few tests, mostly integration; meaningful tests of migration, undo, merge and backup only.
</details>
