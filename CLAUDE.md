# CLAUDE.md

Multiplatform SwiftUI app (iOS + macOS) with its logic in a Foundation-only Swift package. See README.md for setup.

## Conventions

- Put logic in `Packages/HealthCore`. It must not import Apple-only frameworks (SwiftUI, HealthKit, etc.), so it builds and tests on Linux.
- Persistence lives in `Packages/HealthStore`. It is Apple-only (SwiftData) and never imports SwiftUI, UIKit or AppKit.
- SwiftData models must work with CloudKit mirroring: no `@Attribute(.unique)`, every stored property optional or defaulted, every relationship optional, no `.deny` delete rules. Once the CloudKit schema is deployed to Production, changes are additive only (add, never rename or remove).
- Every schema change adds a new `VersionedSchema` and lists it in `HealthStoreMigrationPlan`.
  `SchemaV2` replaced `SchemaV1` (a probe model) outright before any real data existed. That was a one-time exception: from now on, keep old versions and add migration stages.
- Nutrition maths (scaling, daily totals, remaining calories, unit conversion) lives in HealthCore. Daily totals are computed, never stored.
- Chart and trend aggregation (ranges, weekly buckets, averages, the weight trend's smoothing) lives in HealthCore's `TrendReport`. Trends views only draw it.
- Weight goal maths (maintenance estimate, recommendation, projection, warnings, progress text) lives in HealthCore's `Goals/` (`MaintenanceEstimator`, `WeightGoalPlanner`, `CalorieGoalWarning`, `WeightGoalText`). Write the goal and profile only through HealthStore's `WeightGoal.set`/`clear` and `UserProfile.update`, and read them for screens only through `WeightGoalStatus.load`. Screens only draw its result.
- Add a nutrient by adding a case to `Nutrient` in HealthCore. Nutrient values are stored as JSON keyed by its raw value, so no schema change is needed.
- Re-logging and pasting create entries only through `FoodEntry.relog` and the HealthStore helpers built on it (`FoodEntry.logAgain`, `Meal.logAgain`, `Meal.paste(_:)`), so the snapshot rule (current label, else the old snapshot) stays in one place. Move entries into another meal (Cut and Paste, drag and drop, Siri) only through `Meal.moveIn` (built on `FoodEntry.move`, which Siri's move also uses): it keeps `createdAt` (Recents and Siri read it as "last logged"), bumps the Health sync version and deletes an emptied source meal. Paste into the Log's empty meal only through `Meal.paste(_:moving:intoNewMealAt:…)`. Move To (context menus, Food > Move To and its ⌃⌘1–4) goes through the Log's `transfer` onto those two; the logged-food editor's Meal and Date fields go through HealthStore's `FoodEntry.move(_:toDay:mealType:…)` (destination from HealthCore's `MealDestinationRule`), also built on `FoodEntry.move`. Move To's targets and labels are HealthCore's `MoveToRule`. Rules for recents, prefilled amounts, target meals and the Log clipboard (`LogClipboardContent`, `LogClipboardRule`) live in HealthCore's `QuickLogging`. The amount units (g, ml and every named size), unit switching, the ½ step and the default amount (last unit, else the label serving, else ml for drinks, else g) live in HealthCore's `AmountRules`; screens only draw them. Grams and millilitres convert only through a size that measures both (`ServingScaler.gramsPerMilliliter`), never a guessed density; reference portions get their volume from `PortionRules.milliliters`.
- Quick Calories: a `FoodEntry` with no Food and `isQuickCalories` (SchemaV14) holds a typed name and energy (and optional macros) in its snapshot; it never creates a Food. Its rules (limits, per-serving and total energy, the spoken forms) live in HealthCore's `QuickCalories` and `SpokenQuickCalories`. Create one only through `FoodEntry.logQuickCalories` (the form, `SiriActions.logQuickCalories`) or `FoodEntry.log` with a `SpokenLogItem(quickCalories:)`, and edit it only through `FoodEntry.setQuickCalories`. `relog` keeps the flag, so Log Again, Paste and Move keep a quick entry quick; `refreshSnapshot` leaves it alone and `RecipeIngredientDraft.drafts(from:)` skips it (Save as Recipe). The form is `QuickCaloriesForm` (Add Food's toolbar button and empty states, the meals' "Log Quick Calories…", Food > Log Quick Calories… ⌥⌘E); edit one through "Edit Quick Calories…" and the Mac/iPad inspector, never the amount form.
- Undo is recorded by the app, not SwiftData: make user edits through `ModelContext.edit(undoManager:_:)` (HealthStore's `ModelUndo.swift`), which saves and registers the undo. Never set `ModelContext.undoManager`: SwiftData's own undo isn't saved. A new stored property on a user-edited model goes into its extension in `UndoableModels.swift`; `ModelUndoTests.undoCoversEveryStoredProperty` fails until it does.
- Recipes: recipe maths (sums, per-serving values, incomplete nutrients) and graph rules (loop check, candidates, recalculation order) live in HealthCore (`RecipeCalculator`, `RecipeGraph`). Write recipes, and save or delete any `Food`, only through HealthStore's `RecipeStore` (`save`, `foodDidChange` in the same edit as a Food change, `delete`), so recipes containing the food are recalculated in one undoable change.
  - Shared recipe files (README "Recipes", `docs/backup-format.md`) are built and read only through HealthCore's `SharedRecipe` and `SharedRecipeCodec` and HealthStore's `RecipeShareExporter` and `RecipeShareImporter`. A new `HealthBackup.Food` or `RecipeIngredient` field must be listed as shared or private in `RecipeShareExporterTests.everyBackupFoodAndIngredientFieldIsSharedOrPrivate`, which fails until you do (and `RecipeShareExporter.shared` strips the private ones). An import reuses a user's food only through `ReferenceFoodStore`, the barcode lookup, or the user's own choice of a suggestion; recipes are always added new. Its new plain foods are inserted directly, as `BarcodeFoodStore` does, because no recipe contains them yet; its recipes go through `RecipeStore.save`. File > Share Recipe… has no shortcut, as a share submenu: a recorded exception to the shortcut rule below.
- Add Food (`EntryForm`) logs only through HealthStore's `FoodEntry.log(_:amount:into:orNewMealOf:…)`, from its amount screen and its quick-log buttons, inside one `ModelContext.edit(undoManager:_:)` per food. It stays open after a log; later logs go into the meal its first log made (kept in its state, resolved with `liveModel`). Undo banners (`ActionBanner` in `HealthTracker/Shared/`) use `expiresOnUndoChange(of:)`, so their Undo only ever undoes their own change.
- Empty meals in the Log are UI state only (rules in HealthCore's `EmptyMeals`, the view's `EmptyMeal`). The Log lists a day's meals in `EmptyMeals.displayOrder`: saved meals by time, empty ones at their set or typical time. The Log inserts a `Meal` only together with its first entry (`EntryForm`); never store an empty meal from the Meal form.
- Today shows today's log through `LogView`'s Today mode (`LogView.Mode.today`), between its calorie summary and nutrients. Change a day's meal list, its editing or its inspector in `LogView` once for both; never copy Log views into `Today/`.
- Write per-day records only through their helpers: `DailyActivityStore.upsert` (updates the day's record and deletes sync duplicates) and `CalorieGoal.set` (updates that day's goal instead of adding one). Reads pick one record consistently when sync creates duplicates.
- Copy a reference food into the user's foods only through `ReferenceFoodStore.food(for:in:)`, which reuses the copy with the same `Food.referenceID` (the oldest, if sync made several). Wrap it and what follows (logging, adding an ingredient, favouriting) in one `ModelContext.edit(undoManager:_:)`.
- The bundled data files and the only code that loads them (`ReferenceCatalogue.bundled`, `BarcodeCatalogue.bundled`) live in HealthCore's `HealthCoreReferenceData` target and product. Only the iOS and macOS app and HealthStore link it. The Apple Watch app links `HealthCore` only, never HealthStore or `HealthCoreReferenceData`, so it carries no data files (CI's `.github/scripts/check-app-bundles.sh` checks the built apps). HealthCore itself has no resources.
- `HealthCoreReferenceData/Resources/ReferenceFoods.json` is generated by `ReferenceFoodsGenerator` from the pins in `PinnedSources.swift` and the mappers in `ReferenceFoodSources` (every source row with an energy value ships), `HealthCoreReferenceData/Resources/Barcodes-CA.bin` by `ReferenceFoodsGenerator --barcodes` from the Open Food Facts pin, and `HealthCoreReferenceData/Resources/Barcodes-US.bin` by `ReferenceFoodsGenerator --barcodes --region US` from the FDC Branded Foods pin (`FDCBrandedMapper`). Never edit any of them by hand.
- Reference food search order lives in HealthCore's `ReferenceCatalogue`. Everyday forms of staples ("milk" → fluid 2% milk) and the processed-form words that rank after plain names live in `EverydayForms`, which lists reference IDs only and never edits data; `BundledCatalogueTests` fails when a listed ID is missing or no longer matches its staple.
- Never modify Canadian Nutrient File values (Health Canada's terms); they may only be re-expressed per serving. Never merge values across sources.
- Label scanning code lives in `Packages/LabelScanning` (Apple-only: Vision, Foundation Models; never UI frameworks). Its rules (normalisation, checks) live in HealthCore and are tested on Linux.
- Scan Food from Foods (its button, File > Scan Food…, drop and paste) queues the photos through `PendingScan.queue` and reads them in `PendingScanRunner`; it never reads in the sheet. Only Add Food in the Log reads right away (it goes on to the amount form), and plan 56's early work (prewarm, early OCR) runs only there.
- Never auto-save AI output. A scan only pre-fills the food form; the user reviews and saves.
- Duplicate Food matching lives in HealthCore (`DuplicateMatcher`, which also matches by barcode: a new food from a scan never takes a barcode another food has). Merge Foods only through HealthStore's `Food.merge` (it repoints entries and recipe ingredients, recalculates recipes, and refuses a merge that would make a recipe contain itself; never edit entry snapshots), and update a Food from a scan only through `Food.replaceLabel` (it recalculates recipes too). Recipes are never duplicate candidates. The scan review never merges or overwrites without the user's choice.
- Barcodes (README "Barcodes"): GTIN rules (normalisation, check digits, restricted-circulation codes) and the bundled barcode files live in HealthCore (`GTIN`, `BarcodeCatalogue`). The lookup order across files (the device region's file first, else the Canadian one; never merge values between files) lives only in `BarcodeCatalogue.searchOrder`. Create a Food from bundled barcode data only through HealthStore's `BarcodeFoodStore`, and apply a scan's correction to it only through `Food.replaceLabel`. Never look a barcode up over the network.
- No network calls in the scanning pipeline unless a build-flagged model tier is chosen (`HEALTHTRACKER_PCC`). Add model tiers only through Foundation Models' `LanguageModel` protocol, passed to `LabelScanner` as a `ScanModel`.
- Reminder rules (what to schedule and when, skip rules, notification text) live in HealthCore's `ReminderPlanner`. `UserNotifications` code is iOS-only in the app (`HealthTracker/Reminders`), and reminder settings are device-local in `UserDefaults` (never synced or in the app's backup format).
- Onboarding (README "Welcome and tips"): rules live in HealthCore's `Onboarding/` (`OnboardingRules`). State is device-local in `UserDefaults` (`PreferenceKey.onboarding`), never synced or in the backup format. Attach tips only through `.screenTip`. UI tests skip the welcome and tips unless launched with `-show-welcome YES` / `-show-tips YES`.
- Apple Health (README "Health integration"):
  - HealthKit code lives only in `Packages/HealthSync` (in its sources, only `HealthKitGateway` imports HealthKit). HealthSync is linked on iOS only, so app code imports it only under `#if os(iOS)`.
  - Sync decisions (what to write, import or delete) belong in HealthCore's reconcilers (`WeightReconciler`, `FoodReconciler`, `ActivityReconciler`), not in the engine or UI.
  - Every Health write carries a sync identifier (`HealthSyncIdentifier`) and version (`HKMetadataKeySyncIdentifier`, `HKMetadataKeySyncVersion`). Never write without them.
  - Edit and delete synced records only through HealthStore's helpers, so versions are bumped and tombstones (`PendingHealthDeletion`) are recorded: `HealthRecords.delete`, `WeightEntry.update`, `FoodEntry.setAmount` and `refreshSnapshot`, `FoodEntry.setQuickCalories`, `Meal.setTimestamp`.
  - Health-origin weights are read-only in the UI (no edit, no delete): HealthKit can't delete other sources' samples. They leave the app only when Health reports the deletion.
  - Import Health weights with `WeightEntry.upsertFromHealth`, keyed by sample UUID. Never insert them directly.
  - Query anchors live in the device-local `HealthSyncState` configuration and are never synced.
- Backups (README "Backup and export", `docs/backup-format.md`):
  - The backup format, its encoding and decoding, and the CSV builders live in HealthCore (`HealthBackup`, `HealthBackupCodec`, `BackupCSV`). HealthStore only maps models to and from it (`BackupExporter`, `BackupRestorer`, `BackupService`).
  - Every schema change also extends the backup: add the field to `HealthBackup` as an optional, map it in the exporter and restorer, and list it in `BackupTests.theBackupCoversEveryStoredProperty`, which fails until you do.
  - Adding an optional field doesn't bump `HealthBackup.currentFormatVersion`. Bump it only when existing data must be read differently, and keep decoding every earlier version (the committed fixtures must keep passing).
  - The zip container (`ZipArchive`, CRC-32) is format-neutral and lives in `Sources/HealthCore/Archive/` with no dependency. A version-2 backup is a `.htbackup` archive: `backup.json` plus photos as archive entries, never base64. Keep both the version-1 JSON and version-2 archive fixtures passing.
  - Opened backup files arrive through `RootView`'s `onOpenURL` and are restored only after the usual confirmation.
  - A restore replaces only the app's own records. It never deletes or restores Health-origin weights or existing days of Active Energy (a Mac restore reaches the iPhone through iCloud, past its anchors), never resets query anchors, and skips records missing a required field (`BackupRestorePlan`).
  - Restore from Backup…, Restore Previous Data… and Fresh Start… have no keyboard shortcut on purpose: they're rare and replace or erase all data. This is a recorded exception to the shortcut rule below.
  - Fresh Start (`BackupService.freshStart(removingHealthSamples:)`, built on `BackupRestorer.eraseAll`) restores an empty backup and also deletes every day of Active Energy, after the same safety copy. It writes no Health tombstones unless the user opts in, and only offers that on iOS with Health connected. Empty the store only through it.
- Siri and Shortcuts (README "Siri and Shortcuts"):
  - App Intents code lives in `Packages/HealthIntents` (Apple-only: AppIntents and CoreSpotlight; never UI frameworks or HealthKit). Its rules live in HealthCore (`SpokenFoodMatcher`, `SpokenLogTarget`, `SiriAnswers`) and are tested on Linux.
  - Keep intents thin: decisions and writes go in `SiriActions`, which the package tests drive against an in-memory store.
  - Intents run in the app process and write only through HealthStore's helpers (`FoodEntry.log`, `FoodEntry.logQuickCalories` and `move`, `WeightEntry.log` and `update`, `FoodEntry.setAmount`, `HealthRecords.delete`), inside `edit(undoManager: nil)`. Never `context.insert` or `context.delete` in HealthIntents.
  - Intents never estimate or create Foods: an unmatched food logs nothing and offers New Food with the name. An item that states its own energy ("pizza, 260 calories each") logs a quick entry instead, asking each or in total when that's unclear. Deletes always confirm. Every intent sets `authenticationPolicy = .requiresAuthentication`.
  - Siri and Shortcuts are system entry points, so they have no menu commands. This is a recorded exception to the menu-command rule below: every action they reach already has one.
- UI is SwiftUI plus Apple frameworks. Use AppKit or UIKit only through representables when SwiftUI lacks a capability. No cross-platform UI toolkits.
- UI text (labels, messages, menu items, VoiceOver, Siri, permission prompts): follow `docs/ui-text.md` (rules and glossary).
  Shown and spoken text uses curly apostrophes (’). `.github/scripts/check-ui-apostrophes.sh` checks it in CI's Linux job; exceptions go only in its allowlist (`ui-apostrophe-allowlist.txt`), each with a reason.
- UI tests (README "UI test selection"): a test that only takes screenshots of an appearance or a state, and asserts nothing a gate test or package test doesn't, is an evidence test named `testEvidence…`. Everything else is a gate test. A PR runs the unit tests, `SmokeTests`, the changed UI test classes and, when a changed path reaches it, the core set (`SmokeTests`, `LoggingFlowTests`, `AddFoodTests`, `TodayTests`), then the classes the map in `.github/scripts/ui-test-selection.sh` gives its changed files, up to a cap of 450 seconds of the durations table (about 9 to 11 minutes). Deferred classes are named in the `changes` job's step summary and run in the next full run on `main`. Only `HealthTrackerUITests/UITestSupport.swift` (and the `ui-evidence` label) runs every gate test on a PR. An evidence test launches once per seed and switches the colour scheme in place with `setAppearance(_:in:)`; never relaunch only to change the colour scheme. Larger text keeps its `-UIPreferredContentSizeCategoryName` launch argument.
  - Every launch costs time, and CI reports each class against a budget (README "UI test time budget"). Put a new gate check into the existing flow with the same launch settings instead of a new test with its own launch. A merged flow labels its stages with `XCTContext.runActivity`, and its parts stay within 180 s of iPhone CI time. Helper loops stop when they are done (never `for … where`, which keeps scanning). A new class gets a line in `.github/scripts/ui-test-budget.txt`. Answer a launch-budget warning by extending a flow or by raising the line on purpose. The report never fails a run.
- A view whose toolbar button presents a sheet must read the presentation state in its body (`.observes(sheet == nil)`). On macOS, a toolbar action's write to state the view only passes on as a binding doesn't re-render the view, so the sheet never appears (issue #34).
- Apply SwiftUI's `.inspector` only through `inspectorColumn(isAvailable:…)` (`SectionInspector.swift`), off where the column can't show: even unshown, it breaks iPhone large titles on scroll (#272). `scripts/check-ui-patterns.sh` (CI's Linux job) enforces it; `ScrollingTests` covers the screens.
- The Mac app should be "Mac-assed": every macOS feature gets menu-bar commands with keyboard shortcuts, works with undo, and works with multiple windows.
  Recorded exception: Help > Food Data Sources has no shortcut, because Help items conventionally have none.
  Recorded exception: HealthTracker > About HealthTracker has no shortcut, because About items conventionally have none.
  Recorded exception: Add Food's quick-log buttons and its Done button have no menu command or shortcut, because they act within a modal dialog, like its Save and Cancel: Done closes with Escape, each log has the banner's Undo button and, once Add Food is closed, Edit > Undo (⌘Z), and the buttons are reachable with Full Keyboard Access.
  Recorded exception: Help > Show Welcome and Tips Again has no shortcut, because Help items conventionally have none.
  Recorded exception: Settings > Backup & Restore > Developer > Sample Data (Debug builds without iCloud only) has no menu command or shortcut, because it's a developer tool that replaces all data. It isn't undoable either; Restore Previous Data reverses it.
- Never put iCloud/CloudKit entitlements in the default build. They are selected by `HEALTHTRACKER_CLOUDKIT` in `Config/HealthTracker.xcconfig`, set from the uncommitted `Config/Local.xcconfig`.
- `HealthTracker/Info.plist` is run through the C preprocessor (for the Debug commit hash, `scripts/stamp-git-commit.sh`). Keep it preprocessor-safe: no odd number of apostrophes on a line, no line starting with `#`, no `/*` and no trailing `\`.
- The Xcode project is generated. Edit `project.yml` and run `xcodegen generate`. Never commit `*.xcodeproj` or `*.xcworkspace`.
- Run `swift test` in `Packages/HealthCore` before pushing.
- App and UI code (`HealthTracker/`, `HealthTrackerTests/`) can't be built in the Linux VM. It is only verified by CI, on a Mac, or on a Mac VM. Say so rather than claiming it works.
- Two Mac VMs, `utm-mac-1` and `utm-mac-2` (UTM, reached over SSH; `docs/mac-vm.md`), are available alongside GitHub Actions for building and testing Apple code before pushing. `run.sh` picks a free one. Either may be off.
  - Use `scripts/mac-vm/run.sh` with `packages` (about 40 s), `build` (CI's build warnings check on a macOS and an iPhone build, no tests), `macos` or `ios` (gate tests; `--evidence` adds every evidence test), `ipad`, or `sh CMD...`. For app changes, run the package tests, `build`, and `ios --changed` / `macos --changed` (they select tests as the PR will, from the files you changed), and leave the full UI suites to CI.
  - Each job first removes checkouts unused for 3 days (more while the guest has under 25 GiB free, never one used in the last hour) with their DerivedData, and prints what it removed.
  - Exit status 75 means no VM was available and nothing ran: push and let CI test it, as before. Don't treat 75 as a failure or wait for the VM to come up.
  - A VM runs up to three jobs at once, in lanes: one macOS UI run, one simulator run (`ios`, `ipad`) and one compile job (`packages`, `build`, and the build step of a UI run). `sh` and `all` take the whole VM. `run.sh` waits up to 30 minutes for whichever VM frees a lane first.
  - For targeted package tests use `run.sh packages PKG --filter …`, not `sh swift test …`.
  - A pass on the VM doesn't replace CI. Still wait for CI before merging.
  - Vision OCR and Apple Intelligence don't work in a VM, as on CI.
- Deployment targets: iOS 27.0 and macOS 27.0, and watchOS 26.0 for the Apple Watch app. Bundle ID: `ca.furrypaws.healthtracker` (the watch app's is `ca.furrypaws.healthtracker.watchkitapp`).
- Apple Watch (README "Apple Watch"): `HealthTrackerWatch/` links HealthCore only and keeps no store. It is embedded in the iOS app (`destinationFilters: [iOS]`), never the Mac app.
  - The message formats and their rules (`WatchSnapshot` with today's meals, `WatchLogRequest`, `WatchSearchRequest` and `WatchSearchReply`, the weight picker) live in HealthCore's `Watch/` folder. The iPhone's side is HealthStore's `WatchLogging.swift` (snapshot, search through `WatchSnapshotStore.search`, and logging, tested in the macOS job) and the app's iOS-only `HealthTracker/Watch/WatchLink.swift` (WatchConnectivity only).
  - The watch's search covers only the user's own foods and recipes on the iPhone, never the bundled reference catalogue; offline it filters the snapshot's foods (`WatchFoodSearch.filter`).
  - The watch never writes data itself: every log goes to the iPhone as a request and is written there through `WatchLogRequest.apply`, inside `edit(undoManager: nil)`.
  - Complications: the widget extension `HealthTrackerWatchWidgets` links HealthCore only (never HealthStore or `HealthCoreReferenceData`) and is embedded in the watch app. The watch app keeps only the latest snapshot, in a file in the App Group (`WatchSnapshotFile`), for the widget to read. The group ID comes from `HEALTHTRACKER_WATCH_APP_GROUP` (`Config/HealthTrackerWatch.xcconfig`, overridable in `Config/Local.xcconfig`); never hard-code it. The complication's text, gauge and when the iPhone pushes an update live in HealthCore's `WatchComplication`; the widget only draws them.
  - CI builds the watch app as part of the iPhone build and runs no watch simulator. Don't add a watch CI job or watch UI tests without asking.
- There is no paid Apple Developer account. CI does no real signing (no TestFlight, no secrets).
- CI (`.github/workflows/ci.yml`) runs on every push and PR at https://github.com/deviantintegral/healthtracker. Lint workflow changes with `actionlint`.
- CI fails on any build warning (app, tests and packages; README "Build warnings"). Write warning-free code; there's no escape hatch. The Apple jobs check warnings straight after the build, so a warning fails them before any test runs.
- A PR run doesn't prove every screen works (an accepted trade-off): a regression in a class it didn't run is found by the next full run on `main`. A ready PR runs one macOS job and one iPhone job (two iPhone shards only in a run of every gate test). A new feature folder needs a map entry in `ui-test-selection.sh`, or a change in it runs the core set (`--check` warns). Draft PRs run only `changes` and `linux`; the Apple jobs wait until the PR is ready. Docs-only commits after a green Apple run skip the Apple jobs. CI runs evidence tests only for the UI test classes a PR changes, and the iPad job only with the `ui-evidence` label (also nightly and manual runs): add the label once when the code is final, re-run, and remove it after. Every gate test runs every 4 hours (00, 08, 12, 16 and 20 UTC) when `main` has changed since the newest completed scheduled run, and everything runs nightly at 04:00 UTC. A failed push to `main`, 4-hourly or nightly run reports to the "Full CI run failed" issue, with the commits since the last passing full run. Known-failing tests are listed in `.github/scripts/ui-test-quarantine.txt` (`Class/test #ISSUE`): blocking runs skip them, and a non-blocking step runs them in 4-hourly and nightly runs and in PRs that change the test's file. Each test has a 5-minute execution time allowance; a test that needs longer sets `executionTimeAllowance` (10 minutes at most).
- Run `scripts/check-ui-test-map.sh` before pushing a change to the map, a UI test class or a feature folder. CI runs it too.
- Plans live in `.ai/strikethroo` and are run with the `/st-*` skills. Don't ignore or delete those files.
- License: GPL-3.0-or-later with an App Store additional permission (`LICENSE`, `LICENSE-EXCEPTION.md`). Never change `LICENSE` from the canonical GPLv3 text. Any new dependency must be GPLv3-compatible and must not conflict with App Store distribution. Flag it before adding.
  The same licence check applies to any new bundled data source; data keeps its own licence and credits (README "Data sources and licences").

## Commits and pull requests

- Use [Conventional Commits](https://www.conventionalcommits.org/) for every commit and PR title, for example `feat(log): add meal editing` or `fix(ci): …`. release-please builds the changelog and version from them.
- Keep every PR title and commit subject to 64 characters or fewer, type and scope included. GitHub cuts a subject at 72 characters and moves the rest into the description, and squash-merging appends ` (#NNN)`. Name the one main change and put the rest in the body: `fix(scanning): disable Save until a barcode is found`, not `… and shorten scan instructions`. Count with `printf '%s' "$TITLE" | wc -m` before creating or renaming a PR; CI's PR title check fails longer titles.
- Never push to `main`. Every change goes through a PR, even when self-merging.
- Open PRs as drafts and iterate with the Mac VMs. Mark the PR ready (`gh pr ready`) when the work is done, at once if `run.sh` exits 75: only ready PRs run the Apple jobs.
- PRs are squash-merged (the only merge method enabled). The PR title becomes the commit on `main`, and the PR body becomes its message, so write both for someone reading the history later.
- Keep PRs focused: one plan, or one fix, per PR. Commits inside a PR can be granular. They stay visible on the PR but don't reach the changelog.
- PR body: a Summary, what changed and why, Verification (what was run, its result, and what is **unverified**), and Screenshots for UI-visible work (see the Strikethroo POST_EXECUTION hook). Say "None" when there is no UI.
- Wait for CI to pass before merging. If something can't be checked in CI, say so in the PR body.
- A failed test is a flake only with a link to a run on `main` where the same test failed without the PR's change. Then open a quarantine PR (add it to `ui-test-quarantine.txt`) instead of re-running. Without that link the failure is the PR's. Never merge past a red required check.
- Don't merge `main` into a ready PR unless GitHub reports a conflict. A branch needn't be up to date, and each merge cancels the run in progress.
- Push the plan-archive commit with the last code push, or after the run is green, so it doesn't start another run.
- An agent that delegates a stream of work sets a wake-up timer for each stream and re-sets it until the stream reports.
- `main` is protected by the `main` repository ruleset: PRs only, squash only, linear history, required CI checks and resolved conversations, and no force-push or deletion. Admins can bypass it only when merging a PR. Use `gh pr merge --admin` only for release-please PRs, which get no CI run.
- Release PRs from release-please (`chore(main): release …`) only change `CHANGELOG.md`, `version.txt`, `.release-please-manifest.json` and `project.yml`'s `MARKETING_VERSION`. Merging one tags a GitHub release.

## Commands

```sh
# Linux or Mac: HealthCore tests
cd Packages/HealthCore && swift test

# Mac: HealthStore tests (SwiftData, Apple-only)
swift test --package-path Packages/HealthStore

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
