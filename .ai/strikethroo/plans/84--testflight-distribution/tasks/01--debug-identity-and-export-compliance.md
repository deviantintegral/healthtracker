---
id: 1
group: "app-identity"
dependencies: []
status: "completed"
created: 2026-12-22
skills:
  - xcodegen-build-settings
  - shell-scripting
complexity_score: 5
complexity_notes: "Several files, but each change is mechanical; the risk is a script silently matching the wrong ID, which the acceptance checks cover."
execution_profile: "docs-and-config"
---
# Debug `.app.dev` identity and export compliance

## Objective
Give Debug builds their own identity (`ca.furrypaws.healthtracker.app.dev`, named "HealthTracker Dev", with its own watch App Group) so a local Xcode build installs next to the TestFlight app, keep Release on `ca.furrypaws.healthtracker.app`, add `ITSAppUsesNonExemptEncryption = NO` to every shipped target, and update every script and doc that hard-codes the Debug bundle ID.

## Skills Required
XcodeGen/Xcode build settings (`project.yml`, xcconfig), shell scripting (awk regex, bash).

## Acceptance Criteria
- [x] In `project.yml`, the Debug configuration uses `ca.furrypaws.healthtracker.app.dev` (app), `ca.furrypaws.healthtracker.app.dev.watchkitapp` (watch app), `ca.furrypaws.healthtracker.app.dev.watchkitapp.widgets` (widgets); the watch app's `INFOPLIST_KEY_WKCompanionAppBundleIdentifier` is `ca.furrypaws.healthtracker.app.dev` in Debug; Debug's display name is "HealthTracker Dev" for app and watch app. Release keeps `ca.furrypaws.healthtracker.app`, `….app.watchkitapp`, `….app.watchkitapp.widgets`, companion `ca.furrypaws.healthtracker.app`, display name "HealthTracker".
- [x] `ITSAppUsesNonExemptEncryption` is the Boolean `NO` for the app, watch app and widget targets (through `project.yml` settings such as `INFOPLIST_KEY_ITSAppUsesNonExemptEncryption: NO`, or the generated/target Info.plist entries — never by editing `HealthTracker/Info.plist` in a way that breaks its preprocessor rules).
- [x] `Config/HealthTrackerWatch.xcconfig` gives Debug its own App Group `group.ca.furrypaws.healthtracker.app.dev.watch`, Release keeps `group.ca.furrypaws.healthtracker.watch`, and `Local.xcconfig` can still override it. Comments in it and `Config/Local.xcconfig.example` explain the Debug group.
- [x] `.github/scripts/ui-test-budget.sh` counts `Launch ca.furrypaws.healthtracker.app.dev` lines (CI builds Debug). Its comment, the fixtures in `.github/scripts/fixtures/ui-test-budget/*.log`, `.github/scripts/ui-test-budget.txt` and README's UI test budget paragraph name the `.app.dev` ID. `bash .github/scripts/test-ui-test-budget.sh` prints `ui-test-budget: all cases passed`.
- [x] `scripts/mac-vm/guest-run.sh`'s `app_ids` lists `ca.furrypaws.healthtracker.app.dev` first, then keeps `ca.furrypaws.healthtracker.app` and `ca.furrypaws.healthtracker`. `shellcheck` on both scripts is clean.
- [x] `docs/mac-vm.md` names the Debug app's container (`~/Library/Containers/ca.furrypaws.healthtracker.app.dev`). CLAUDE.md's bundle ID line records the Release IDs and the Debug `.app.dev` IDs.
- [x] `git grep -n 'ca\.furrypaws\.healthtracker' -- ':!.ai'` shows no remaining place that assumes the Debug build's bundle ID is `ca.furrypaws.healthtracker.app` (Logger subsystems, the Health sync namespace, UTTypes, Darwin notification names, the iCloud container and the watch Info.plist's `CFBundleURLName` stay unchanged on purpose).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- `project.yml` (XcodeGen): target `settings` support `configs: { Debug: {...}, Release: {...} }` alongside `base`. Bundle IDs are at `project.yml` lines ~79 (app), ~132/137 (watch app and companion ID), ~166 (widgets).
- xcconfig conditional settings: `HEALTHTRACKER_WATCH_APP_GROUP[config=Debug] = …` is supported by Xcode; alternatively set it per configuration in `project.yml`. Keep `#include? "Local.xcconfig"` last so a local override still wins.
- The watch app's ID must stay prefixed by its iPhone app's ID (watchOS requirement).

## Input Dependencies
None. Builds on main after PR #376 (Release IDs already `ca.furrypaws.healthtracker.app`).

## Output Artifacts
Debug/Release identities in `project.yml` and xcconfig, updated budget script and fixtures, `guest-run.sh`, docs. Task 4 documents them; task 2's workflow builds Release with them.

## Implementation Notes
<details>
<summary>Step-by-step</summary>

1. Read `project.yml` fully. For each of the three targets (iOS/macOS app `HealthTracker`, `HealthTrackerWatch`, `HealthTrackerWatchWidgets`), move `PRODUCT_BUNDLE_IDENTIFIER` (and for the app and watch app `INFOPLIST_KEY_CFBundleDisplayName`; for the watch app `INFOPLIST_KEY_WKCompanionAppBundleIdentifier`) from `base` into `configs: Debug:` / `Release:` with the values in the acceptance criteria. Check how the project already uses `configs:` (if anywhere) and match its style. Add `INFOPLIST_KEY_ITSAppUsesNonExemptEncryption: NO` to `base` of the three targets. If a target uses a hand-written Info.plist without `GENERATE_INFOPLIST_FILE`, the `INFOPLIST_KEY_` setting may not apply: check `GENERATE_INFOPLIST_FILE` for each target; for the watch app and widget whose Info.plists are hand-written but also generated (check), confirm the key ends up in the built plist. If it can't be done via build settings, add `<key>ITSAppUsesNonExemptEncryption</key><false/>` to the hand-written watch/widget Info.plist (those are not preprocessed; only `HealthTracker/Info.plist` is).
2. `Config/HealthTrackerWatch.xcconfig`: add `HEALTHTRACKER_WATCH_APP_GROUP[config=Debug] = group.ca.furrypaws.healthtracker.app.dev.watch` after the default line, before the `#include?`. Update the comment. Note in `Config/Local.xcconfig.example` that a Debug override needs `[config=Debug]` too (or that a plain override applies to both).
3. `.github/scripts/ui-test-budget.sh` line ~66: change the regex to `Launch ca\.furrypaws\.healthtracker\.app\.dev *$`, and the comment at line ~11. `sed -i -E 's/(Open|Launch) ca\.furrypaws\.healthtracker\.app$/\1 ca.furrypaws.healthtracker.app.dev/' .github/scripts/fixtures/ui-test-budget/*.log`. Update `ui-test-budget.txt` comment and README (search for `Launch ca.furrypaws.healthtracker.app`). Run `bash .github/scripts/test-ui-test-budget.sh`.
4. `scripts/mac-vm/guest-run.sh` ~line 525: `app_ids="ca.furrypaws.healthtracker.app.dev ca.furrypaws.healthtracker.app ca.furrypaws.healthtracker"` and adjust its comment. Run `shellcheck scripts/mac-vm/guest-run.sh .github/scripts/ui-test-budget.sh`.
5. `docs/mac-vm.md`: container path. CLAUDE.md "Deployment targets" bullet: Release IDs plus "Debug builds use `ca.furrypaws.healthtracker.app.dev` (…), named HealthTracker Dev, with App Group `group.ca.furrypaws.healthtracker.app.dev.watch`, so they install next to TestFlight builds."
6. Run the grep in the last acceptance criterion and review each hit.
7. App code can't be built on Linux; the Mac VM `build` job and CI verify the project (the orchestrator runs them).
</details>
