---
id: 27
summary: "Add a small watchOS 26 companion app that shows today's calories and logs recent or favourite foods through the iPhone, with no new CI job"
created: 2026-12-04
---

# Plan: watchOS Companion App

## Original Work Order

> **#94 Add a watchOS app**
>
> It should support watchOS ‘26 because I’m still running a Series 7.

## Plan Clarifications

The user was not available; this plan was written in autonomous mode and the approval gate was skipped. No row below is a user answer.

| Question | Answer |
| --- | --- |
| What should the watch app do? | **Open — needs user**: recommended default is two screens. A Today glance (calories eaten, goal and remaining, as the iPhone's Today shows them) and a Log list of the iPhone's Favourites and Recent foods, where a tap logs that food's last amount to the current meal. No food search, no new foods, no weight entry, no editing, no complications, no Siri on the watch. The issue names no feature, so this is the smallest app that is useful on a wrist. |
| Where does the watch get its data? | **Open — needs user**: recommended default is from the iPhone over WatchConnectivity. The default build has no iCloud (it needs a paid account, `Config/HealthTracker.xcconfig`), so the watch can't share the store through CloudKit. The watch keeps no SwiftData store. The iPhone sends it a small snapshot and applies the watch's log requests to its own store. |
| Which watchOS version? | Auto-resolved from the issue: deployment target watchOS 26.0, so a Series 7 can run it. The iOS and macOS targets stay at 27.0. |
| Companion or independent app? | Assumption: a companion app embedded in the iOS app (installed from the iPhone). It needs the iPhone for data anyway, and one install keeps personal-team signing simple. |
| Is a Mac or iPad involved? | Assumption: no. The watch pairs with an iPhone only. The macOS destination doesn't embed or build the watch app, and the iPad build ignores WatchConnectivity (`WCSession.isSupported()` is false there). |
| Can it be signed without a paid Apple Developer account? | Assumption: yes. A personal team can sign a watch app embedded in its iOS app, with the same 7-day expiry as the iPhone build (README "Running on a device"). WatchConnectivity needs no entitlement. Not confirmed on a device; the plan says so in the README. |
| What does CI run for the watch? | Assumption, from the issue's CI-cost concern and `.github/actions/setup-xcode`: no new job and no watchOS simulator. The iPhone job's existing `build-for-testing` builds the embedded watch app, so a watch compile error fails CI. The snapshot and request rules are tested on Linux in HealthCore. The image's watchOS runtimes stay deleted, because they caused the launch timeouts that step works around. |
| How are watch screenshots made for the PR? | **Open — needs user**: recommended default is on the `utm-mac-1` Mac VM: install a watchOS 26 simulator runtime there once, run the watch app against a seeded snapshot, and take screenshots with `xcrun simctl io screenshot`. They are not produced by CI. |
| Is backwards compatibility needed? | Auto-resolved: no data change. The SwiftData schema (`SchemaV7`), the backup format and Health sync are untouched. The snapshot and request messages are new, and both ends ship in one app bundle, so they carry a version number but need no migration. |
| How does the watch name a food? (refinement) | Auto-resolved: with HealthIntents' `EntityID` string (`Packages/HealthIntents/Sources/HealthIntents/EntityID.swift`), the base64 of the food's `PersistentIdentifier`, which Siri and Spotlight already use. The watch treats it as opaque. |
| Where does the "log this request" logic live, and how is it tested in CI? (refinement) | Auto-resolved from the project's package rules: a HealthStore helper (no WatchConnectivity) takes the food's identifier, amount and tap time, picks the meal with `SpokenLogTarget`, and logs with `FoodEntry.log(_:into:in:)`. HealthStore tests cover it in the macOS job. `WatchLink` only decodes, converts the ID and calls it. No CI job needs a watch simulator. |
| How are repeated requests detected across launches? (refinement) | Assumption: `WatchLink` keeps the last 100 applied request IDs in the iPhone's `UserDefaults`. They are device state, not data, so no schema or backup change. |
| What amount does a tap log? (refinement) | Auto-resolved: `Food.suggestedAmount` (HealthStore `QuickLogging.swift`), the same prefill Add Food uses. A food with no suggested amount is left out of the watch list. |
| How does release-please bump the watch app's version? (refinement) | Auto-resolved from `release-please-config.json`: its generic updater rewrites every `project.yml` line marked `# x-release-please-version`, so the watch target's `MARKETING_VERSION` line carries the marker. The config doesn't change. |
| Do HealthCore's platforms change? | Auto-resolved from `Packages/HealthCore/Package.swift`: HealthCore adds `.watchOS("26.0")` so the watch can use its types. HealthStore, HealthSync, LabelScanning and HealthIntents are not linked into the watch and stay iOS and macOS only. |

## Executive Summary

This plan adds `HealthTrackerWatch`, a small SwiftUI app for watchOS 26 that comes with the iPhone app. It has two screens: a Today glance with calories eaten, goal and remaining, and a list of the iPhone's favourite and recent foods where one tap logs that food again. Logging happens on the iPhone: the watch sends a request, and the iPhone writes the entry to its store with the same rules Siri and Log Again use. So Apple Health sync, undo history and backups behave as they do for any other entry.

The default build has no iCloud, so each device has its own store. WatchConnectivity is the only way to share data without a paid account or a server, which fits the project's no-lock-in rule. The watch keeps no database, so no SwiftData schema has to run on watchOS 26 and nothing new needs migrating.

CI cost stays almost flat. The watch app is embedded in the iOS app, so the iPhone job's existing build compiles it. No watch simulator runs in CI. The data rules live in HealthCore and are tested on Linux.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| No watch app. | `HealthTrackerWatch` target (watchOS 26.0), embedded in the iOS app. | Issue #94; the user's Series 7 can't run watchOS 27. |
| HealthCore declares iOS 27 and macOS 27. | It also declares watchOS 26. | The watch decodes the snapshot and formats calories with HealthCore types. |
| The iPhone app has no WatchConnectivity. | An iOS-only watch link sends a snapshot and applies log requests. | Without iCloud, the iPhone's store is the only copy of the data. |
| The snapshot and request formats don't exist. | Versioned `Codable` types and their rules in HealthCore, tested on Linux. | Keeps logic out of Apple-only code, per CLAUDE.md. |
| CI builds iOS and macOS only. | The iPhone build also compiles the watch app. No new job. | The macOS runners are already the bottleneck. |

### Background

- `project.yml` has one multiplatform `HealthTracker` target (`supportedDestinations: [iOS, macOS]`) plus test bundles. HealthSync is already linked only on iOS with `destinationFilters: [iOS]`; the watch dependency uses the same filter.
- `.github/actions/setup-xcode` deletes the image's tvOS and watchOS simulator runtimes because their failing mounts delayed UI test launches. Xcode 27.2 on the runner and on the Mac VM has the watchOS 27.2 SDK, which builds for a watchOS 26.0 deployment target. The Mac VM has no watchOS simulator runtime installed (checked with `xcrun simctl list runtimes` on 2026-12-04).
- Existing logic to reuse: `DaySummary.load(day:in:)` (HealthStore) for calories eaten, goal and remaining; `FoodEntry.recents(in:)` and the favourites query (HealthStore `QuickLogging.swift`) for the food list; `SpokenLogTarget` (HealthCore) and `FoodEntry.log(_:into:in:)` (HealthStore `SpokenLogging.swift`) for "log this food to the current meal". The last amount comes from `RecentFoods` rules in HealthCore.
- `HealthSync/HealthKitGateway.swift` already has an `os(watchOS)` branch, but HealthSync is not used on the watch: the iPhone writes to Health as it does now.

## Architectural Approach

```mermaid
flowchart LR
  subgraph iPhone
    Store[(SwiftData store)] --> Link[WatchLink, iOS only]
    Link -->|apply request| Store
  end
  subgraph HealthCore
    Snap[WatchSnapshot + WatchLogRequest rules]
  end
  Link -- updateApplicationContext: snapshot --> Watch[HealthTrackerWatch]
  Watch -- sendMessage / transferUserInfo: log request --> Link
  Snap -.used by.-> Link
  Snap -.used by.-> Watch
```

### Shared message types (HealthCore)
**Objective**: Define what crosses between the devices, and test it on Linux.

HealthCore gets a `Watch` folder with a `WatchSnapshot` (format version, the day it describes, eaten, goal and remaining kilocalories, the time it was made, and up to 20 foods: an opaque food ID (an `EntityID` string), name, brand, the amount a tap logs (`Food.suggestedAmount`) and its label text, and whether it is a favourite) and a `WatchLogRequest` (format version, a request ID, the food ID, the amount and the time the watch tapped it). Both are `Codable` with a fixed JSON encoding. Pure rules go here too: building the food list from favourites and recents (favourites first, no duplicates, capped), whether a snapshot is stale (made on an earlier day, so the Today glance shows "Open HealthTracker on your iPhone" instead of yesterday's totals), and rejecting a request with an unknown version. HealthCore's `Package.swift` adds `.watchOS("26.0")`; no other package changes platforms.

### iPhone side: WatchLink
**Objective**: Keep the watch's snapshot current and log what the watch asks for.

A new `HealthTracker/Watch/WatchLink.swift`, compiled for iOS only (`#if os(iOS)` and `canImport(WatchConnectivity)`), activates `WCSession` at launch when it is supported and a watch app is installed. It sends a fresh snapshot with `updateApplicationContext` at launch, when the app becomes active, after any save through the app's model contexts (the same save notification the Spotlight indexer watches), and when the watch asks for one. Incoming requests (`didReceiveMessage` with a reply, and `didReceiveUserInfo` for queued ones) are decoded, their food ID is turned back into a `PersistentIdentifier` with `EntityID`, and they are handed to a new HealthStore helper that logs the food's amount into the meal `SpokenLogTarget` picks for the request's tap time (via `FoodEntry.log(_:into:in:)`) and saves, as one undo step. A request ID already applied (the last 100 are kept in `UserDefaults`) is ignored, so a retried request can't log twice. The reply says logged or failed (food deleted, amount no longer fits), and a new snapshot follows.

### Watch app: HealthTrackerWatch
**Objective**: Two plain SwiftUI screens that work on watchOS 26.

A new `HealthTrackerWatch/` folder with its own `App`, a session delegate and two views in a `TabView` (vertical paging): Today and Log. It links HealthCore only. It keeps the last snapshot on disk in its own container so it opens instantly, and asks the iPhone for a new one when it becomes active. Tapping a food sends the request with `sendMessage` when the iPhone is reachable, and `transferUserInfo` otherwise, which iOS delivers when it can. The row shows a check once the reply arrives, or "Sent, will log when your iPhone is nearby" when it was queued. Empty states: no snapshot yet ("Open HealthTracker on your iPhone"), and no foods yet ("Log a food on your iPhone first"). Calories use the same formatting as the iPhone's Today, from HealthCore.

### Project and signing
**Objective**: Build and embed the watch app without a paid account.

`project.yml` gets a `HealthTrackerWatch` target: `type: application`, `platform: watchOS`, deployment target 26.0, bundle ID `ca.furrypaws.healthtracker.watchkitapp`, `WKApplication` and `WKCompanionAppBundleIdentifier` (`ca.furrypaws.healthtracker`) in the generated Info.plist, and the shared `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION`. The `HealthTracker` target depends on it with `destinationFilters: [iOS]`, so it lands in the iOS app's Watch folder and the macOS build ignores it. The watch has no entitlements. The watch target's `MARKETING_VERSION` line carries the `# x-release-please-version` marker, so release-please bumps it with the app's. If XcodeGen can't embed a watchOS app into a multiplatform target, the fallback is to say so in the PR and embed it with an explicit copy-files phase in `project.yml`.

### CI
**Objective**: Catch watch compile errors without a new runner.

No new job. The iPhone `build-for-testing` step already builds the `HealthTracker` scheme for the iOS Simulator, which now also builds the embedded watch app for the watchOS Simulator SDK. No watchOS runtime is needed to compile. The `linux` job runs the new HealthCore tests. The macOS job is unaffected. The expected cost is the watch app's compile time on the iPhone job, about a minute for a few small files; the plan's PR reports the measured difference.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **HealthCore uses Foundation APIs newer than watchOS 26**: adding the platform could fail to compile for the watch.
    - **Mitigation**: Build the watch target on the Mac VM first. Fix any hit with an availability check, or move that file out of the watch's reach only if it is not needed there.
- **The iPhone app isn't running when the watch logs**: `transferUserInfo` is delivered only when iOS lets the app run, so the entry can arrive late.
    - **Mitigation**: Prefer `sendMessage`, which wakes the iOS app when the phone is reachable. Queued requests carry the tap time, so the entry lands in the right meal and day when it arrives. The watch says the log is pending.
- **XcodeGen embedding**: a watch app embedded in a multiplatform iOS and macOS target is an unusual layout.
    - **Mitigation**: Generate and build both destinations on the Mac VM before pushing. Fall back to a copy-files phase if needed.
- **Snapshot size**: application context has a size limit.
    - **Mitigation**: Cap the food list and send no photos.
</details>

<details>
<summary>Implementation Risks</summary>

- **Personal-team signing of the watch app is unconfirmed**.
    - **Mitigation**: Document the steps in the README and mark them unverified until the user installs it on the Series 7. Per the Mac-blocker memory, open an issue if it fails rather than block the PR.
- **CI build time on the iPhone job grows**.
    - **Mitigation**: Measure it in the PR. If it is large, build the watch only on pull requests that touch `HealthTrackerWatch/`, `project.yml` or HealthCore.
</details>

<details>
<summary>Integration Risks</summary>

- **Overlap with plans in flight**: plan 22 (`today-summary-logging`, #88 and #84) may change what Today shows, and plan 12 (#67, reminders) adds iOS app-lifecycle code next to where `WatchLink` starts.
    - **Mitigation**: The snapshot uses `DaySummary`, so it follows Today's numbers. Whichever merges second rebases.
</details>

## Success Criteria

### Primary Success Criteria
1. `xcodegen generate` produces a project where the iOS app embeds `HealthTrackerWatch` (deployment target watchOS 26.0) and the macOS app does not.
2. The iPhone CI job builds the watch app; a deliberate compile error in `HealthTrackerWatch/` fails CI. No new CI job exists.
3. `swift test` in `Packages/HealthCore` passes on Linux with tests for the snapshot encoding, the food list rule, staleness and request versioning, and HealthStore tests (macOS job) cover logging a request into the right meal, a deleted food and an amount that no longer fits.
4. On a watchOS 26 simulator paired with an iOS simulator, the watch shows today's calories from seeded data, and tapping a recent food adds an entry to the current meal on the iPhone. A repeated request ID doesn't log twice.
5. iOS, iPad and macOS builds and tests still pass, with no change to their UI.
6. Screenshots of the watch's Today and Log screens (with data, and the empty state) are in the PR, with realistic sample foods.

## Self Validation

1. Run `swift test` in `Packages/HealthCore` on Linux and confirm the new watch tests run and pass.
2. On the Mac VM (`scripts/mac-vm/run.sh sh …`): `xcodegen generate`, then `xcodebuild build` of the `HealthTracker` scheme for `generic/platform=iOS Simulator` and for `platform=macOS`; confirm the iOS app bundle contains `Watch/HealthTrackerWatch.app` with `MinimumOSVersion` 26.0 in its Info.plist, and the macOS app has no Watch folder.
3. On the Mac VM, install a watchOS 26 simulator runtime (`xcodebuild -downloadPlatform watchOS` with a 26.x build), create an iPhone and watchOS 26 simulator pair (`xcrun simctl pair`), install the iOS app with `-seed-quick-logging YES`, launch both, and take screenshots of the watch's Today and Log screens with `xcrun simctl io <watch> screenshot`. Tap a food by hand in the watch simulator and confirm with an iPhone Log screenshot (`xcrun simctl io <iphone> screenshot`) that the entry was added to the current meal. No watch UI test target is added: the request handling is covered by HealthStore tests.
4. Take the empty-state screenshot on a fresh watch simulator before the iPhone app has run.
5. Push and confirm the iPhone job's `build-for-testing` log shows the watch target compiling, and compare the job's duration with the previous main run.
6. Embed the screenshots in the PR per `POST_EXECUTION.md`, and say there that the watch screenshots came from the Mac VM, not CI, and that installing on a real Series 7 is unverified.

## Documentation

- README: a short "Apple Watch" section (what it does, that it needs the iPhone nearby or later delivery, watchOS 26 minimum), the personal-team install steps in "Running on a device", the new target and folder in Layout, and the CI note that the iPhone job builds the watch app.
- CLAUDE.md: add the watchOS 26.0 deployment target next to iOS and macOS 27.0, and the rule that the watch links HealthCore only.
- No AGENTS.md exists.

## Resource Requirements

### Development Skills
SwiftUI on watchOS, WatchConnectivity, XcodeGen multi-platform targets, SwiftData on iOS.

### Technical Infrastructure
Xcode 27.2 (watchOS 27.2 SDK), a watchOS 26 simulator runtime on the Mac VM only, XcodeGen. No new package dependencies.

## Integration Strategy

The watch reuses HealthStore's logging and summary helpers on the iPhone side, so Health sync, Spotlight indexing and backups see watch-logged entries like any other. With iCloud on, entries logged from the watch sync to the iPad and Mac through the iPhone's store as usual.

## Notes

- Out of scope unless the user asks: complications or Smart Stack widgets, Siri on the watch, weight logging, food search, HealthKit on the watch, a standalone watch store or CloudKit on the watch.
- Overlap with other plans in this batch: plan 22 (Today summary) affects the numbers the snapshot carries; plan 16 (settings sync) may change where the calorie goal lives, which `DaySummary` hides; plan 28 (build warnings CI gate) will make watch-target warnings fail CI too, so whichever lands second must leave the watch target warning-free. Plan 25 (generated demo data) could replace `-seed-quick-logging` for the screenshots.
- Change Log: 2026-12-04, refinement: named the food ID (`EntityID`), moved request handling into a HealthStore helper so CI tests it without a watch simulator, kept applied request IDs in `UserDefaults`, used `Food.suggestedAmount` for the tap amount, and corrected the release-please note (a line marker, not a config change).
- Change Log: 2026-12-04, created and refined in autonomous mode by a subagent; the approval gate was skipped because the user was unavailable. Open questions are marked in Plan Clarifications.
