---
id: 1
group: "storage"
dependencies: []
status: "in-progress"
created: 2026-12-06
skills:
  - swiftdata
  - swift-testing
complexity_score: 6
complexity_notes: "Schema version, undo coverage and three write paths in one package; kept together because each change is small and they share one test run."
execution_profile: "demanding"
---
# Store the panel photo (SchemaV12) and keep new food photos at 1024 px

## Objective
Add `Food.panelPhotoData` in a new `SchemaV12` with a lightweight V11→V12 stage, carry it through undo, `Food.replaceLabel`, `PendingScan.applyCorrection` and Merge Foods, and raise `LabelImage.thumbnailJPEG`'s defaults to 1024 px, quality 0.8.

## Skills Required
SwiftData versioned schemas and migrations; Swift Testing in `Packages/HealthStore`.

## Acceptance Criteria
- [ ] `SchemaV12.swift` copies `SchemaV11` and adds `@Attribute(.externalStorage) public var panelPhotoData: Data?` on `Food` (optional, no default). Typealiases move to `SchemaV12`; `SchemaV11` is frozen with a doc comment like `SchemaV10`'s. `HealthStoreContainer` uses `SchemaV12`. `HealthStoreMigrationPlan` lists `SchemaV12` and a `migrateV11toV12` lightweight stage.
- [ ] `UndoableModels.swift`: `Food.UndoValues`, `undoValues`, `applyUndoValues` and `undoPropertyNames` include `panelPhotoData`.
- [ ] `Food.replaceLabel(... thumbnailData:panelPhotoData:)` and `PendingScan.applyCorrection(thumbnailData:panelPhotoData:in:)` replace the panel only when given (non-nil), as the front. Update all callers in HealthStore (tests too). App callers are updated in task 3; to keep the app building, give `panelPhotoData` a default of `nil` in both signatures.
- [ ] Merge: when the kept food takes the photo from a merged food (both the automatic fill in `DuplicateFoods.swift` around line 66 and the `.thumbnail` field choice around line 163), it also takes that donor's `panelPhotoData` (set to the donor's value, even nil, so front and panel stay a pair).
- [ ] `LabelImage.thumbnailLongestSide` = 1024 and `thumbnailJPEG`'s default quality 0.8 (`Packages/LabelScanning/Sources/LabelScanning/LabelImage.swift`). Update its doc comment.
- [ ] Tests in `Packages/HealthStore/Tests/HealthStoreTests`: migration V11→V12 (food with thumbnail opens with the thumbnail intact and `panelPhotoData == nil`, following the existing V10→V11 test in `MigrationTests.swift`); correction/`replaceLabel` replaces the panel when given and keeps it otherwise; merge moves the panel with the front; undo of a food delete restores the panel. `undoCoversEveryStoredProperty` passes.
- [ ] Verification: on a Mac VM, `scripts/mac-vm/run.sh packages` (or `sh swift test --package-path Packages/HealthStore`) passes with no warnings; `cd Packages/HealthCore && swift test` still passes on Linux.

## Technical Requirements
CloudKit rules from CLAUDE.md: optional, no unique, additive only. Never edit `SchemaV11`'s models except its doc comment. Code uses the `Food` typealias, never a pinned `SchemaV*`.

## Input Dependencies
None.

## Output Artifacts
`Food.panelPhotoData`, the new `replaceLabel`/`applyCorrection` parameter, 1024 px defaults.

## Implementation Notes
<details>
- Copy `SchemaV11.swift` to `SchemaV12.swift`, rename the enum, version `Schema.Version(12, 0, 0)`, update the header comment ("SchemaV12 adds `Food.panelPhotoData` …"), add the property after `thumbnailData` with a doc comment ("The scanned nutrition panel, a JPEG of up to 1024 px, kept from a label scan; `nil` for recipes and foods saved before SchemaV12. Stored outside the database file (a CloudKit asset when sync is on)."). Also update `thumbnailData`'s doc comment to say it is up to 1024 px for photos saved after SchemaV12. Move the typealiases block from SchemaV11 to SchemaV12.
- In SchemaV11's header add "Frozen: it is kept only so `HealthStoreMigrationPlan` can migrate older stores to `SchemaV12`." like SchemaV10. Also update SchemaV10's "to `SchemaV11`" mention only if it makes sense (leave as-is if it says the next version — keep it).
- Check `grep -rn "SchemaV11" Packages HealthTracker HealthTrackerTests` for other references (container, tests). Migration tests may refer to `SchemaV11` explicitly for the old store; that is fine.
- Run the HealthStore tests on a Mac VM with `scripts/mac-vm/run.sh sh swift test --package-path Packages/HealthStore` (exit 75 = no VM; then just push later and let CI test it). Check `docs/mac-vm.md`.
- Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases; do not test framework functionality, trivial getters/setters or obvious code. Combine related scenarios.
- Commit with a Conventional Commit message (`feat(store): …`) ending with the trailers from the plan brief.
</details>
