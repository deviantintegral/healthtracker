---
id: 6
group: "storage"
dependencies: [2, 5]
status: "completed"
created: 2026-12-24
skills:
  - swiftdata
  - swift-testing
complexity_score: 5
execution_profile: "demanding"
---
# SchemaV17: saved restaurant menus and their store

## Objective
Add the stored model for a saved restaurant menu and the food's link to a menu item in a new schema version, with CloudKit-compatible, encrypted attributes, undo support, and the one store type that writes menus.

## Skills Required
SwiftData versioned schemas and migrations (CloudKit mirroring rules), and the app's undo conventions, tested with Swift Testing on macOS.

## Acceptance Criteria
- [x] `Packages/HealthStore/Sources/HealthStore/SchemaV17.swift` copies `SchemaV16` and adds a `RestaurantMenu` model: a stable identifier following the pattern existing models use for their sync identifiers, `name`, `createdAt`, `modifiedAt`, optional `importedAt`, `sourceURL` and `sourceFileName`, and `itemsData: Data?` in external storage. Every stored property is optional or defaulted, has `@Attribute(.allowsCloudEncryption)` together with any other option, and nothing is unique.
- [x] `Food` gains `menuItemID: String?` (encrypted, `internal(set)` like `referenceID`).
- [x] `HealthStoreMigrationPlan` lists `SchemaV17` and a lightweight V16 to V17 stage; the typealiases the rest of the package uses point at V17; `MigrationTests` opens a V16 store and finds its foods intact with `menuItemID == nil` and no menus.
- [x] `RestaurantMenu.items` reads and writes `[RestaurantMenuItem]` through `itemsData` using the package's stored-JSON helper, and a menu whose data can't be decoded reads as empty rather than crashing.
- [x] `RestaurantMenuStore` (an enum with static functions, like `ReferenceFoodStore`) is the only writer: `save(name:items:source:in:)` inserts a menu; `add(_:to:source:)` merges with `RestaurantMenuMerge.adding`; `replace(_:in:source:)` swaps the items; `rename(_:to:)`; `delete(_:in:)`. Each updates `modifiedAt` (and `importedAt` and the source for the three import writes), trims the name, and refuses an empty name by throwing.
- [x] `RestaurantMenuStore.menus(in:)` returns saved menus sorted by name then creation date, and `menu(named:in:)` finds one by case- and diacritic-insensitive name (the oldest when sync made two).
- [x] `RestaurantMenu` conforms to `UndoableModel` and `Food`'s undo extension covers `menuItemID`; inside `ModelContext.edit(undoManager:_:)`, saving, adding to, replacing, renaming and deleting a menu each undo and redo in one step. `ModelUndoTests.undoCoversEveryStoredProperty` and its model lists include the new model and pass.
- [x] `CloudEncryptionTests` passes with the new attributes. Deleting or replacing a menu changes no `Food`.
- [x] Verification: `scripts/mac-vm/run.sh packages HealthStore` passes (exit 75 means no VM: say so and rely on CI's macOS job), and `cd Packages/HealthCore && swift test` still passes.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- HealthStore is Apple-only and must not import SwiftUI, UIKit or AppKit. It can't be built in the Linux VM: say what was and wasn't run.
- Follow CLAUDE.md's SwiftData rules exactly (optional or defaulted properties, optional relationships, no `.deny`, additive only, encrypt on addition because encryption can never change later).
- `SchemaV16.swift` is the template; `MigrationPlan.swift` lists versions and stages; `UndoableModels.swift` and `ModelUndo.swift` define undo; `StoredJSON.swift` is the JSON helper; `HealthStoreContainer.swift` may list models for the device-local configuration (the menu belongs to the main, synced store).

## Input Dependencies
Tasks 2 and 5: `RestaurantMenuItem` and `RestaurantMenuMerge`.

## Output Artifacts
`SchemaV17`, `RestaurantMenu`, `Food.menuItemID`, `RestaurantMenuStore`, for tasks 7, 8, 13, 15 and 17.

## Implementation Notes
<details>

Read `CLAUDE.md` first; its rules bind this task. Plan: `.ai/strikethroo/plans/90--restaurant-menu-import/plan-90--restaurant-menu-import.md`. UI and spoken text follows `docs/ui-text.md` (curly apostrophes, one … character, Title Case for buttons). CI fails on any build warning.

- Read the top-of-file comment in the newest schema file and the last two migration stages before writing; copy their shape.
- A schema version file in this codebase redeclares every model. Copy V16 whole, then add; do not edit V16.
- External storage: follow how `Food`'s photo `Data?` attributes combine `.externalStorage` with `.allowsCloudEncryption` in `SchemaV16.swift`.
- `source` is a small value (`.link(String)` or `.file(name: String)`), defined in HealthStore or HealthCore, whichever keeps HealthCore free of storage concerns.
- Search the package for exhaustive lists of models that a new model must join: `grep -rn "PendingScan.self" Packages/HealthStore/Sources Packages/HealthStore/Tests | head -20` (the container, CloudKit schema initialiser, test helpers, `eraseAll`). Add the model to the container and the CloudKit schema list here; leave the backup mapping and `eraseAll` to task 8. `BackupTests.theBackupCoversEveryStoredProperty` compares the schema with a hand-written map and fails on an unmapped property: keep it passing by listing the new model and `Food.menuItemID` in that test's excluded set with the comment `// Plan 90 task 8 maps these.`, and say so in your report so task 8 replaces the exclusion with the real mapping. No test may be left failing.
- Tests go in a new `Packages/HealthStore/Tests/HealthStoreTests/RestaurantMenuStoreTests.swift`, using the in-memory container helper the other store tests use.
- Don't add relationships between `Food` and `RestaurantMenu`: the link is the string ID only, so deleting a menu never touches foods.

Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases and error conditions in core functionality, integration points and complex validation; do not test framework behaviour, simple CRUD, trivial getters/setters, static configuration or anything that would break immediately if wrong. Combine related scenarios into one test where it reads well; favour critical-path coverage over per-method tests. Use Swift Testing (`@Test`, `#expect`) in packages.

</details>
