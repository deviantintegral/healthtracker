# Set up a development environment

This page gets you from a clone to a running app and passing tests. HealthTracker is built in two places: its logic builds and tests on Linux, and everything that touches an Apple framework needs a Mac.

## Where things run

| Where | What you can do there |
| --- | --- |
| Linux | Build and test `Packages/HealthCore`, which holds the app's logic. |
| A Mac | Everything: generate the project, run the app, and run every test. |
| GitHub Actions | The package tests on every pull request, and the app's unit tests and a selection of its UI tests once the pull request is ready and on every push to `main`. See [Continuous integration](ci.md). |
| Mac VMs (optional) | The Apple-only tests, driven from a Linux machine before you push. See [Mac VMs](mac-vm.md). |

Nothing that imports SwiftUI or another Apple framework builds on Linux. If you work on Linux, app and UI code is checked only by CI, a Mac or a Mac VM. Say so in your pull request instead of claiming it works.

## Set up on Linux

1. Install Swift with [swiftly](https://www.swift.org/install/linux/). The packages are developed with Swift 6.4.3 and use swift-tools-version 6.0.
2. Run the tests:

   ```sh
   cd Packages/HealthCore
   swift test
   ```

The tests use Swift Testing.

## Set up on a Mac

1. Install Xcode 27.
2. Install XcodeGen: `brew install xcodegen`.
3. From the repository root, run `xcodegen generate`. It creates `HealthTracker.xcodeproj` from `project.yml`.
4. Open `HealthTracker.xcodeproj`, choose the `HealthTracker` scheme, pick an iOS Simulator or *My Mac*, and run.

The generated project is not committed. Run `xcodegen generate` again after you change `project.yml` or add or remove a source file.

A default build has no iCloud sync, because that needs a paid Apple Developer account. To turn it on, see [iCloud sync for developers](icloud-sync.md).

## Run the tests

```sh
# Linux or Mac: the logic
cd Packages/HealthCore && swift test

# Mac: the Apple-only packages
swift test --package-path Packages/HealthStore
swift test --package-path Packages/HealthSync
swift test --package-path Packages/LabelScanning
swift test --package-path Packages/HealthIntents

# Mac: the app's unit and UI tests on an iPhone simulator
xcodebuild test -project HealthTracker.xcodeproj -scheme HealthTracker \
  -destination 'platform=iOS Simulator,name=iPhone 17,OS=latest' \
  CODE_SIGNING_ALLOWED=NO

# Mac: the same on macOS
xcodebuild test -project HealthTracker.xcodeproj -scheme HealthTracker \
  -destination 'platform=macOS' \
  CODE_SIGN_IDENTITY=- CODE_SIGNING_REQUIRED=NO DEVELOPMENT_TEAM=""
```

Run `swift test` in `Packages/HealthCore` before every push. CI fails on any build warning, so check for those too: see [Build warnings](ci.md#build-warnings).

Vision text recognition and Apple Intelligence don't work in a VM or on CI. The label scanning evaluation needs a real Mac: see [Label scanning and barcodes](label-scanning.md#fixtures-and-the-evaluation).

## Regenerate the CloudKit schema file

After a model change, regenerate `Packages/HealthStore/CloudKitSchema.ckdb` and commit it; a HealthStore test fails until you do. It needs a Mac, but no iCloud account. On a Mac, from the repository root:

```sh
swift run --package-path Packages/HealthStore CloudKitSchemaGenerator
```

From Linux, run it on a [Mac VM](mac-vm.md) and copy the output back:

```sh
(set -o pipefail
 scripts/mac-vm/run.sh sh swift run --package-path Packages/HealthStore CloudKitSchemaGenerator --print |
   sed -n '/^BEGIN CloudKitSchema.ckdb$/,/^END CloudKitSchema.ckdb$/{//!p;}' > /tmp/CloudKitSchema.ckdb) &&
 mv /tmp/CloudKitSchema.ckdb Packages/HealthStore/CloudKitSchema.ckdb
```

## Run on your own iPhone

A Debug build from Xcode is named "HealthTracker Dev" and has its own bundle ID, `ca.furrypaws.healthtracker.app.dev`. It installs next to the TestFlight app, with separate data.

1. In Xcode, select the `HealthTracker` target, then *Signing & Capabilities*.
2. Sign in with your Apple ID and set *Team* to your team. A free Personal Team works.
3. Connect the iPhone and run.

Things to know about a Personal Team:

- Builds expire after 7 days and must be reinstalled.
- If Xcode reports that the bundle ID is unavailable, change it in `project.yml`.
- Regenerating the project resets the signing settings.
- The app and its widget share an App Group, so select the `HealthTrackerWidgets` target too and set the same team. An App Group belongs to one team: set a group of your own as `HEALTHTRACKER_APP_GROUP` in `Config/Local.xcconfig` (copy `Config/Local.xcconfig.example`) and run `xcodegen generate`. Apple lists App Groups and Data Protection as available to a free Personal Team, but signing with one is **unverified**.

An unsigned Mac build, which is what the default build makes, leaves the App Group alone, so its widget has no figures. Otherwise macOS would ask at each launch whether the app may read another app's data. Set a team to see the widget work on a Mac.

### Put the watch app on a watch

Select the `HealthTrackerWatch` and `HealthTrackerWatchWidgets` targets too, and set the same team. Then run the `HealthTracker` scheme on the iPhone. The watch app is embedded in the iPhone app. If it doesn't install by itself, install it from the Watch app on the iPhone, under *My Watch* > *Available Apps*.

The watch app and its complications share an App Group, set by `HEALTHTRACKER_WATCH_APP_GROUP` in `Config/HealthTrackerWatch.xcconfig`. If you change the bundle IDs for your own team, set a group of your own in `Config/Local.xcconfig` (copy `Config/Local.xcconfig.example`) and run `xcodegen generate`.

Installing on a real watch from Xcode is **unverified**, and so is whether a free Personal Team can sign an App Group.

## Find your way around

```
project.yml                 XcodeGen spec: the source of truth for the Xcode project
Config/                     Build settings, and the switches for iCloud sync and Private Cloud Compute
HealthTracker/              The iPhone, iPad and Mac app (SwiftUI)
HealthTrackerWidgets/       The Calories widget for iPhone, iPad and Mac
HealthTrackerWidgetsShared/ The file the app and its widget share
HealthTrackerWatch/         The Apple Watch app
HealthTrackerWatchWidgets/  The watch complications
HealthTrackerWatchShared/   Code the watch app and its complications share
HealthTrackerTests/         The app's unit tests
HealthTrackerUITests/       UI tests, which also take the screenshots for pull requests
Packages/HealthCore/        Logic, with no Apple-only imports. Builds on Linux.
Packages/HealthStore/       Persistence (SwiftData): schema, migrations, helpers
Packages/HealthSync/        Apple Health sync (HealthKit). The app links it on iOS only.
Packages/HealthIntents/     Siri, Shortcuts and Spotlight (App Intents)
Packages/LabelScanning/     Label scanning (Vision, Foundation Models)
LabelScanningEvaluation/    Label photos and expected values for the scanning evaluation
docs/                       These pages
scripts/                    Checks, and the Mac VM scripts in scripts/mac-vm/
.github/                    CI workflows and their scripts
.ai/strikethroo/            Plans, run with the /st-* skills in .claude/skills/
```

[Architecture](architecture.md) says what each package is responsible for.

## Know which build you are running

Debug builds show the commit hash after the version, in *Settings* > *About* and the Mac's About window: `0.1.0 (abc1234)`, with `-dirty` for uncommitted changes. TestFlight and release builds show the build number instead: `0.1.0 (202612221930)`.

## Related

- [Architecture](architecture.md)
- [Continuous integration](ci.md)
- [Mac VMs](mac-vm.md)
- [`AGENTS.md`](../AGENTS.md), for the rules a change must follow
