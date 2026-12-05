---
id: 2
group: "healthstore"
dependencies: [1]
status: "completed"
created: 2026-12-05
skills:
  - swiftdata
  - swift-testing
complexity_score: 5
---
# Next schema version, RecipeStore.save photo and rating, undo and backup mapping

## Objective
Add the next free `VersionedSchema` (V9, after plan 15's V8) with an optional `Food.rating` and a lightweight stage, and save the photo and rating through `RecipeStore.save`, covered by undo and backup.

## Skills Required
SwiftData versioned schemas and Swift Testing.

## Acceptance Criteria
- [ ] `SchemaV9` = `SchemaV8` + `Food.rating: Int?`; typealiases and `HealthStoreContainer` point at it; `HealthStoreMigrationPlan` lists it with `migrateV8toV9` (lightweight). `SchemaV8` stays frozen.
- [ ] Extensions on the current models use the typealiases (`extension Food`), not a pinned schema, so the next version doesn't touch them.
- [ ] `RecipeStore.save` takes `photo: Data?` and `rating: Int?` (normalised with `RecipeRating`) and writes them only when changed.
- [ ] `UndoableModels` covers `rating`; `ModelUndoTests.undoCoversEveryStoredProperty` passes.
- [ ] `BackupExporter`/`BackupRestorer` map `rating`; `theBackupCoversEveryStoredProperty` lists it.
- [ ] Tests: a V8 store with a recipe and photo migrates unrated with the photo intact; save sets and clears photo and rating, unchanged values aren't rewritten, one undo reverts; backup round-trips the rating.
- [ ] `swift test --package-path Packages/HealthStore` passes on a Mac VM.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`Packages/HealthStore/Sources/HealthStore/SchemaV9.swift`, `MigrationPlan.swift`, `HealthStoreContainer.swift`, `RecipeStore.swift`, `UndoableModels.swift`, `BackupExporter.swift`, `BackupRestorer.swift`, tests in `Packages/HealthStore/Tests/HealthStoreTests/`.

## Input Dependencies
Task 1's `RecipeRating` and `HealthBackup.Food.rating`.

## Output Artifacts
`Food.rating`, `RecipeStore.save(..., photo:rating:...)`.

## Implementation Notes
<details>
Copy `SchemaV8.swift` to `SchemaV9.swift`, rename, add `public internal(set) var rating: Int?` to Food, move the typealiases, mark SchemaV8 frozen in its doc comment. Plan 32 also adds a version in parallel: whichever lands second renumbers. Test philosophy: write a few tests, mostly integration; cover migration, save with photo and rating, undo and backup round trip; nothing trivial.
</details>
