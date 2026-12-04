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
- Add a nutrient by adding a case to `Nutrient` in HealthCore. Nutrient values are stored as JSON keyed by its raw value, so no schema change is needed.
- Re-logging and pasting create entries only through `FoodEntry.relog` and the HealthStore helpers built on it (`FoodEntry.logAgain`, `Meal.logAgain`, `Meal.paste`), so the snapshot rule (current label, else the old snapshot) stays in one place. Rules for recents, prefilled amounts and target meals live in HealthCore's `QuickLogging`.
- Undo is recorded by the app, not SwiftData: make user edits through `ModelContext.edit(undoManager:_:)` (HealthStore's `ModelUndo.swift`), which saves and registers the undo. Never set `ModelContext.undoManager`: SwiftData's own undo isn't saved. A new stored property on a user-edited model goes into its extension in `UndoableModels.swift`; `ModelUndoTests.undoCoversEveryStoredProperty` fails until it does.
- Recipes: recipe maths (sums, per-serving values, incomplete nutrients) and graph rules (loop check, candidates, recalculation order) live in HealthCore (`RecipeCalculator`, `RecipeGraph`). Write recipes, and save or delete any `Food`, only through HealthStore's `RecipeStore` (`save`, `foodDidChange` in the same edit as a Food change, `delete`), so recipes containing the food are recalculated in one undoable change.
- Write per-day records only through their helpers: `DailyActivityStore.upsert` (updates the day's record and deletes sync duplicates) and `CalorieGoal.set` (updates that day's goal instead of adding one). Reads pick one record consistently when sync creates duplicates.
- Label scanning code lives in `Packages/LabelScanning` (Apple-only: Vision, Foundation Models; never UI frameworks). Its rules (normalisation, checks) live in HealthCore and are tested on Linux.
- Never auto-save AI output. A scan only pre-fills the food form; the user reviews and saves.
- Duplicate Food matching lives in HealthCore (`DuplicateMatcher`). Merge Foods only through HealthStore's `Food.merge` (it repoints entries and recipe ingredients, recalculates recipes, and refuses a merge that would make a recipe contain itself; never edit entry snapshots), and update a Food from a scan only through `Food.replaceLabel` (it recalculates recipes too). Recipes are never duplicate candidates. The scan review never merges or overwrites without the user's choice.
- No barcode or UPC features.
- No network calls in the scanning pipeline unless a build-flagged model tier is chosen (`HEALTHTRACKER_PCC`). Add model tiers only through Foundation Models' `LanguageModel` protocol, passed to `LabelScanner` as a `ScanModel`.
- Apple Health (README "Health integration"):
  - HealthKit code lives only in `Packages/HealthSync` (in its sources, only `HealthKitGateway` imports HealthKit). HealthSync is linked on iOS only, so app code imports it only under `#if os(iOS)`.
  - Sync decisions (what to write, import or delete) belong in HealthCore's reconcilers (`WeightReconciler`, `FoodReconciler`, `ActivityReconciler`), not in the engine or UI.
  - Every Health write carries a sync identifier (`HealthSyncIdentifier`) and version (`HKMetadataKeySyncIdentifier`, `HKMetadataKeySyncVersion`). Never write without them.
  - Edit and delete synced records only through HealthStore's helpers, so versions are bumped and tombstones (`PendingHealthDeletion`) are recorded: `HealthRecords.delete`, `WeightEntry.update`, `FoodEntry.setAmount` and `refreshSnapshot`, `Meal.setTimestamp`.
  - Health-origin weights are read-only in the UI (no edit, no delete): HealthKit can't delete other sources' samples. They leave the app only when Health reports the deletion.
  - Import Health weights with `WeightEntry.upsertFromHealth`, keyed by sample UUID. Never insert them directly.
  - Query anchors live in the device-local `HealthSyncState` configuration and are never synced.
- Backups (README "Backup and export", `docs/backup-format.md`):
  - The backup format, its encoding and decoding, and the CSV builders live in HealthCore (`HealthBackup`, `HealthBackupCodec`, `BackupCSV`). HealthStore only maps models to and from it (`BackupExporter`, `BackupRestorer`, `BackupService`).
  - Every schema change also extends the backup: add the field to `HealthBackup` as an optional, map it in the exporter and restorer, and list it in `BackupTests.theBackupCoversEveryStoredProperty`, which fails until you do.
  - Adding an optional field doesn't bump `HealthBackup.currentFormatVersion`. Bump it only when existing data must be read differently, and keep decoding every earlier version (the committed fixtures must keep passing).
  - A restore replaces only the app's own records. It never deletes or restores Health-origin weights or existing days of Active Energy (a Mac restore reaches the iPhone through iCloud, past its anchors), never resets query anchors, and skips records missing a required field (`BackupRestorePlan`).
  - Restore from Backup… and Restore Previous Data… have no keyboard shortcut on purpose: they're rare and replace all data. This is a recorded exception to the shortcut rule below.
- Siri and Shortcuts (README "Siri and Shortcuts"):
  - App Intents code lives in `Packages/HealthIntents` (Apple-only: AppIntents and CoreSpotlight; never UI frameworks or HealthKit). Its rules live in HealthCore (`SpokenFoodMatcher`, `SpokenLogTarget`, `SiriAnswers`) and are tested on Linux.
  - Keep intents thin: decisions and writes go in `SiriActions`, which the package tests drive against an in-memory store.
  - Intents run in the app process and write only through HealthStore's helpers (`FoodEntry.log` and `move`, `WeightEntry.log` and `update`, `FoodEntry.setAmount`, `HealthRecords.delete`), inside `edit(undoManager: nil)`. Never `context.insert` or `context.delete` in HealthIntents.
  - Intents never estimate or create Foods: an unmatched food logs nothing and offers New Food with the name. Deletes always confirm. Every intent sets `authenticationPolicy = .requiresAuthentication`.
  - Siri and Shortcuts are system entry points, so they have no menu commands. This is a recorded exception to the menu-command rule below: every action they reach already has one.
- UI is SwiftUI plus Apple frameworks. Use AppKit or UIKit only through representables when SwiftUI lacks a capability. No cross-platform UI toolkits.
- A view whose toolbar button presents a sheet must read the presentation state in its body (`.observes(sheet == nil)`). On macOS, a toolbar action's write to state the view only passes on as a binding doesn't re-render the view, so the sheet never appears (issue #34).
- The Mac app should be "Mac-assed": every macOS feature gets menu-bar commands with keyboard shortcuts, works with undo, and works with multiple windows.
- Never put iCloud/CloudKit entitlements in the default build. They are selected by `HEALTHTRACKER_CLOUDKIT` in `Config/HealthTracker.xcconfig`, set from the uncommitted `Config/Local.xcconfig`.
- The Xcode project is generated. Edit `project.yml` and run `xcodegen generate`. Never commit `*.xcodeproj` or `*.xcworkspace`.
- Run `swift test` in `Packages/HealthCore` before pushing.
- App and UI code (`HealthTracker/`, `HealthTrackerTests/`) can't be built in the Linux VM. It is only verified by CI, on a Mac, or on a Mac VM. Say so rather than claiming it works.
- Two Mac VMs, `utm-mac-1` and `utm-mac-2` (UTM, reached over SSH; `docs/mac-vm.md`), are available alongside GitHub Actions for building and testing Apple code before pushing. `run.sh` picks a free one. Either may be off.
  - Use `scripts/mac-vm/run.sh` with `packages` (about 40 s), `macos` or `ios` (about 15 and 13 min, nearly all UI tests), or `sh CMD...`. For app changes, run the package tests and only the affected UI tests with `-only-testing:`, and leave the full UI suites to CI.
  - Exit status 75 means no VM was available and nothing ran: push and let CI test it, as before. Don't treat 75 as a failure or wait for the VM to come up.
  - One job runs per VM at a time; when both are busy, others wait up to 30 minutes.
  - A pass on the VM doesn't replace CI. Still wait for CI before merging.
  - Vision OCR and Apple Intelligence don't work in a VM, as on CI.
- Deployment targets: iOS 27.0 and macOS 27.0. Bundle ID: `ca.furrypaws.healthtracker`.
- There is no paid Apple Developer account. CI does no real signing (no TestFlight, no secrets).
- CI (`.github/workflows/ci.yml`) runs on every push and PR at https://github.com/deviantintegral/healthtracker. Lint workflow changes with `actionlint`.
- Plans live in `.ai/strikethroo` and are run with the `/st-*` skills. Don't ignore or delete those files.
- License: GPL-3.0-or-later with an App Store additional permission (`LICENSE`, `LICENSE-EXCEPTION.md`). Never change `LICENSE` from the canonical GPLv3 text. Any new dependency must be GPLv3-compatible and must not conflict with App Store distribution. Flag it before adding.

## Commits and pull requests

- Use [Conventional Commits](https://www.conventionalcommits.org/) for every commit and PR title, for example `feat(log): add meal editing` or `fix(ci): …`. release-please builds the changelog and version from them.
- Never push to `main`. Every change goes through a PR, even when self-merging.
- PRs are squash-merged (the only merge method enabled). The PR title becomes the commit on `main`, and the PR body becomes its message, so write both for someone reading the history later.
- Keep PRs focused: one plan, or one fix, per PR. Commits inside a PR can be granular. They stay visible on the PR but don't reach the changelog.
- PR body: a Summary, what changed and why, Verification (what was run, its result, and what is **unverified**), and Screenshots for UI-visible work (see the Strikethroo POST_EXECUTION hook). Say "None" when there is no UI.
- Wait for CI to pass before merging. If something can't be checked in CI, say so in the PR body.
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
