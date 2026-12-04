# HealthTracker

A multiplatform SwiftUI health tracking app for iOS and macOS (deployment target 27.0 for both). It has three parts:

- `Packages/HealthCore`: Foundation-only logic, built and tested on Linux.
- `Packages/HealthStore`: Apple-only persistence. It owns the SwiftData schema, migration plan and `ModelContainer`, and imports no UI frameworks.
- `Packages/LabelScanning`: Apple-only nutrition label scanning with Vision and Foundation Models. It imports no UI frameworks and makes no network calls.
- The app (`HealthTracker/`): a native SwiftUI shell. iOS has a tab bar (a sidebar on iPad) with Today, Log, Foods and Weight. macOS has a sidebar window with View menu commands (⌘1–⌘4), a Settings window (⌘,), undo and redo for data changes, and multiple windows that restore their state.

The sections are placeholders until the feature plans fill them in.

## Where things run

| Where | What runs | Status |
| --- | --- | --- |
| Linux VM | `swift test` for HealthCore | Verified locally |
| GitHub Actions | HealthCore tests on Linux; HealthStore tests, the app's unit tests and a UI smoke test on macOS and an iOS Simulator | Runs on every push and PR at https://github.com/deviantintegral/healthtracker/actions |
| Mac | Generate the project, open it in Xcode, run the app | Not yet tried |

Nothing that imports SwiftUI or other Apple frameworks can be built on Linux. App and UI code can only be checked by CI or on a Mac.

## Linux setup

1. Install Swift with swiftly: https://www.swift.org/install/linux/. The package was developed with Swift 6.4.3 (swift-tools-version 6.0).
2. Run the tests:

   ```sh
   cd Packages/HealthCore
   swift test
   ```

The tests use Swift Testing.

## Mac setup

1. Install Xcode 27.
2. Install XcodeGen: `brew install xcodegen`.
3. From the repo root, run `xcodegen generate`. This creates `HealthTracker.xcodeproj` from `project.yml`.
4. Open `HealthTracker.xcodeproj`, choose the `HealthTracker` scheme, pick an iOS Simulator or "My Mac", and run.

Re-run `xcodegen generate` after changing `project.yml` or adding or removing source files. The generated project is not committed.

### Running on your own iPhone

There is no paid Apple Developer account, so there is no TestFlight. You can still install on your own device:

1. In Xcode, select the `HealthTracker` target, then Signing & Capabilities.
2. Sign in with a free Apple ID and set Team to your "Personal Team".
3. Connect the iPhone and run.

Builds signed this way expire after 7 days and must be reinstalled. You may need to change the bundle ID (`ca.furrypaws.healthtracker`) if Xcode reports it is unavailable. Regenerating the project resets signing settings.

## Storage and sync

Data is stored with SwiftData. `HealthStoreContainer.make(_:)` builds the container for one of three configurations:

- `.inMemory`: nothing on disk. Used by UI tests (the app is launched with `-ui-testing`) and previews.
- `.local()`: an on-disk store in Application Support (inside the sandbox on macOS), with CloudKit off. The default build uses this.
- `.cloudKit(containerIdentifier:)`: the same store, mirrored to the user's private iCloud database in `iCloud.ca.furrypaws.healthtracker`.

The schema is versioned (`SchemaV2` in `HealthStoreMigrationPlan`). The data model below is described in [Data model](#data-model).

### Turning on iCloud sync

iCloud sync needs a paid Apple Developer Program account, so it is off by default and in CI. It is a build setting, not an in-app switch. Once enrolled:

1. Copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig` (it is not committed).
2. Set `HEALTHTRACKER_CLOUDKIT = YES` and `DEVELOPMENT_TEAM` to your team ID.
3. Run `xcodegen generate` and build. The flag switches `CODE_SIGN_ENTITLEMENTS` to `HealthTracker/HealthTracker-CloudKit-iOS.entitlements` or `-macOS.entitlements` (iCloud, the container and push notifications) and adds the `HEALTHTRACKER_CLOUDKIT` compilation condition, which makes the app use the CloudKit store. No source edits are needed.
4. In Xcode, check that the team owns the `iCloud.ca.furrypaws.healthtracker` container.

SwiftData creates the CloudKit schema in the Development environment automatically. Before a release, deploy it to Production in CloudKit Console. Once it is deployed, schema changes must be additive.

Sync follows the system iCloud account. If the user is signed out, the app keeps working locally. Settings > Sync shows the account status.

The default build has no entitlements file. Its macOS App Sandbox, outgoing network and user-selected read-only file access come from build settings (`ENABLE_APP_SANDBOX` and related) in `Config/HealthTracker.xcconfig`.

### Two-device sync checklist

The CloudKit path is not verified until someone enrolls and runs this check. Use two devices signed in to the same Apple ID, both running a Debug build with the flag on:

1. On device A, open Foods and add a food with a name, energy and at least two other nutrients (for example protein and sodium).
2. Bring the app to the foreground on device B. Within a minute or so the food appears in Foods with the same nutrient values.
3. On device B, open Log, add a meal for today and log one serving of that food.
4. On device A, the meal and entry appear in Log, and Today's remaining calories match device B.
5. On device A, delete the meal. On device B it disappears; the food stays in Foods.
6. On a Mac, log an entry, then choose Edit > Undo. The entry goes away.

## Data model

Models live in `Packages/HealthStore` (`SchemaV2`). Nutrition maths lives in `Packages/HealthCore` and is tested on Linux.

- `Food`: a reusable library item. Stores its label basis (per serving, per 100 g or per 100 mL), named serving sizes and nutrient amounts. Nutrients come from the `Nutrient` catalogue in HealthCore (energy plus the Canadian/US label nutrients).
- `Meal`: a time-stamped group of entries with a type (breakfast, lunch, dinner or snack, defaulted from the hour) and the time zone it was logged in. Deleting a meal deletes its entries.
- `FoodEntry`: one logged amount (servings, grams or millilitres) of a food. It stores a snapshot of the food's name and nutrients at the time it was logged, so editing or deleting the food later doesn't change history. Deleting a food leaves its entries in place.
- `WeightEntry`: body weight in kilograms.
- `CalorieGoal`: a daily goal in kcal with the day it takes effect. The goal for a day is the latest one effective on or before it. Setting a goal twice on the same day updates it.
- `DailyActivity`: active energy for a day, written by HealthKit sync in a later plan. Write it only with `DailyActivity.upsert`, which also merges duplicates that sync can create.

Daily totals are never stored. `DaySummary.load(day:in:)` computes them from the day's entries each time, and marks a nutrient total incomplete when some entries don't record it.

Remaining calories = goal − eaten + active energy. With no goal, Today asks you to set one in Settings.

Display units are per-device preferences in `UserDefaults` (`PreferenceKey`), not synced: body weight in kg or lb, energy in kcal or kJ. Storage is always kg and kcal. Defaults follow the locale (lb in the US, kJ in Australia and New Zealand).

## Label scanning

A Food can be created from two photos, the product front and its Nutrition Facts panel, instead of typing the label in. There are no barcodes or UPCs: barcode databases differ by region and are often wrong.

How it works, on iPhone and on Apple silicon Macs:

1. Vision's document recognition reads the photos' text and the panel's table, on the device.
2. Apple's on-device Foundation Models model reads the photos plus that text and fills in a structured draft: name, brand, label basis, serving sizes and nutrient rows as printed. It first asks for structured output with the photos attached. If that fails, it transcribes the photos to text and then structures the text. Photos are scaled down or dropped until the prompt fits the model's context window.
3. HealthCore turns the rows into app values (English and French names, decimal commas, kJ to kcal, salt to sodium) and checks them: energy against 4/4/9 kcal per gram of carbohydrate, protein and fat, parts larger than the nutrient they belong to, impossible amounts per 100 g, a missing serving weight, unrecognised rows, and fields the model wasn't sure about.
4. The usual food form opens pre-filled, with suspect fields marked and the photos alongside. Nothing is saved until you tap Save.

If Apple Intelligence is off, unsupported or still downloading, the form opens blank with the photos and the reason.

**Privacy.** With the default build, photos never leave the device. Nothing is stored: the photos are dropped when the form closes.

**Requirements.** A device that supports Apple Intelligence (for example any iPhone 16 or an Apple silicon Mac), with Apple Intelligence turned on. Until the evaluation below is run, accuracy is not measured.

**Where to scan from.** iOS: Scan Label in the Foods toolbar or in the Log's Add Food picker, then the camera or photo library for each shot. macOS: the same buttons, File > New Food from Photos… (⇧⌘O), dropping or pasting (⌘V) photos on the Foods list, or File > Import from iPhone or iPad (Continuity Camera). With two photos, the Mac guesses which is the panel; Swap fixes a wrong guess.

**Private Cloud Compute.** Set `HEALTHTRACKER_PCC = YES` in `Config/Local.xcconfig` to also offer Apple's larger server model, which is tried before the on-device one. It needs Apple's managed PCC entitlement (and so a paid developer account), and sends the photos to Apple's servers. The flag adds the `HEALTHTRACKER_PCC` compilation condition and switches to an entitlements file with `com.apple.developer.private-cloud-compute`. That key name comes from Apple's developer forums, not Apple's documentation, and is unverified. Without the flag, the app contains no PCC code.

**Fixtures and the evaluation.** `LabelScanningEvaluation/Fixtures` holds real label photos with hand-entered expected values. See its README for adding a product (crop, strip metadata, review before committing: the repository is public) and for running the evaluation on an Apple Intelligence Mac:

```sh
LABEL_SCANNING_EVALUATION=1 swift test --package-path Packages/LabelScanning --filter Evaluation
```

CI runs the LabelScanning tests with a stubbed model (no Apple Intelligence on the runners), plus a check that no fixture has GPS metadata. UI tests launch with `-stub-label-scanner YES` to scan without a camera or model.

## CI

Workflow: `.github/workflows/ci.yml`, run on pull requests and on pushes to `main`. No secrets and no signing identity are used.

- `linux`: runs in the `swift:6.4` container and runs `swift test` in `Packages/HealthCore`.
- `macos`: runs on the GitHub-hosted `xcode-27` runner image and selects Xcode 27.2. It installs XcodeGen, generates the project, runs `swift test` for `Packages/HealthStore` and `Packages/LabelScanning`, then runs `xcodebuild test` for the `HealthTracker` scheme (unit tests and the `HealthTrackerUITests` smoke test) on macOS (ad-hoc signing, `CODE_SIGN_IDENTITY=-`) and on an iOS Simulator (`CODE_SIGNING_ALLOWED=NO`). The `.xcresult` bundles are uploaded as the `xcresults` artifact. The UI tests' screenshots and recordings are exported with `xcrun xcresulttool export attachments` and uploaded as the `ui-media` artifact, for embedding in PR descriptions.
  The macOS tests run first because they need no simulator boot, which takes about 3.5 minutes cold. On pull requests it is skipped when only docs, plans (`.ai/`), `.claude/` or release and Renovate config change; the `changes` job decides, and a skipped job still satisfies the required check.

Other workflows:

- `pr-title.yml` checks that each PR title is a conventional commit. PRs are squash-merged, so the title becomes the commit on `main`.
- `release-please.yml` runs on pushes to `main`. It keeps a release PR open with the next version and `CHANGELOG.md` entry, and creates a tagged GitHub release when that PR is merged. The version is also written to `MARKETING_VERSION` in `project.yml`. It uses the default `GITHUB_TOKEN`, so release PRs don't trigger CI.

Lint workflow changes with `actionlint` (the `xcode-27` label is declared in `.github/actionlint.yaml`). The repository is public, which keeps macOS runner minutes free.

## Layout

```
project.yml                XcodeGen spec (source of truth for the Xcode project)
HealthTracker/             App sources (SwiftUI): App/, Sections/, Settings/
HealthTrackerTests/        App unit tests
HealthTrackerUITests/      UI smoke test (screenshots for PRs)
Config/                    xcconfig with the iCloud sync and PCC switches; Local.xcconfig.example
Packages/HealthCore/       Foundation-only Swift package (logic and its tests)
Packages/HealthStore/      Apple-only SwiftData package (schema, migrations, container)
Packages/LabelScanning/    Apple-only label scanning (Vision OCR, Foundation Models)
LabelScanningEvaluation/   Label photo fixtures and expected values for the evaluation
.github/workflows/ci.yml   CI
.github/actionlint.yaml    Declares the xcode-27 runner label for actionlint
.ai/strikethroo/           Strikethroo plans and config
.claude/skills/            Strikethroo skills
```

## License

Copyright (C) 2026 Andrew Berry and HealthTracker contributors.

HealthTracker is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version. See [`LICENSE`](LICENSE).

It includes an additional permission under GPLv3 section 7 that allows distribution through app stores such as the Apple App Store, as long as the full source stays freely available under the same terms. See [`LICENSE-EXCEPTION.md`](LICENSE-EXCEPTION.md). Contributions are accepted under the same license and exception.

HealthTracker is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.
