# AGENTS.md

Rules for coding agents working in this repository. People are welcome to read them too: they are the conventions a change must follow, each with the name of the code that owns it. Keep this file accurate as the project changes.

**Writing task?** For any change to the README, `docs/` or this file, read [`docs/writing-guide.md`](docs/writing-guide.md) first. For text the app shows or speaks, read [`docs/ui-text.md`](docs/ui-text.md).

## What this is

HealthTracker is a SwiftUI app for iPhone, iPad and Mac, with an Apple Watch companion. Its logic lives in a Foundation-only Swift package, so it builds and tests on Linux.

- Deployment targets: iOS 27.0 and macOS 27.0, and watchOS 26.0 for the Apple Watch app.
- Release bundle IDs: `ca.furrypaws.healthtracker.app`, `ca.furrypaws.healthtracker.app.watchkitapp` for the watch app, `ca.furrypaws.healthtracker.app.watchkitapp.widgets` for its complications, and `ca.furrypaws.healthtracker.app.widgets` for the iPhone, iPad and Mac widget.
- Debug builds are named HealthTracker Dev and use `ca.furrypaws.healthtracker.app.dev` (and `….app.dev.watchkitapp`, `….app.dev.watchkitapp.widgets`, `….app.dev.widgets`) with the App Groups `group.ca.furrypaws.healthtracker.app.dev.watch` and `….app.dev.widgets`, so they install next to TestFlight builds.

## Where to look

| For | Read |
| --- | --- |
| Setup, commands and the repository layout | [`docs/development.md`](docs/development.md) |
| What each package owns, and the data model | [`docs/architecture.md`](docs/architecture.md) |
| What a feature does for the user | [`docs/guide/`](docs/README.md#using-healthtracker) |
| CI, UI test selection, the Mac VMs | [`docs/ci.md`](docs/ci.md), [`docs/ui-tests.md`](docs/ui-tests.md), [`docs/mac-vm.md`](docs/mac-vm.md) |
| Checks that need a real device | [`docs/device-testing.md`](docs/device-testing.md) |
| Every other page | [`docs/README.md`](docs/README.md) |

## The rules in brief

These hold everywhere. The sections below give the detail for each area.

- **Logic goes in HealthCore.** Views only draw what it computes.
- **Write through the named helper.** Most models have one function that every write goes through, so undo, recipes, Apple Health and sync stay correct. Use it instead of `context.insert` or `context.delete`. The few places that insert directly are named in their sections.
- **Never auto-save AI output.** A scan only pre-fills a form. The user reviews and saves.
- **Never estimate.** Not a density, not a nutrient, not a food Siri couldn't match.
- **No network calls** for barcode lookups or in the scanning pipeline. Reference foods and barcode data are bundled.
- **Say what is unverified.** App and UI code can't be built on Linux. Say so instead of claiming it works.
- **Never push to `main`.** Every change goes through a pull request.

## Packages and layers

- Put logic in `Packages/HealthCore`. It must not import Apple-only frameworks (SwiftUI, HealthKit and so on), so it builds and tests on Linux.
- Persistence lives in `Packages/HealthStore`. It is Apple-only (SwiftData) and never imports SwiftUI, UIKit or AppKit.
- UI is SwiftUI plus Apple frameworks. Use AppKit or UIKit only through representables when SwiftUI lacks a capability. No cross-platform UI toolkits.
- Nutrition maths (scaling, daily totals, remaining calories, unit conversion) lives in HealthCore. Daily totals are computed, never stored.
- Chart and trend aggregation (ranges, weekly buckets, averages, the weight trend's smoothing) lives in HealthCore's `TrendReport`. Trends views only draw it.
- The bundled data files and the only code that loads them (`ReferenceCatalogue.bundled`, `BarcodeCatalogue.bundled`) live in HealthCore's `HealthCoreReferenceData` target and product. Only the iOS and macOS app and HealthStore link it. HealthCore itself has no resources.
- The Apple Watch app and the widget extension link `HealthCore` only, never HealthStore or `HealthCoreReferenceData`, so they carry no data files. CI's `.github/scripts/check-app-bundles.sh` checks the built apps.

## Schema and storage

- **CloudKit mirroring.** SwiftData models must work with it: no `@Attribute(.unique)`, every stored property optional or defaulted, every relationship optional, no `.deny` delete rules.
- **Additive only.** Once the CloudKit schema is deployed to Production, changes are additive: add, never rename or remove.
- **Encrypt every attribute.** Every main-store attribute is encrypted in iCloud: `@Attribute(.allowsCloudEncryption)`, together with any other option. Relationships can't be. HealthStore's `CloudEncryptionTests` fails otherwise. Encrypt an attribute when you add it: the setting can never change once the field is in Production.
- **Version every change.** Every schema change adds a new `VersionedSchema` and lists it in `HealthStoreMigrationPlan`. Keep old versions and add migration stages. (`SchemaV2` replaced `SchemaV1`, a probe model, before any real data existed. That was a one-time exception.)
- **Regenerate the CloudKit schema file.** Every schema change regenerates `Packages/HealthStore/CloudKitSchema.ckdb` ([command](#commands)); never edit it by hand. HealthStore's `CloudKitSchemaFileTests` fails until it matches the models. CI's Linux job fails on an unencrypted field (`CloudKitSchemaTool check`). A new relationship is added to `relationshipFields` in HealthCore's `CloudKitSchemaEncryption.swift`, after checking that its field holds nothing else.
- **Extend the backup too.** See [Backups](#backups).
- **Per-day records.** Write them only through their helpers:
  - `DailyActivityStore.upsert` updates the day's record and deletes sync duplicates.
  - `CalorieGoal.set` updates that day's goal instead of adding one, and records its `CalorieGoalSource`: `.weightGoal` only from Use This Goal, never guessed from the value.
  - Reads pick one record consistently when sync creates duplicates.

## Undo and confirmations

- **Undo is recorded by the app, not SwiftData.** Make user edits through `ModelContext.edit(undoManager:_:)` (HealthStore's `ModelUndo.swift`), which saves and registers the undo. Never set `ModelContext.undoManager`: SwiftData's own undo isn't saved.
- A new stored property on a user-edited model goes into its extension in `UndoableModels.swift`. `ModelUndoTests.undoCoversEveryStoredProperty` fails until it does.
- **Every delete or destructive edit on iOS offers Undo in a banner.** After the `ModelContext.edit(undoManager:_:)` call, name it and get its banner with `UndoOffer.after(actionName:message:undoManager:)`, which offers nothing when the edit registered no undo. Show it with `.undoBanner` (`HealthTracker/Shared/UndoBanner.swift`; a no-op on macOS).
- Undo banners (`ActionBanner` in `HealthTracker/Shared/`) use `expiresOnUndoChange(of:)`, so their Undo only ever undoes their own change.
- **Editors of an existing model.** An editor that saves to an existing model finds it first with `ModelContext.liveModel(of:)` and writes to the result. Undo re-creates a deleted model as another object, and `isDeleted` misses a deletion made by sync. When the model is gone, Save shows `.deletedItemAlert` (`HealthTracker/Shared/DeletedItemAlert.swift`) and the editor stays open. Never read a photo of a model that may be deleted: it crashes.
- Foods deletes go through `FoodsView.requestDelete`, which asks first when HealthCore's `FoodDeletionImpact` (from `RecipeStore.deletionImpact`) says a recipe or the log uses the food.
- Forms holding more than a value or two (the food form, recipe editor, scan review, recipe import, restaurant menu import) use `guardsUnsavedChanges` (`UnsavedChanges.swift`) with a `CancelButton`. The meal, weight and amount forms don't.

## Logging

- **Add Food** (`EntryForm`) logs only through HealthStore's `FoodEntry.log(_:amount:into:orNewMealOf:…)`, from its amount screen and its quick-log buttons, inside one `ModelContext.edit(undoManager:_:)` per food. It stays open after a log. Later logs go into the meal its first log made, kept in its state and resolved with `liveModel`.
- **Re-logging and pasting** create entries only through `FoodEntry.relog` and the HealthStore helpers built on it (`FoodEntry.logAgain`, `Meal.logAgain`, `Meal.paste(_:)`), so the snapshot rule (current label, else the old snapshot) stays in one place.
- **Moving** entries into another meal (Cut and Paste, drag and drop, Siri) goes only through `Meal.moveIn`, built on `FoodEntry.move`, which Siri's move also uses. It keeps `createdAt` (Recents and Siri read it as "last logged"), bumps the Health sync version and deletes an emptied source meal.
  - Paste into the Log's empty meal only through `Meal.paste(_:moving:intoNewMealAt:…)`.
  - Move To (context menus, Food > Move To and its ⌃⌘1–4) goes through the Log's `transfer` onto those two. Its targets and labels are HealthCore's `MoveToRule`.
  - The logged-food editor's Meal and Date fields go through HealthStore's `FoodEntry.move(_:toDay:mealType:…)`, with the destination from HealthCore's `MealDestinationRule`. The editor gets the window's unsaved meals from the Log (`UnsavedMeals`), so a move fills one (`EmptyMeals.unsavedMeal`, `FoodEntry.move(…filling:…)`) rather than storing a second meal beside it.
- **Quick-logging rules** for recents, prefilled amounts, target meals and the Log clipboard (`LogClipboardContent`, `LogClipboardRule`) live in HealthCore's `QuickLogging`.
- **Amounts.** The amount units (g, ml and every named size), unit switching, the ½ step and the default amount (last unit, else the label serving, else ml for drinks, else g) live in HealthCore's `AmountRules`. Screens only draw them.
- **No guessed densities.** Grams and millilitres convert only through a size that measures both (`ServingScaler.gramsPerMilliliter`). Reference portions get their volume from `PortionRules.milliliters`.
- **How a named size reads** lives in HealthCore's `PortionText` and `ReferenceFood.naturalPortion`: a logged amount such as "2 slices · 70 g", its English-only plural, the unit picker's name for a size with no weight, tidied source portion names, and a reference food's natural portion for its row. Names are tidied only where shown. Stored names and `ReferenceFoods.json` keep the source's text, because amounts refer to a size by its name.
- **Empty meals** in the Log are UI state only (rules in HealthCore's `EmptyMeals`, the view's `EmptyMeal`). The Log lists a day's meals in `EmptyMeals.displayOrder`: saved meals by time, empty ones at their set or typical time. The Log inserts a `Meal` only together with its first entry (`EntryForm`). Never store an empty meal from the Meal form.
- **Today** shows today's log through `LogView`'s Today mode (`LogView.Mode.today`), between its calorie summary and nutrients. Change a day's meal list, its editing or its inspector in `LogView` once for both. Never copy Log views into `Today/`.

### Quick Calories

A `FoodEntry` with no Food and `isQuickCalories` (SchemaV14) holds a typed name and energy, and optional macros, in its snapshot. It never creates a Food.

- Its rules (limits, per-serving and total energy, the spoken forms) live in HealthCore's `QuickCalories` and `SpokenQuickCalories`.
- Create one only through `FoodEntry.logQuickCalories` (the form, `SiriActions.logQuickCalories`) or `FoodEntry.log` with a `SpokenLogItem(quickCalories:)` (Siri, and the watch's `quickCalories` request). Edit it only through `FoodEntry.setQuickCalories`.
- `relog` keeps the flag, so Log Again, Paste and Move keep a quick entry quick. `refreshSnapshot` leaves it alone, and `RecipeIngredientDraft.drafts(from:)` skips it (Save as Recipe).
- The form is `QuickCaloriesForm`: Add Food's toolbar button and empty states, the meals' "Log Quick Calories…", and Food > Log Quick Calories… ⌥⌘E. Edit one through "Edit Quick Calories…" and the Mac and iPad inspector, never the amount form.

## Foods and recipes

- **Add a nutrient** by adding a case to `Nutrient` in HealthCore, and choose whether the food form always shows it or keeps it under More Nutrients (`isAlwaysShownInFoodForm`, an exhaustive switch in `FoodFormNutrients.swift`). Nutrient values are stored as JSON keyed by its raw value, so no schema change is needed.
- **The food form.** Anything that comes or goes while a field is typed in (New Food's "You already have…", Energy's caution) sits inside a row that is always there, never in a section or row of its own. On the Mac, a section that comes or goes above a field takes its keyboard focus (#365), and a row inserted while a field has focus has hung the iPad (`QuickCaloriesForm`). `FoodFormTests` types through each. A new field joins the keyboard's Previous and Next through `FoodForm.focusOrder`.
- **Own-food search order** in Add Food (name match, then favourite, then most recently logged) lives in HealthCore's `OwnFoodSearch`, reached through HealthStore's `Food.search(_:for:history:)`. It finds exactly what `SearchText.matches` finds.

### Recipes

- Recipe maths (sums, per-serving values, incomplete nutrients) and graph rules (loop check, candidates, recalculation order) live in HealthCore (`RecipeCalculator`, `RecipeGraph`).
- Write recipes, and save or delete any `Food`, only through HealthStore's `RecipeStore` (`save`, `foodDidChange` in the same edit as a Food change, `delete`), so recipes containing the food are recalculated in one undoable change.
- Why a recipe can't be saved yet, in the order the editor explains it, is HealthCore's `RecipeSaveCheck`. Whether two recipe names are the same, and the next free one, is `RecipeNames`.
- The food an imported line suggests is `IngredientMatcher.suggestion`. It is only ever offered (*Use …*), never added without a press, and is separate from `match`, which resolves a line by itself. Lines with no amount (`IngredientMatcher.hasNoAmount`) go to the end of the method.
- **Shared recipe files** ([`docs/guide/recipes.md`](docs/guide/recipes.md#share-a-recipe), [`docs/backup-format.md`](docs/backup-format.md#shared-recipe-files)) are built and read only through HealthCore's `SharedRecipe` and `SharedRecipeCodec` and HealthStore's `RecipeShareExporter` and `RecipeShareImporter`.
  - A new `HealthBackup.Food` or `RecipeIngredient` field must be listed as shared or private in `RecipeShareExporterTests.everyBackupFoodAndIngredientFieldIsSharedOrPrivate`, which fails until you do. `RecipeShareExporter.shared` strips the private ones.
  - An import reuses a user's food only through `ReferenceFoodStore`, the barcode lookup, or the user's own choice of a suggestion. Recipes are always added new.
  - Its new plain foods are inserted directly, as `BarcodeFoodStore` does, because no recipe contains them yet. Its recipes go through `RecipeStore.save`.
  - File > Share Recipe… has no shortcut, as a share submenu: a recorded exception to the shortcut rule.

### Restaurant menus

See [`docs/guide/restaurant-menus.md`](docs/guide/restaurant-menus.md) and [`docs/restaurant-menus.md`](docs/restaurant-menus.md).

- Parsing, column rules, checks, merge and search live in HealthCore's `RestaurantMenus/` and are tested on Linux.
- Page loading and PDF extraction live in `HealthTracker/RestaurantImport/`, never in LabelScanning, which only holds the column-header suggester.
- Write menus only through HealthStore's `RestaurantMenuStore`, besides a restore or Fresh Start.
- Copy a menu food into the user's foods, or update its copy, only through `RestaurantFoodStore`. Wrap it and what follows (logging) in one `ModelContext.edit(undoManager:_:)`.
- Changing or deleting a menu never changes foods. A copy is linked only by `Food.menuItemID`.
- **Values are read by rules, never by the model.** The model only suggests which nutrient an unrecognised column holds, shown as a guess. A column a rule refuses (salt, points and so on) is never offered to it.
- **A menu is saved only from the preview.**
- **Loading a link is the user's own request.** Use https only, keep no cookies or cache, and make no clicks or choices and follow no links.
- Decoding a menu's items is slow. Do it once per change (`modifiedAt`), not per keystroke or row.
- **Never commit a real restaurant's file, dishes or figures.** The fixtures are an invented restaurant's, generated by `Fixtures/RestaurantMenus/make-fixtures.py`. Never edit them by hand. Real files are read only by the opt-in `MenuImportEvaluationTests`.
- Shortcuts: File > Import Restaurant Menu… ⌥⌘O, View > Show Restaurants ⌃⌘R, and in the Food menu Rename Restaurant… ⌃⌘E, Import Newer Menu… ⌃⌘O and Delete Restaurant… ⌃⌘⌫. Add to My Foods… shares ⌥⌘K with Reference Foods.

### Duplicates and merging

- Duplicate Food matching lives in HealthCore (`DuplicateMatcher`, which also matches by barcode: a new food from a scan never takes a barcode another food has). Recipes are never duplicate candidates.
- Merge Foods only through HealthStore's `Food.merge`. It repoints entries and recipe ingredients, recalculates recipes, and refuses a merge that would make a recipe contain itself. Never edit entry snapshots.
- Update a Food from a scan only through `Food.replaceLabel`, which recalculates recipes too.
- The scan review never merges or overwrites without the user's choice.
- New Food from Foods says "You already have…" only for the same name (`DuplicateMatcher.alreadyHave`, never a similar one), and offers only Show Food, which writes nothing.

### Reference foods and bundled data

See [`docs/data-sources.md`](docs/data-sources.md) and [`docs/regenerate-data.md`](docs/regenerate-data.md).

- **Never modify Canadian Nutrient File values** (Health Canada's terms). They may only be re-expressed per serving. Never merge values across sources.
- **Never edit the generated files by hand.**
  - `HealthCoreReferenceData/Resources/ReferenceFoods.json` is generated by `ReferenceFoodsGenerator` from the pins in `PinnedSources.swift` and the mappers in `ReferenceFoodSources`. Every source row with an energy value ships.
  - `HealthCoreReferenceData/Resources/Barcodes-CA.bin` is generated by `ReferenceFoodsGenerator --barcodes` from the Open Food Facts pin.
  - `HealthCoreReferenceData/Resources/Barcodes-US.bin` is generated by `ReferenceFoodsGenerator --barcodes --region US` from the FDC Branded Foods pin (`FDCBrandedMapper`).
- **Copy a reference food** into the user's foods only through `ReferenceFoodStore.food(for:in:)`, which reuses the copy with the same `Food.referenceID` (the oldest, if sync made several). Wrap it and what follows (logging, adding an ingredient, favouriting) in one `ModelContext.edit(undoManager:_:)`.
- **Search order** lives in HealthCore's `ReferenceCatalogue`.
  - Everyday forms of staples ("milk" → fluid 2% milk) and the processed-form words that rank after plain names live in `EverydayForms`, which lists reference IDs only and never edits data. `BundledCatalogueTests` fails when a listed ID is missing or no longer matches its staple.
  - Group names a source puts before a food's own name ("Grains, rice") live in `GroupPrefixes`. Search ranks such a row by the name after its group, and never renames it.

## Scanning and barcodes

See [`docs/label-scanning.md`](docs/label-scanning.md).

- **Never auto-save AI output.** A scan only pre-fills the food form. The user reviews and saves.
- **No network calls in the scanning pipeline** unless a build-flagged model tier is chosen (`HEALTHTRACKER_PCC`). Add model tiers only through Foundation Models' `LanguageModel` protocol, passed to `LabelScanner` as a `ScanModel`.
- Label scanning code lives in `Packages/LabelScanning` (Apple-only: Vision, Foundation Models; never UI frameworks). Its rules (normalisation, checks) live in HealthCore and are tested on Linux.
- The check of the model's nutrient values against the OCR text (`OCRNutrientRows`, `LabelCrossCheck`), and of its name and brand words against the photos' text (`PackageText`), lives in HealthCore, reached through `LabelDraftBuilder.build(from:front:panel:)`. Nothing is estimated, a value taken from the text is flagged, and names and brands are only flagged, never changed.
- **Change the model's instructions and `@Guide` descriptions only with an evaluation run before and after.** The name's examples stay: without them names got worse (plan 89), and an example word that leaks into another product's name is flagged by HealthCore's name check.
- `LabelScanningEvaluation/Fixtures/<product>/recording.json` is written by the evaluation. Never edit it by hand. HealthCore's `LabelScanReplayTests` replays it. The `LabelScanEvaluation` target (expected values, recordings, scoring) is linked only by tests, never the app.
- **Scan Food from Foods** (its button, File > Scan Food…, drop and paste) queues the photos through `PendingScan.queue` and reads them in `PendingScanRunner`. It never reads in the sheet. Only Add Food in the Log reads right away (it goes on to the amount form), and plan 56's early work (prewarm, early OCR) runs only there.

### Barcodes

- GTIN rules (normalisation, check digits, restricted-circulation codes) and the bundled barcode files live in HealthCore (`GTIN`, `BarcodeCatalogue`).
- The lookup order across files (the device region's file first, else the Canadian one; never merge values between files) lives only in `BarcodeCatalogue.searchOrder`.
- **Never look a barcode up over the network.**
- Create a Food from bundled barcode data only through HealthStore's `BarcodeFoodStore`, and apply a scan's correction to it only through `Food.replaceLabel`.
- A food gets a barcode after creation only through `BarcodeFoodStore.keep`: Use Existing on Product Found (through `BarcodeFoodStore.useExisting`), Edit Food's Add Barcode…, and `PendingScan.resolve` with the review's barcode.
- Re-case bundled product names (all capitals) only through HealthCore's `ProductNameCasing`, never the values.
- A typed or corrected barcode is read only through HealthCore's `BarcodeEntry` (the `barcodeEntry` sheet), then goes on as a scanned one.
- The photo a barcode was read from is never kept (`ScanSlots.fill(from:except:)`).
- Only `PendingScanRunner` clears a label check that matches, through `PendingScan.clearIfLabelMatches`.

## Goals

- Weight goal maths (maintenance estimate, recommendation, projection, warnings, progress text) lives in HealthCore's `Goals/` (`MaintenanceEstimator`, `WeightGoalPlanner`, `CalorieGoalWarning`, `WeightGoalText`).
- Write the goal and profile only through HealthStore's `WeightGoal.set`/`clear`, `UserProfile.update` and, for values from Apple Health, `UserProfile.fill` (a profile saved on another device wins over it).
- Read them for screens only through `WeightGoalStatus.load`. Screens only draw its result.

## Apple Health

See [`docs/health-sync.md`](docs/health-sync.md).

- HealthKit code lives only in `Packages/HealthSync`. In its sources, only `HealthKitGateway` imports HealthKit. HealthSync is linked on iOS only, so app code imports it only under `#if os(iOS)`.
- Sync decisions (what to write, import or delete) belong in HealthCore's reconcilers (`WeightReconciler`, `FoodReconciler`, `ActivityReconciler`), not in the engine or UI.
- Every Health write carries a sync identifier (`HealthSyncIdentifier`) and version (`HKMetadataKeySyncIdentifier`, `HKMetadataKeySyncVersion`). Never write without them.
- Edit and delete synced records only through HealthStore's helpers, so versions are bumped and tombstones (`PendingHealthDeletion`) are recorded: `HealthRecords.delete`, `WeightEntry.update`, `FoodEntry.setAmount` and `refreshSnapshot`, `FoodEntry.setQuickCalories`, `Meal.setTimestamp`.
- Health-origin weights are read-only in the UI (no edit, no delete): HealthKit can't delete other sources' samples. They leave the app only when Health reports the deletion.
- Import Health weights with `WeightEntry.upsertFromHealth`, keyed by sample UUID. Never insert them directly.
- Query anchors live in the device-local `HealthSyncState` configuration and are never synced.

## Backups

See [`docs/guide/backup.md`](docs/guide/backup.md) and [`docs/backup-format.md`](docs/backup-format.md).

- The backup format, its encoding and decoding, and the CSV builders live in HealthCore (`HealthBackup`, `HealthBackupCodec`, `BackupCSV`). HealthStore only maps models to and from it (`BackupExporter`, `BackupRestorer`, `BackupService`).
- **Every schema change also extends the backup.** Add the field to `HealthBackup` as an optional, map it in the exporter and restorer, and list it in `BackupTests.theBackupCoversEveryStoredProperty`, which fails until you do.
- Adding an optional field doesn't bump `HealthBackup.currentFormatVersion`. Bump it only when existing data must be read differently, or when an older app would silently lose a whole kind of record on restore. Version 3 (saved restaurant menus) is the one bump made for that second reason, though its fields are optional. Keep decoding every earlier version. The committed fixtures must keep passing.
- The zip container (`ZipArchive`, CRC-32) is format-neutral and lives in `Sources/HealthCore/Archive/` with no dependency. From version 2, a backup is a `.htbackup` archive: `backup.json` plus photos as archive entries, never base64. Keep the version-1 JSON fixture and the version-2 and version-3 archive fixtures passing.
- Opened files (backups, shared recipes, menu PDFs) arrive through `RootView`'s `onOpenURL`, sorted by `OpenedFile`. A backup is restored only after the usual confirmation.
- A restore replaces only the app's own records. It never deletes or restores Health-origin weights or existing days of Active Energy (a Mac restore reaches the iPhone through iCloud, past its anchors), never resets query anchors, and skips records missing a required field (`BackupRestorePlan`).
- Restore from Backup…, Restore Previous Data… and Fresh Start… have no keyboard shortcut on purpose: they're rare and replace or erase all data. This is a recorded exception to the shortcut rule.
- **Fresh Start** (`BackupService.freshStart(removingHealthSamples:)`, built on `BackupRestorer.eraseAll`) restores an empty backup and also deletes every day of Active Energy, after the same safety copy. It writes no Health tombstones unless the user opts in, and only offers that on iOS with Health connected. Empty the store only through it.

## iCloud

See [`docs/icloud-sync.md`](docs/icloud-sync.md).

- **Never put iCloud or CloudKit entitlements in the default build.** They are selected by `HEALTHTRACKER_CLOUDKIT` in `Config/HealthTracker.xcconfig`, set from the uncommitted `Config/Local.xcconfig`.
- **Sync status.** The status rules, error causes, what may be copied, and the wording live in HealthCore's `ICloudSync/` (`ICloudSyncTracker`, `ICloudSyncFailure`, `ICloudSyncText`), on plain values. The app's `ICloudSyncMonitor` only gathers facts and `ICloudSyncSection` only draws. New code reads Core Data's sync events through `ICloudEvents`. Create the monitor before the model container.
- **Claim only what this device's own events support:** "Last sync completed", never that all data has arrived (a first sync comes in parts) or that another device has it. No Sync Now and no count of waiting changes: Apple's API has neither.
- The status record (`PreferenceKey.iCloudSync`) is device-local: never synced, in a backup or in the schema. Copied details never hold health data, record names or the account.
- The app writes to CloudKit only through SwiftData's mirroring. `ICloudContents` only reads CloudKit (record names and types, `desiredKeys: []`).
- **CI imports the schema into Development only** (`cloudkit-schema.yml`). Nothing imports into Production: the user deploys it in CloudKit Console.

## Welcome, What's New and reminders

- **Onboarding** ([`docs/guide/welcome.md`](docs/guide/welcome.md)): rules live in HealthCore's `Onboarding/` (`OnboardingRules`). State is device-local in `UserDefaults` (`PreferenceKey.onboarding`), never synced or in the backup format. Attach tips only through `.screenTip`.
- **The first launch's iCloud check.** When it is finished is decided only by HealthCore's `ICloudDownload`, never by the first record to arrive.
- **`SetupHold`.** While that launch's welcome is open, HealthStore's `SetupHold` keeps what it writes apart from records that sync in. A write to a single-record type (`UserProfile`, `WeightGoal`, a day's `CalorieGoal`) must check `SetupHold.current(for:)` before changing or deleting a record. The welcome logs its weight only through `WeightEntry.logFromWelcome`.
- **The welcome's number fields save by themselves** (on focus loss, Return and when their page closes), so Skip Setup and the last page's Skip ask before a typed, unsaved number is lost (`OnboardingRules.skipConfirmation`, issue #346). A number field on a welcome page reports itself with `reportsUnsavedField` and checks `UnsavedFields.savesFields` at the top of its save (`HealthTracker/Shared/UnsavedFields.swift`). A page with such fields needs a case in `WelcomeSkipConfirmation`.
- **What's New** ([`docs/releases.md`](docs/releases.md)): the notes are `CHANGELOG.md`, bundled by `project.yml` and read only through HealthCore's `Changelog`. Never write notes by hand in the app. Which releases an update shows is `OnboardingRules.whatsNew`. The version last seen is device-local, in the onboarding state.
- **Reminders.** Rules (what to schedule and when, skip rules, notification text) live in HealthCore's `ReminderPlanner`. `UserNotifications` code is iOS-only in the app (`HealthTracker/Reminders`), and reminder settings are device-local in `UserDefaults`, never synced or in the app's backup format.
- UI tests skip the welcome, tips and What's New unless launched with `-show-welcome YES`, `-show-tips YES` or `-show-whats-new YES`.

## Siri and Shortcuts

See [`docs/guide/siri.md`](docs/guide/siri.md).

- App Intents code lives in `Packages/HealthIntents` (Apple-only: AppIntents and CoreSpotlight; never UI frameworks or HealthKit). Its rules live in HealthCore (`SpokenFoodMatcher`, `SpokenLogTarget`, `SiriAnswers`) and are tested on Linux.
- Keep intents thin: decisions and writes go in `SiriActions`, which the package tests drive against an in-memory store.
- Intents run in the app process and write only through HealthStore's helpers (`FoodEntry.log`, `FoodEntry.logQuickCalories` and `move`, `WeightEntry.log` and `update`, `FoodEntry.setAmount`, `HealthRecords.delete`), inside `edit(undoManager: nil)`. Never `context.insert` or `context.delete` in HealthIntents.
- Intents never estimate or create Foods. An unmatched food logs nothing and offers New Food with the name. An item that states its own energy ("pizza, 260 calories each") logs a quick entry instead, asking each or in total when that's unclear.
- Deletes always confirm. Every intent sets `authenticationPolicy = .requiresAuthentication`.
- Siri and Shortcuts are system entry points, so they have no menu commands. This is a recorded exception to the menu-command rule: every action they reach already has one.

## Apple Watch

See [`docs/guide/apple-watch.md`](docs/guide/apple-watch.md).

- `HealthTrackerWatch/` links HealthCore only and keeps no store. It is embedded in the iOS app (`destinationFilters: [iOS]`), never the Mac app.
- **Message formats** and their rules live in HealthCore's `Watch/` folder: `WatchSnapshot` with today's meals, `WatchLogRequest` with its undo (`undoFood`, which names the log request to take back), `WatchQuickCaloriesEntry` (the Quick Calories number pad's digits, limits and text), `WatchSearchRequest` and `WatchSearchReply`, `WatchGlanceState` (Today's waiting states and their text), and the weight picker.
- **The iPhone's side** is HealthStore's `WatchLogging.swift` (the snapshot, search through `WatchSnapshotStore.search`, and what happens to each request, `WatchRequestHandler.handle`, tested in the macOS job) and the app's iOS-only `HealthTracker/Watch/WatchLink.swift` (WatchConnectivity, and the ledger in `UserDefaults`, only).
- **Search** covers only the user's own foods and recipes on the iPhone, never the bundled reference catalogue. Offline it filters the snapshot's foods (`WatchFoodSearch.filter`).
- **The watch never writes data itself.** Every log goes to the iPhone as a request and is written there by `WatchRequestHandler.handle` through `WatchLogRequest.apply`, inside `edit(undoManager: nil)`.
- **An undo is also a request.** The iPhone's `WatchRequestLedger` (device-local `UserDefaults`) keeps the `syncID`s of the entries each food or quick calories request created, and the undo deletes them through `WatchLogRequest.apply` (built on `HealthRecords.delete`) inside `edit(undoManager: nil)`.
- **Versioning.** A new `WatchLogRequest` payload bumps `currentFormatVersion`, and `decode` keeps reading every earlier version (`supportedFormatVersions`): the watch app updates after the iPhone app, and a request can wait in the queue across an update. Keep `WatchMessageTests.version1RequestsStillDecode` passing and add the new version's written form beside it.
- Today's gauge draws `WatchComplication`'s figures, so the watch face and the app agree.
- **Complications.** The widget extension `HealthTrackerWatchWidgets` links HealthCore only (never HealthStore or `HealthCoreReferenceData`) and is embedded in the watch app. The watch app keeps only the latest snapshot, in a file in the App Group (`WatchSnapshotFile`), for the widget to read. The complication's text, gauge and when the iPhone pushes an update live in HealthCore's `WatchComplication`. The widget only draws them.
- The App Group ID comes from `HEALTHTRACKER_WATCH_APP_GROUP` (`Config/HealthTrackerWatch.xcconfig`, overridable in `Config/Local.xcconfig`). Never hard-code it.
- CI builds the watch app as part of the iPhone build and runs no watch simulator. Don't add a watch CI job or watch UI tests without asking.

## Widgets

See [`docs/guide/widgets.md`](docs/guide/widgets.md).

- `HealthTrackerWidgets/` is the *Calories* widget for iPhone, iPad and Mac. It only draws and never writes. What it shows, when it changes and when the app reloads it live in HealthCore's `Widgets/` (`WidgetSnapshot`, `WidgetCalories`, `WidgetTimeline`), with the figures from `WatchComplication`, so the watch face agrees.
- Only the app's `WidgetUpdater` writes the App Group file (`WidgetSnapshotFile`), from HealthStore's `WidgetSnapshotStore`.
- **A day's figures are never shown on another day.** After midnight the widget waits for the app.
- **Figures stay hidden on a locked device.** Mark every figure `privacySensitive`, keep the extension's Data Protection entitlement, and never put invented figures in the placeholder.
- The App Group ID comes from `HEALTHTRACKER_APP_GROUP` (`Config/AppGroup.xcconfig`). Never hard-code it. An unsigned Mac build must not touch the group, or macOS asks the user about it.
- The widget's link is a system entry point, so it has no menu command. This is a recorded exception: View > Today (⌘1) does the same.

## UI

- **UI text** (labels, messages, menu items, VoiceOver, Siri, permission prompts): follow [`docs/ui-text.md`](docs/ui-text.md), its rules and its glossary.
- Shown and spoken text uses curly apostrophes (’). `.github/scripts/check-ui-apostrophes.sh` checks it in CI's Linux job. Exceptions go only in its allowlist (`ui-apostrophe-allowlist.txt`), each with a reason.
- **Sheets from toolbar buttons.** A view whose toolbar button presents a sheet must read the presentation state in its body (`.observes(sheet == nil)`). On macOS, a toolbar action's write to state the view only passes on as a binding doesn't re-render the view, so the sheet never appears (issue #34).
- **Context menus on several rows.** In a list's `contextMenu(forSelectionType:)`, an item that acts on several rows reads them in its action from `SelectionMenuTarget.current` (`HealthTracker/Shared/SelectionMenuTarget.swift`, rule in HealthCore's `SelectionMenuRule`), never from the rows the menu was built for. On the Mac, a click on one of several selected rows deselects the others only after the double-click interval, which can be under an open menu (issue #425).
- **Open forms.** A sheet on a main window counts in the window's `OpenForms` (`HealthTracker/App/OpenForms.swift`): put `.countsAsOpenForm()` on its content, and `.countsAsOpenForm(while:)` on the presenter when one sheet can hand over to another. A form that opens on its own, not from a button or menu command (an opened file, photos that finish loading, a tapped reminder), waits its turn in `RootView.presentNext`.
- **Menu commands and open forms.** A menu command that opens a sheet, or changes what is behind one, runs its action through the focused window's `openForms.ifNoFormIsOpen { … }`, so it never replaces an open form (issue #436). Never disable a command, or withhold its focused value, because a form is open: on macOS, SwiftUI sometimes drops the menu update when the form closes, and the command stays off. The exception is the Log's Cut, Copy and Paste, which must leave ⌘X, ⌘C and ⌘V to an open form's text fields.
- **Inspectors.** Apply SwiftUI's `.inspector` only through `inspectorColumn(isAvailable:…)` (`SectionInspector.swift`), off where the column can't show: even unshown, it breaks iPhone large titles on scroll (#272). `scripts/check-ui-patterns.sh` (CI's Linux job) enforces it, and `ScrollingTests` covers the screens.

### The Mac app

The Mac app should be "Mac-assed": every macOS feature gets menu-bar commands with keyboard shortcuts, works with undo, and works with multiple windows.

Recorded exceptions:

- Help > Food Data Sources, Help > What's New in HealthTracker and Help > Show Welcome and Tips Again have no shortcut, because Help items conventionally have none.
- HealthTracker > About HealthTracker has no shortcut, because About items conventionally have none.
- Add Food's quick-log buttons and its Done button have no menu command or shortcut, because they act within a modal dialog, like its Save and Cancel. Done closes with Escape, each log has the banner's Undo button and, once Add Food is closed, Edit > Undo (⌘Z), and the buttons are reachable with Full Keyboard Access.
- Settings > Backup & Restore > Developer > Sample Data (Debug builds without iCloud only) has no menu command or shortcut, because it's a developer tool that replaces all data. It isn't undoable either. Restore Previous Data reverses it.
- Settings > Backup & Restore > iCloud Sync > Copy Details has no menu command or shortcut, because it's a troubleshooting button that shows only while sync has a problem.
- `-initialize-cloudkit-schema` (Debug builds with iCloud only) is a launch argument with no menu command or shortcut, because it's a developer tool that has Core Data create its own CloudKit Development schema, to check the generated schema file against.
- A restaurant's Open Link row has no menu command or shortcut, because it's a link in the screen's content that opens the menu's source in the browser, reachable with Full Keyboard Access.
- The exceptions recorded in other sections: File > Share Recipe…, the restore and Fresh Start commands, Siri and Shortcuts, and the widget.

## Build and project

- The Xcode project is generated. Edit `project.yml` and run `xcodegen generate`. Never commit `*.xcodeproj` or `*.xcworkspace`.
- `HealthTracker/Info.plist` is run through the C preprocessor (for the Debug commit hash, `scripts/stamp-git-commit.sh`). Keep it preprocessor-safe: no odd number of apostrophes on a line, no line starting with `#`, no `/*` and no trailing `\`.
- Plans live in `.ai/strikethroo` and are run with the `/st-*` skills. Don't ignore or delete those files.
- **Licence.** GPL-3.0-or-later with an App Store additional permission (`LICENSE`, `LICENSE-EXCEPTION.md`). Never change `LICENSE` from the canonical GPLv3 text.
- **Dependencies and data.** Any new dependency must be GPLv3-compatible and must not conflict with App Store distribution. Flag it before adding. The same licence check applies to any new bundled data source. Data keeps its own licence and credits ([`docs/data-sources.md`](docs/data-sources.md)).

## Tests and CI

See [`docs/ci.md`](docs/ci.md) and [`docs/ui-tests.md`](docs/ui-tests.md).

- Run `swift test` in `Packages/HealthCore` before pushing.
- App and UI code (`HealthTracker/`, `HealthTrackerTests/`) can't be built in the Linux VM. It is only verified by CI, on a Mac, or on a Mac VM. Say so rather than claiming it works.
- **CI fails on any build warning** (app, tests and packages). Write warning-free code. There's no escape hatch. The Apple jobs check warnings straight after the build, so a warning fails them before any test runs.
- CI (`.github/workflows/ci.yml`) runs on every push and pull request at https://github.com/deviantintegral/healthtracker. Lint workflow changes with `actionlint`.
- Run `scripts/check-ui-test-map.sh` before pushing a change to the map, a UI test class or a feature folder. CI runs it too.

### UI tests

- **Gate or evidence.** A test that only takes screenshots of an appearance or a state, and asserts nothing a gate test or package test doesn't, is an evidence test named `testEvidence…`. Everything else is a gate test.
- **Evidence tests** launch once per seed and switch the colour scheme in place with `setAppearance(_:in:)`. Never relaunch only to change the colour scheme. Larger text keeps its `-UIPreferredContentSizeCategoryName` launch argument.
- **Every launch costs time,** and CI reports each class against a budget. Put a new gate check into the existing flow with the same launch settings instead of a new test with its own launch.
  - A merged flow labels its stages with `XCTContext.runActivity`, and its parts stay within 180 s of iPhone CI time.
  - Helper loops stop when they are done. Never `for … where`, which keeps scanning.
  - A new class gets a line in `.github/scripts/ui-test-budget.txt`.
  - Answer a launch-budget warning by extending a flow or by raising the line on purpose. The report never fails a run.
- **Time allowance.** Each test has a 5-minute execution time allowance. A test that needs longer sets `executionTimeAllowance`, 10 minutes at most.
- **A new feature folder** needs a map entry in `ui-test-selection.sh`, or a change in it runs the core set (`--check` warns).

### What a pull request runs

- A pull request runs the unit tests, `SmokeTests`, the changed UI test classes and, when a changed path reaches it, the core set (`SmokeTests`, `LoggingFlowTests`, `AddFoodTests`, `TodayTests`). Then it runs the classes the map in `.github/scripts/ui-test-selection.sh` gives its changed files, up to a cap of 450 seconds of the durations table (about 9 to 11 minutes).
- Deferred classes are named in the `changes` job's step summary and run in the next full run on `main`.
- Only `HealthTrackerUITests/UITestSupport.swift` (and the `ui-evidence` label) runs every gate test on a pull request.
- **Draft pull requests** run only `changes` and `linux`. The Apple jobs wait until the pull request is ready. A ready pull request runs one macOS job and one iPhone job (two iPhone shards only in a run of every gate test).
- **Docs-only commits** after a green Apple run skip the Apple jobs.
- **Evidence and iPad.** CI runs evidence tests only for the UI test classes a pull request changes, and the iPad job only with the `ui-evidence` label (also nightly and manual runs). Add the label once when the code is final, re-run, and remove it after.
- **A pull request run doesn't prove every screen works.** This is an accepted trade-off: a regression in a class it didn't run is found by the next full run on `main`.
- **Full runs.** Every gate test runs every 4 hours (00, 08, 12, 16 and 20 UTC) when `main` has changed since the newest completed scheduled run, and everything runs nightly at 04:00 UTC. A failed push to `main`, 4-hourly or nightly run reports to the "Full CI run failed" issue. A scheduled run's report links the commits since the last scheduled run that passed.
- **Quarantine.** Known-failing tests are listed in `.github/scripts/ui-test-quarantine.txt` (`Class/test #ISSUE`). Blocking runs skip them, and a non-blocking step runs them in 4-hourly and nightly runs and in pull requests that change the test's file.

### Mac VMs

Two Mac VMs, `utm-mac-1` and `utm-mac-2` (UTM, reached over SSH; [`docs/mac-vm.md`](docs/mac-vm.md)), are available alongside GitHub Actions for building and testing Apple code before pushing. `run.sh` picks a free one. Either may be off.

- Use `scripts/mac-vm/run.sh` with `packages` (about 40 s), `build` (CI's build warnings check on a macOS and an iPhone build, no tests), `macos` or `ios` (gate tests; `--evidence` adds every evidence test), `ipad`, or `sh CMD...`.
- **For app changes,** run the package tests, `build`, and `ios --changed` / `macos --changed` (they select tests as the pull request will, from the files you changed), and leave the full UI suites to CI.
- **Exit status 75** means no VM was available and nothing ran: push and let CI test it. Don't treat 75 as a failure or wait for the VM to come up.
- A VM runs up to three jobs at once, in lanes: one macOS UI run, one simulator run (`ios`, `ipad`) and one compile job (`packages`, `build`, and the build step of a UI run). `sh` and `all` take the whole VM. `run.sh` waits up to 30 minutes for whichever VM frees a lane first.
- For targeted package tests use `run.sh packages PKG --filter …`, not `sh swift test …`.
- Each job first removes checkouts unused for 3 days (more while the guest has under 25 GiB free, never one used in the last hour) with their DerivedData, and prints what it removed.
- A pass on the VM doesn't replace CI. Still wait for CI before merging.
- Vision OCR and Apple Intelligence don't work in a VM, as on CI.

### TestFlight

Only `.github/workflows/testflight.yml` signs, with secrets from the `testflight` environment after approval, never on pull requests. It, not `Local.xcconfig`, turns iCloud on for uploaded builds. Before the upload job it calls `cloudkit-schema.yml`, and fails when CloudKit's Production schema lacks anything in the schema file, differs from it or can't be checked. See [`docs/testflight.md`](docs/testflight.md).

## Documentation

- A change that alters what the app does updates the feature's page in `docs/guide/`. A change to how the app is built or tested updates the page in `docs/`, and this file when a rule changes.
- Keep `README.md` short. It says what the app is and links to the pages. Detail belongs on a page.
- A new page gets a line in [`docs/README.md`](docs/README.md).
- Follow [`docs/writing-guide.md`](docs/writing-guide.md).

## Commits and pull requests

- Use [Conventional Commits](https://www.conventionalcommits.org/) for every commit and pull request title, for example `feat(log): add meal editing` or `fix(ci): …`. release-please builds the changelog and version from them.
- **Titles are release notes.** The app's What's New shows them. Word a `feat`, `fix` or `perf` title for the people using the app, and give work they can't see a scope in `Changelog.hiddenScopes` (add a new such scope there). See [`docs/releases.md`](docs/releases.md).
- **64 characters or fewer** for every pull request title and commit subject, type and scope included. GitHub cuts a subject at 72 characters and moves the rest into the description, and squash-merging appends ` (#NNN)`. Name the one main change and put the rest in the body: `fix(scanning): disable Save until a barcode is found`, not `… and shorten scan instructions`. Count with `printf '%s' "$TITLE" | wc -m` before creating or renaming a pull request. CI's title check fails longer titles.
- Never push to `main`. Every change goes through a pull request, even when self-merging.
- Open pull requests as drafts and iterate with the Mac VMs. Mark the pull request ready (`gh pr ready`) when the work is done, at once if `run.sh` exits 75: only ready pull requests run the Apple jobs.
- Pull requests are squash-merged (the only merge method enabled). The title becomes the commit on `main`, and the body becomes its message, so write both for someone reading the history later.
- Keep pull requests focused: one plan, or one fix, each. Commits inside a pull request can be granular. They stay visible on the pull request but don't reach the changelog.
- **Body:** a Summary, what changed and why, Verification (what was run, its result, and what is **unverified**), and Screenshots for UI-visible work (see the Strikethroo POST_EXECUTION hook). Say "None" when there is no UI.
- Wait for CI to pass before merging. If something can't be checked in CI, say so in the body.
- **Flakes.** A failed test is a flake only with a link to a run on `main` where the same test failed without the pull request's change. Then open a quarantine pull request (add it to `ui-test-quarantine.txt`) instead of re-running. Without that link the failure is the pull request's. Never merge past a red required check.
- Don't merge `main` into a ready pull request unless GitHub reports a conflict. A branch needn't be up to date, and each merge cancels the run in progress.
- Push the plan-archive commit with the last code push, or after the run is green, so it doesn't start another run.
- An agent that delegates a stream of work sets a wake-up timer for each stream and re-sets it until the stream reports.
- `main` is protected by the `main` repository ruleset: pull requests only, squash only, linear history, required CI checks and resolved conversations, and no force-push or deletion. Admins can bypass it only when merging a pull request. Use `gh pr merge --admin` only for release-please pull requests, which get no CI run.
- Release pull requests from release-please (`chore(main): release …`) only change `CHANGELOG.md`, `.release-please-manifest.json` and `project.yml`'s `MARKETING_VERSION`. Merging one tags a GitHub release.

## Commands

```sh
# Linux or Mac: HealthCore tests
cd Packages/HealthCore && swift test

# Mac: HealthStore tests (SwiftData, Apple-only)
swift test --package-path Packages/HealthStore

# Mac: regenerate the CloudKit schema file after a model change (from Linux: docs/development.md)
swift run --package-path Packages/HealthStore CloudKitSchemaGenerator

# Mac: LabelScanning tests (stubbed model; CI runs these too)
swift test --package-path Packages/LabelScanning

# Apple Intelligence Mac: label scanning accuracy on the fixtures
LABEL_SCANNING_EVALUATION=1 swift test --package-path Packages/LabelScanning --filter Evaluation

# Mac: HealthSync tests (HealthKit engine against the fake gateway)
swift test --package-path Packages/HealthSync

# Mac: HealthIntents tests (Siri actions and Spotlight indexing, in-memory store)
swift test --package-path Packages/HealthIntents

# Linux or Mac: regenerate the bundled reference foods (downloads pinned files; not in CI).
# An empty diff means the pins and rules reproduce the committed file.
cd Packages/HealthCore && swift run -c release ReferenceFoodsGenerator && git diff --exit-code
# The same for the Canadian barcode file (needs `uv`; downloads about 7.8 GB).
cd Packages/HealthCore && swift run -c release ReferenceFoodsGenerator --barcodes && git diff --exit-code
# The same for the US barcode file (needs `unzip`; downloads about 450 MB).
cd Packages/HealthCore && swift run -c release ReferenceFoodsGenerator --barcodes --region US && git diff --exit-code

# Mac: generate the project
xcodegen generate

# Mac: tests on the iOS Simulator (CI picks the simulator at run time; use any available iPhone)
xcodebuild test -project HealthTracker.xcodeproj -scheme HealthTracker \
  -destination 'platform=iOS Simulator,name=iPhone 17,OS=latest' \
  CODE_SIGNING_ALLOWED=NO

# Mac: tests on macOS
xcodebuild test -project HealthTracker.xcodeproj -scheme HealthTracker \
  -destination 'platform=macOS' \
  CODE_SIGN_IDENTITY=- CODE_SIGNING_REQUIRED=NO DEVELOPMENT_TEAM=""
```
