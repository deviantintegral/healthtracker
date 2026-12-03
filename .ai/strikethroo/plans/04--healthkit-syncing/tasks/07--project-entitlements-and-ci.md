---
id: 7
group: "build"
dependencies: [5]
status: "completed"
created: 2026-12-03
skills:
  - xcodegen
  - github-actions
complexity_score: 5
---
# iOS-only HealthKit entitlement, usage strings, background-delivery flag and CI

## Objective
Configure the project so the iOS app declares HealthKit (and, behind a flag, background delivery) while the Mac declares none, link HealthSync on iOS only, and run HealthSync's tests on CI.

## Skills Required
XcodeGen/xcconfig, GitHub Actions.

## Acceptance Criteria
- [x] Apple's current capability documentation was checked for which HealthKit entitlements a free personal team can use; the finding is recorded in this task file and the README (task 11).
- [x] iOS builds get `com.apple.developer.healthkit` (and `com.apple.developer.healthkit.access` empty array); macOS builds get no HealthKit entitlement. This holds with `HEALTHTRACKER_CLOUDKIT` both off and on.
- [x] `HEALTHTRACKER_HEALTHKIT_BACKGROUND` (default `NO`, set in `Config/Local.xcconfig`) adds `com.apple.developer.healthkit.background-delivery` and a `HEALTHTRACKER_HEALTHKIT_BACKGROUND` compilation condition, if the documentation says it needs a paid account; otherwise it is always on and the flag is not added.
- [x] `NSHealthShareUsageDescription` and `NSHealthUpdateUsageDescription` are in `HealthTracker/Info.plist`.
- [x] `project.yml` adds the HealthSync package and links it to the app for iOS only (`platformFilter: ios`).
- [x] The macOS CI job runs `swift test --package-path Packages/HealthSync`; `actionlint .github/workflows/ci.yml` is clean; a Python `plistlib` check of each entitlements file matches the matrix above.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Never commit `*.xcodeproj`. Mirror plan 2's xcconfig indirection (`CODE_SIGN_ENTITLEMENTS = $(HEALTHTRACKER_ENTITLEMENTS_...)`). Keep CI on the existing `changes` filter so HealthSync changes trigger the macOS job.

## Input Dependencies
Task 5 (the package exists).

## Output Artifacts
Build settings and entitlements for tasks 8–10; CI coverage for tasks 5–6.

## Implementation Notes
<details>

- The default build currently has no entitlements file. Add iOS files: `HealthTracker-HealthKit-iOS.entitlements` (CloudKit off) and extend `HealthTracker-CloudKit-iOS.entitlements` with HealthKit (CloudKit on). For the background flag, add `-Background` variants or compose via a second variable; keep the matrix small and documented in a comment in `Config/HealthTracker.xcconfig`.
- In the xcconfig: `HEALTHTRACKER_ENTITLEMENTS_NO = HealthTracker/HealthTracker-HealthKit-iOS.entitlements` and `HEALTHTRACKER_ENTITLEMENTS_NO[sdk=macosx*] =` (empty), so macOS stays entitlement-free (its sandbox comes from build settings).
- CI runs unsigned for the simulator (`CODE_SIGNING_ALLOWED=NO`), so the entitlement isn't applied there; HealthKit authorization can't run on CI. Say so.
- Add `Packages/HealthSync/**` to the `changes` filter if it isn't covered by an existing glob.
- Research: search Apple's "Supported capabilities" table for HealthKit and HealthKit Background Delivery under the personal team column.
</details>

## Execution Notes (2026-12-03)

- **Personal-team finding**: Apple's [Supported capabilities (iOS)](https://developer.apple.com/help/account/reference/supported-capabilities-ios) table (fetched 2026-12-03) ticks HealthKit for ADP, ADEP and "Apple Developer" (the free account tier). It has no separate background-delivery row; [`com.apple.developer.healthkit.background-delivery`](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.healthkit.background-delivery) is part of the HealthKit capability and its page mentions no membership requirement. So background delivery is always on and `HEALTHTRACKER_HEALTHKIT_BACKGROUND` was not added. Not yet confirmed by provisioning a personal-team device build; if that fails, add the flag then. iCloud, by contrast, is ADP/ADEP only in the same table.
- **Dependency filter**: `project.yml` uses `destinationFilters: [iOS]` instead of `platformFilter: ios`. In XcodeGen, `platformFilter` is for Mac Catalyst; `destinationFilters` is the filter for `supportedDestinations` targets and applies to package dependencies. App code must guard `import HealthSync` with `#if os(iOS)`.
- **CI**: HealthStore and HealthSync tests share one step in the existing macOS job (no new macOS job). Each package keeps its own `.build`, so HealthStore compiles twice; sharing a scratch path across two root packages was judged not worth the risk. The `changes` filter is a skip list, so `Packages/HealthSync/**` already triggers the macOS job. CI builds the iOS Simulator with `CODE_SIGNING_ALLOWED=NO`, so the entitlement isn't applied and HealthKit authorization can't run there.
- **No new test**: this task is build configuration only. Verified with a Python `plistlib` script that resolves the xcconfig for each flag and platform (all four cases match), `actionlint .github/workflows/ci.yml` (clean), and `swift test` in HealthCore (22 tests pass).
