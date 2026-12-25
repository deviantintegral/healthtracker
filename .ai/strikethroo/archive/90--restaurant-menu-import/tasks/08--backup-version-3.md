---
id: 8
group: "storage"
dependencies: [6]
status: "completed"
created: 2026-12-24
skills:
  - swift
  - swiftdata
complexity_score: 5
execution_profile: "demanding"
---
# Backup format version 3 with saved menus

## Objective
Extend the backup to carry saved restaurant menus and each food's menu item link, raise the format to version 3 as the user chose, and make restore and Fresh Start handle menus.

## Skills Required
Swift Codable format work in HealthCore (Linux-tested) and the HealthStore exporter and restorer (macOS-tested).

## Acceptance Criteria
- [x] `HealthBackup` gains an optional `restaurantMenus` array (each: identifier, name, createdAt, modifiedAt, importedAt, sourceURL, sourceFileName, items as `RestaurantMenuItem` objects) and `HealthBackup.Food` gains optional `menuItemID`. `HealthBackup.currentFormatVersion` is 3.
- [x] `HealthBackupCodec` writes version 3 as the version 2 archive layout with the new fields, still decodes versions 1 and 2 (the committed fixtures pass unchanged, including the byte-for-byte re-encoding check adjusted only as far as the version number requires: read the existing test and keep its intent), and refuses a version 4 file with `.newerVersion`.
- [x] A new fixture `backup-v3.htbackup` in `Packages/HealthCore/Tests/HealthCoreTests/Fixtures/` holds at least one menu with three items and one food with a `menuItemID`; a test decodes it and re-encoding reproduces its bytes, as the version 2 fixture's test does.
- [x] `BackupExporter` maps menus and the food field; `BackupRestorer` restores them (a restore replaces menus), `BackupRestorePlan` skips a menu with no identifier or an empty name, and `BackupRestorer.eraseAll` deletes every menu so Fresh Start removes them.
- [x] `BackupTests.theBackupCoversEveryStoredProperty` maps every new stored property (task 6's temporary exclusions and their comment are removed) and passes; a HealthStore test round-trips a store with a menu and a copied food through export and restore and finds both, with the link intact.
- [x] `RecipeShareExporterTests.everyBackupFoodAndIngredientFieldIsSharedOrPrivate` lists `menuItemID` as private and `RecipeShareExporter.shared` strips it; the shared recipe format version is unchanged.
- [x] `docs/backup-format.md` documents version 3: the `restaurantMenus` key, a menu's required fields (identifier, name) and optional ones, a menu item's fields, the food's `menuItemID`, and the Versions section's rule now says the version also goes up when an older app restoring the file would silently lose a whole kind of record (version 3, restaurant menus).
- [x] Verification: `cd Packages/HealthCore && swift test` passes; `scripts/mac-vm/run.sh packages HealthStore` passes (exit 75: say so and rely on CI); `unzip -p Packages/HealthCore/Tests/HealthCoreTests/Fixtures/backup-v3.htbackup backup.json | head -c 300` shows `"formatVersion" : 3` (or the codec's formatting of it).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Read CLAUDE.md's Backups section and `docs/backup-format.md` first. The version bump is the user's explicit choice and a recorded exception to "adding an optional field doesn't bump the version".
- HealthCore: `Sources/HealthCore/Backup/HealthBackup.swift`, `HealthBackupCodec.swift`; tests `Tests/HealthCoreTests/` (find the fixture tests with `grep -rln "backup-v2" Packages/HealthCore/Tests`). HealthStore: `BackupExporter.swift`, `BackupRestorer.swift`, `BackupService.swift`, `Tests/HealthStoreTests/BackupTests.swift`.
- CSV export is unchanged.

## Input Dependencies
Task 6: `RestaurantMenu`, `Food.menuItemID`, `RestaurantMenuStore`.

## Output Artifacts
Backup version 3 in both packages and the updated `docs/backup-format.md`; task 20 updates the README and CLAUDE.md wording.

## Implementation Notes
<details>

Read `CLAUDE.md` first; its rules bind this task. Plan: `.ai/strikethroo/plans/90--restaurant-menu-import/plan-90--restaurant-menu-import.md`. UI and spoken text follows `docs/ui-text.md` (curly apostrophes, one … character, Title Case for buttons). CI fails on any build warning.

- Find how the version 2 fixture was produced (look for a generator test or a note in `docs/backup-format.md` or the fixture tests) and produce version 3 the same way, so its bytes are reproducible. If the existing approach is a test that writes the fixture when an environment variable is set, use it.
- `BackupRestorer` writes `Food.menuItemID` directly (it is `internal(set)`), as it does `referenceID`.
- A version 2 or version 1 backup restores with no menus and no links; an older app refuses a version 3 file with its existing "update the app" message. Don't add any compatibility layer beyond that.
- Search for other exhaustive users of `HealthBackup.Food` fields (`grep -rn "referenceID" Packages/HealthCore/Sources/HealthCore/Backup Packages/HealthStore/Sources | head -30`) and handle `menuItemID` wherever `referenceID` is merely carried.
- The safety copy taken before a restore or Fresh Start is a normal backup, so it now includes menus; check `BackupService` needs no other change.

Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases and error conditions in core functionality, integration points and complex validation; do not test framework behaviour, simple CRUD, trivial getters/setters, static configuration or anything that would break immediately if wrong. Combine related scenarios into one test where it reads well; favour critical-path coverage over per-method tests. Use Swift Testing (`@Test`, `#expect`) in packages.

</details>
