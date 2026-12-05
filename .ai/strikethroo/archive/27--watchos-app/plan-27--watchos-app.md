---
id: 27
summary: "Add a small watchOS 26 companion app that shows today's calories, logs recent or favourite foods and logs a weight, all through the iPhone, with no new CI job"
created: 2026-12-04
---

# Plan: watchOS Companion App

## Original Work Order

> **#94 Add a watchOS app**
>
> It should support watchOS ‘26 because I’m still running a Series 7.

## Plan Clarifications

The plan was written in autonomous mode. On 2026-12-04 the user answered the open questions through the orchestrator; those rows start with "User:". The rest are auto-resolved or assumptions.

| Question | Answer |
| --- | --- |
| What should the watch app do? | User: the Today glance and one-tap logging of Favourites and Recents, as planned, **plus logging a weight from the watch**. The weight entry is minimal: a Digital Crown picker, in the iPhone's weight unit, timestamped now, sent to the iPhone over WatchConnectivity like the food logs and saved there through the existing weight path, including Health sync. No complication, no food search. Also out: new foods, editing, notes, Siri on the watch. |
| Where does the watch get its data? | User: from the iPhone over WatchConnectivity; the watch keeps no store (the recommended default). The default build has no iCloud (it needs a paid account, `Config/HealthTracker.xcconfig`), so CloudKit isn't an option. The iPhone sends a small snapshot and applies the watch's log requests to its own store. |
| Which watchOS version? | Auto-resolved from the issue: deployment target watchOS 26.0, so a Series 7 can run it. The iOS and macOS targets stay at 27.0. |
| Companion or independent app? | Assumption: a companion app embedded in the iOS app (installed from the iPhone). It needs the iPhone for data anyway, and one install keeps personal-team signing simple. |
| Is a Mac or iPad involved? | Assumption: no. The watch pairs with an iPhone only. The macOS destination doesn't embed or build the watch app, and the iPad build ignores WatchConnectivity (`WCSession.isSupported()` is false there). |
| Can it be signed without a paid Apple Developer account? | Assumption: yes. A personal team can sign a watch app embedded in its iOS app, with the same 7-day expiry as the iPhone build (README "Running on a device"). WatchConnectivity needs no entitlement. Not confirmed on a device; the plan says so in the README. |
| What does CI run for the watch? | Assumption, from the issue's CI-cost concern and `.github/actions/setup-xcode`: no new job and no watchOS simulator. The iPhone job's existing `build-for-testing` builds the embedded watch app, so a watch compile error fails CI. The snapshot and request rules are tested on Linux in HealthCore. The image's watchOS runtimes stay deleted, because they caused the launch timeouts that step works around. |
| How are watch screenshots made for the PR? | User: on the `utm-mac-1` Mac VM, not CI (the recommended default). Install a watchOS 26 simulator runtime there once, run the watch app against a seeded iPhone, and capture with `xcrun simctl io screenshot` and `recordVideo`. |
| Is backwards compatibility needed? | Auto-resolved: no data change. The SwiftData schema (`SchemaV7`), the backup format and Health sync are untouched. The snapshot and request messages are new, and both ends ship in one app bundle, so they carry a version number but need no migration. |
| How does the watch name a food? (refinement) | Auto-resolved: with HealthIntents' `EntityID` string (`Packages/HealthIntents/Sources/HealthIntents/EntityID.swift`), the base64 of the food's `PersistentIdentifier`, which Siri and Spotlight already use. The watch treats it as opaque. |
| Where does the "log this request" logic live, and how is it tested in CI? (refinement) | Auto-resolved from the project's package rules: a HealthStore helper (no WatchConnectivity) takes the food's identifier, amount and tap time, picks the meal with `SpokenLogTarget`, and logs with `FoodEntry.log(_:into:in:)`. HealthStore tests cover it in the macOS job. `WatchLink` only decodes, converts the ID and calls it. No CI job needs a watch simulator. |
| How are repeated requests detected across launches? (refinement) | Assumption: `WatchLink` keeps the last 100 applied request IDs in the iPhone's `UserDefaults`. They are device state, not data, so no schema or backup change. |
| What amount does a tap log? (refinement) | Auto-resolved: `Food.suggestedAmount` (HealthStore `QuickLogging.swift`), the same prefill Add Food uses. A food with no suggested amount is left out of the watch list. |
| How does release-please bump the watch app's version? (refinement) | Auto-resolved from `release-please-config.json`: its generic updater rewrites every `project.yml` line marked `# x-release-please-version`, so the watch target's `MARKETING_VERSION` line carries the marker. The config doesn't change. |
| Where does the watch get the weight unit? | User (via the orchestrator's note): in the iPhone's snapshot. Auto-resolved: the iPhone reads `BodyWeightUnit.current` (`HealthTracker/Shared/Units.swift`) and maps it to HealthCore's `SiriAnswers.WeightUnit`, as `SiriSupport.swift` already does, because `BodyWeightUnit` lives in the app target and the watch links HealthCore only. Plan 16 will sync units through iCloud key-value storage into the iPhone's `UserDefaults`, so the snapshot picks up a synced change the same way as a local one. |
| When does a unit change reach the watch? | Assumption: `WatchLink` also sends a snapshot when `UserDefaults` changes and a unit differs from the last snapshot's. That covers a change in Settings and, once plan 16 lands, one from another device. |
| Does the snapshot carry the energy unit too? | Assumption: yes. The Today glance shows calories, and the iPhone's Today formats them in the user's energy unit (`EnergyUnit`, already in HealthCore). One more enum value is cheaper than a glance that disagrees with the phone. |
| Where does the crown picker start? | Assumption: at the most recent weight (the snapshot carries its kilograms, from the existing reverse-timestamp `WeightEntry` query in HealthStore `Queries.swift`), converted to the unit and rounded to 0.1. With no weight yet it starts at 70 kg or 155 lb. Most days' weight is close to the last one, so this keeps crown turns short. |
| What range and step does the picker use? | Assumption: 0.1 in the display unit (what `WeightForm` and Siri answers show), from 20 to 300 kg, or 45 to 660 lb. The bounds only stop a runaway crown spin; `WeightForm` itself only checks the value is above zero. |
| How is a watch weight saved and synced to Health? | Auto-resolved: through `WeightEntry.log(kilograms:at:in:)` (HealthStore `SpokenLogging.swift`), the path Siri's Log Weight uses. It makes an app-origin entry, and `HealthSyncCoordinator` syncs about two seconds after a main-context save that touches `WeightEntry`. So `WatchLink` applies requests on the main context. The watch sends kilograms (converted on the watch with `Measurement`), so storage stays in kilograms. |
| Do HealthCore's platforms change? | Auto-resolved from `Packages/HealthCore/Package.swift`: HealthCore adds `.watchOS("26.0")` so the watch can use its types. HealthStore, HealthSync, LabelScanning and HealthIntents are not linked into the watch and stay iOS and macOS only. |

## Executive Summary

This plan adds `HealthTrackerWatch`, a small SwiftUI app for watchOS 26 that comes with the iPhone app. It has three screens: a Today glance with calories eaten, goal and remaining; a list of the iPhone's favourite and recent foods where one tap logs that food again; and a Weight screen where the Digital Crown sets a weight in the iPhone's unit and one tap logs it at the current time. Logging happens on the iPhone: the watch sends a request, and the iPhone writes the entry to its store with the same code Siri uses. So Apple Health sync (weight and nutrition), undo history and backups behave as they do for any other entry.

The default build has no iCloud, so each device has its own store. WatchConnectivity is the only way to share data without a paid account or a server, which fits the project's no-lock-in rule. The watch keeps no database, so no SwiftData schema has to run on watchOS 26 and nothing new needs migrating.

CI cost stays almost flat. The watch app is embedded in the iOS app, so the iPhone job's existing build compiles it. No watch simulator runs in CI. The data rules live in HealthCore and are tested on Linux.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| No watch app. | `HealthTrackerWatch` target (watchOS 26.0), embedded in the iOS app. | Issue #94; the user's Series 7 can't run watchOS 27. |
| HealthCore declares iOS 27 and macOS 27. | It also declares watchOS 26. | The watch decodes the snapshot and formats calories and weight with HealthCore types. |
| Weight is logged on the iPhone, iPad, Mac or by Siri. | Also from the watch, saved on the iPhone and synced to Health from there. | The user's answer: weighing in is a quick daily task that suits the wrist. |
| The iPhone app has no WatchConnectivity. | An iOS-only watch link sends a snapshot (with the display units and last weight) and applies food and weight log requests. | Without iCloud, the iPhone's store is the only copy of the data. |
| The snapshot and request formats don't exist. | Versioned `Codable` types and their rules in HealthCore, tested on Linux. | Keeps logic out of Apple-only code, per CLAUDE.md. |
| CI builds iOS and macOS only. | The iPhone build also compiles the watch app. No new job. | The macOS runners are already the bottleneck. |

### Background

- `project.yml` has one multiplatform `HealthTracker` target (`supportedDestinations: [iOS, macOS]`) plus test bundles. HealthSync is already linked only on iOS with `destinationFilters: [iOS]`; the watch dependency uses the same filter.
- `.github/actions/setup-xcode` deletes the image's tvOS and watchOS simulator runtimes because their failing mounts delayed UI test launches. Xcode 27.2 on the runner and on the Mac VM has the watchOS 27.2 SDK, which builds for a watchOS 26.0 deployment target. The Mac VM has no watchOS simulator runtime installed (checked with `xcrun simctl list runtimes` on 2026-12-04).
- Existing logic to reuse: `DaySummary.load(day:in:)` (HealthStore) for calories eaten, goal and remaining; `FoodEntry.recents(in:)` and the favourites query (HealthStore `QuickLogging.swift`) for the food list; `SpokenLogTarget` (HealthCore) and `FoodEntry.log(_:into:in:)` (HealthStore `SpokenLogging.swift`) for "log this food to the current meal". The last amount comes from `RecentFoods` rules in HealthCore. `WeightEntry.log(kilograms:at:in:)` (HealthStore `SpokenLogging.swift`) for a weight, and the latest-weight query in HealthStore `Queries.swift` for the picker's starting value.
- The weight unit is the app-target `BodyWeightUnit` (`HealthTracker/Shared/Units.swift`), stored in `UserDefaults` under `PreferenceKey.bodyWeightUnit` and defaulting to the locale. HealthCore has a matching `SiriAnswers.WeightUnit` (kilograms, pounds). Plan 16 (settings sync) keeps `UserDefaults` as what the app reads.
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
  Store --> HS[Health sync, existing]
  Link -- updateApplicationContext: snapshot incl. units, last weight --> Watch[HealthTrackerWatch]
  Watch -- sendMessage / transferUserInfo: food or weight request --> Link
  Snap -.used by.-> Link
  Snap -.used by.-> Watch
```

### Shared message types (HealthCore)
**Objective**: Define what crosses between the devices, and test it on Linux.

HealthCore gets a `Watch` folder with a `WatchSnapshot` (format version, the day it describes, eaten, goal and remaining kilocalories, the time it was made, the energy unit (`EnergyUnit`) and weight unit (`SiriAnswers.WeightUnit`), the latest weight in kilograms if there is one, and up to 20 foods: an opaque food ID (an `EntityID` string), name, brand, the amount a tap logs (`Food.suggestedAmount`) and its label text, and whether it is a favourite) and a `WatchLogRequest` (format version, a request ID, the time the watch tapped, and one of two payloads: a food (food ID and amount) or a weight (kilograms)). Both are `Codable` with a fixed JSON encoding. Pure rules go here too: building the food list from favourites and recents (favourites first, no duplicates, capped), whether a snapshot is stale (made on an earlier day, so the Today glance shows "Open HealthTracker on your iPhone" instead of yesterday's totals), rejecting a request with an unknown version or a weight outside the picker's range, and the weight picker's rules: its bounds and 0.1 step in each unit, its starting value (last weight converted and rounded, else 70 kg or 155 lb), and converting the picked value to kilograms. HealthCore's `Package.swift` adds `.watchOS("26.0")`; no other package changes platforms.

### iPhone side: WatchLink
**Objective**: Keep the watch's snapshot current and log what the watch asks for.

A new `HealthTracker/Watch/WatchLink.swift`, compiled for iOS only (`#if os(iOS)` and `canImport(WatchConnectivity)`), activates `WCSession` at launch when it is supported and a watch app is installed. It sends a fresh snapshot with `updateApplicationContext` at launch, when the app becomes active, after any save through the app's model contexts (the same save notification the Spotlight indexer watches), and when the watch asks for one. It also sends one when `UserDefaults` changes and the weight or energy unit differs from the last snapshot's (a Settings change, or with plan 16 an iCloud one). Incoming requests (`didReceiveMessage` with a reply, and `didReceiveUserInfo` for queued ones) are decoded and handed to a new HealthStore helper on the app's main context, as one undo step:

- A food request's ID is turned back into a `PersistentIdentifier` with `EntityID`, and the food's amount is logged into the meal `SpokenLogTarget` picks for the tap time (via `FoodEntry.log(_:into:in:)`).
- A weight request is logged with `WeightEntry.log(kilograms:at:in:)` at the tap time. That makes an app-origin weight, and the main-context save starts `HealthSyncCoordinator`'s sync, which writes it to Health as it does for Siri's weights.

A request ID already applied (the last 100 are kept in `UserDefaults`) is ignored, so a retried request can't log twice. The reply says logged or failed (food deleted, amount no longer fits, weight out of range), and a new snapshot follows.

### Watch app: HealthTrackerWatch
**Objective**: Three plain SwiftUI screens that work on watchOS 26.

A new `HealthTrackerWatch/` folder with its own `App`, a session delegate and three views in a `TabView` (vertical paging): Today, Log and Weight. It links HealthCore only. It keeps the last snapshot on disk in its own container so it opens instantly, and asks the iPhone for a new one when it becomes active. Tapping a food sends the request with `sendMessage` when the iPhone is reachable, and `transferUserInfo` otherwise, which iOS delivers when it can. The row shows a check once the reply arrives, or "Sent, will log when your iPhone is nearby" when it was queued. Empty states: no snapshot yet ("Open HealthTracker on your iPhone"), and no foods yet ("Log a food on your iPhone first"). Calories use the same formatting as the iPhone's Today, from HealthCore, in the snapshot's energy unit.

The Weight screen shows one large number with its unit (for example "82.4 kg") and a Log button. The number is bound to the Digital Crown (`digitalCrownRotation`, with haptic detents at each 0.1 step) using the HealthCore picker rules, and starts at the last weight. Log sends a weight request stamped now, then shows the same check or "Sent, will log when your iPhone is nearby" as a food. There is no time, note or history on the watch. Before any snapshot has arrived the screen shows "Open HealthTracker on your iPhone", because the unit isn't known yet. VoiceOver reads the value with its unit, and it can be adjusted with swipes as well as the crown.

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
- **A weight logged while the iPhone app is in the background doesn't reach Health right away**: `HealthSyncCoordinator` syncs about two seconds after the save, and iOS may suspend an app woken by `sendMessage` sooner.
    - **Mitigation**: The weight is saved first, so it's never lost. The next sync (app becomes active, or the next save) writes it, as it does for any app-origin weight not yet synced. The PR says whether a background-delivered weight reached Health on the Mac VM, or that it's unverified.
- **Crown value drifts from what's saved**: picking 182.4 lb is stored as kilograms.
    - **Mitigation**: The same `Measurement` conversion as `WeightForm`, and a HealthCore test that every 0.1 step in pounds round-trips to the same displayed value.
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

- **Overlap with plans in flight**: plan 22 (`today-summary-logging`, #88 and #84) may change what Today shows, and plan 16 (settings sync) changes how unit preferences reach `UserDefaults`.
    - **Mitigation**: The snapshot uses `DaySummary`, so it follows Today's numbers, and reads units from `UserDefaults`, which plan 16 keeps as what the app reads. Whichever merges second rebases.
</details>

## Success Criteria

### Primary Success Criteria
1. `xcodegen generate` produces a project where the iOS app embeds `HealthTrackerWatch` (deployment target watchOS 26.0) and the macOS app does not.
2. The iPhone CI job builds the watch app; a deliberate compile error in `HealthTrackerWatch/` fails CI. No new CI job exists.
3. `swift test` in `Packages/HealthCore` passes on Linux with tests for the snapshot encoding (units and last weight included), the food list rule, staleness, request versioning, both request payloads, and the weight picker rules (bounds, step, starting value, pound-to-kilogram round trip). HealthStore tests (macOS job) cover logging a food request into the right meal, a deleted food, an amount that no longer fits, a weight request saved as an app-origin `WeightEntry` at the tap time, and an out-of-range weight rejected.
4. On a watchOS 26 simulator paired with an iOS simulator, the watch shows today's calories from seeded data; tapping a recent food adds an entry to the current meal on the iPhone; and logging a weight with the crown adds it to the iPhone's Weight list in the iPhone's unit. A repeated request ID doesn't log twice. Changing the iPhone's weight unit updates the watch's Weight screen.
5. iOS, iPad and macOS builds and tests still pass, with no change to their UI.
6. Screenshots of the watch's Today, Log and Weight screens (with data, and the no-snapshot empty state; Weight in both kg and lb) and a video of logging a weight with the crown and seeing it on the iPhone are in the PR, with realistic sample foods and weights. Each screen meets the Demo Readiness checklist, checked in dark mode only (watchOS has no light mode) and at a larger Dynamic Type size.

## Self Validation

1. Run `swift test` in `Packages/HealthCore` on Linux and confirm the new watch tests run and pass.
2. On the Mac VM (`scripts/mac-vm/run.sh sh …`): `xcodegen generate`, then `xcodebuild build` of the `HealthTracker` scheme for `generic/platform=iOS Simulator` and for `platform=macOS`; confirm the iOS app bundle contains `Watch/HealthTrackerWatch.app` with `MinimumOSVersion` 26.0 in its Info.plist, and the macOS app has no Watch folder.
3. On the Mac VM, install a watchOS 26 simulator runtime (`xcodebuild -downloadPlatform watchOS` with a 26.x build), create an iPhone and watchOS 26 simulator pair (`xcrun simctl pair`), install the iOS app with `-seed-quick-logging YES -seed-trends YES` (foods plus a weight history), launch both, and take screenshots of the watch's Today, Log and Weight screens with `xcrun simctl io <watch> screenshot`. Tap a food by hand in the watch simulator and confirm with an iPhone Log screenshot (`xcrun simctl io <iphone> screenshot`) that the entry was added to the current meal. No watch UI test target is added: the request handling is covered by HealthStore tests.
4. Record the weight flow with `xcrun simctl io <watch> recordVideo`: turn the crown from the last weight, tap Log, see the check. Then screenshot the iPhone's Weight list showing the new entry at the current time. Switch the iPhone's weight unit in Settings and screenshot the watch's Weight screen again.
5. With Health connected in the iOS simulator, confirm the watch-logged weight appears in the simulator's Health app. If the simulator can't show it, say in the PR that the Health write is unverified beyond the existing sync tests.
6. Take the empty-state screenshots (Today and Weight) on a fresh watch simulator before the iPhone app has run.
7. Push and confirm the iPhone job's `build-for-testing` log shows the watch target compiling, and compare the job's duration with the previous main run.
8. Embed the screenshots and video in the PR per `POST_EXECUTION.md`, and say there that the watch media came from the Mac VM, not CI, and that installing on a real Series 7 (and the crown's feel on real hardware) is unverified.

## Documentation

- README: a short "Apple Watch" section (what it does, including weight logging in the iPhone's unit, that it needs the iPhone nearby or later delivery, watchOS 26 minimum), the personal-team install steps in "Running on a device", the new target and folder in Layout, and the CI note that the iPhone job builds the watch app.
- CLAUDE.md: add the watchOS 26.0 deployment target next to iOS and macOS 27.0, and the rule that the watch links HealthCore only.
- No AGENTS.md exists.

## Resource Requirements

### Development Skills
SwiftUI on watchOS (including Digital Crown input), WatchConnectivity, XcodeGen multi-platform targets, SwiftData on iOS.

### Technical Infrastructure
Xcode 27.2 (watchOS 27.2 SDK), a watchOS 26 simulator runtime on the Mac VM only, XcodeGen. No new package dependencies.

## Integration Strategy

The watch reuses HealthStore's logging and summary helpers on the iPhone side, so Health sync, Spotlight indexing and backups see watch-logged food entries and weights like any other. With iCloud on, entries logged from the watch sync to the iPad and Mac through the iPhone's store as usual.

## Notes

### Ordering With Other Plans

Suggested overall order: plan 28 first; then plans 15, 16, 17, 18, 20, 21, 22, 23, 26 and 27 in any order; then plan 19 (after 20), 25 (after 26), 29 (after 21 and 22), 30 and 31 (after 21); plan 24 last. Separately, plan 15 (at least its #46 part) must land before CloudKit sync is turned on.

- **Lands after:**
  - plan 28 (build warnings CI gate), recommended. Once plan 28's CI gate is in, every later PR must build without warnings.
- **Lands before:** nothing.
- **No required order (whichever lands second rebases):**
  - plan 16 (settings sync): The watch snapshot carries the unit settings that plan 16 syncs.
  - plan 22 (Today summary and logging): The watch glance shows the same numbers as Today.

- Out of scope (confirmed by the user's answers): complications or Smart Stack widgets, food search, a watch store. Also out unless asked: Siri on the watch, HealthKit on the watch, CloudKit on the watch, weight history or trends on the watch, editing a weight's time or note from the watch.
- Overlap with other plans in this batch: plan 22 (Today summary) affects the numbers the snapshot carries; plan 16 (settings sync) syncs the unit preferences into `UserDefaults` in iCloud builds, which the snapshot reads and watches; plan 28 (build warnings CI gate) will make watch-target warnings fail CI too, so whichever lands second must leave the watch target warning-free. Plan 25 (generated demo data) could replace `-seed-quick-logging` for the screenshots.
- Change Log: 2026-12-04, user's answers applied: added weight logging from the watch (a crown picker in the iPhone's unit, timestamped now, saved on the iPhone through `WeightEntry.log` so Health sync picks it up); the snapshot now carries the energy and weight units and the last weight, and is resent when a unit changes; confirmed WatchConnectivity with no watch store and Mac VM screenshots; added the Weight screen's states, a weight-flow video and a Health check to validation.
- Change Log: 2026-12-04, refinement: named the food ID (`EntityID`), moved request handling into a HealthStore helper so CI tests it without a watch simulator, kept applied request IDs in `UserDefaults`, used `Food.suggestedAmount` for the tap amount, and corrected the release-please note (a line marker, not a config change).
- Change Log: 2026-12-04, created and refined in autonomous mode by a subagent; the approval gate was skipped because the user was unavailable. Open questions are marked in Plan Clarifications.
- 2026-12-04: Added an "Ordering With Other Plans" section listing which plans this one lands before and after, from one dependency graph shared by plans 15 to 31.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### Dependency Diagram

```mermaid
graph TD
    001[Task 001: HealthCore watch messages] --> 002[Task 002: HealthStore watch helpers]
    001 --> 004[Task 004: Watch app target]
    002 --> 003[Task 003: iPhone WatchLink]
    003 --> 005[Task 005: Docs and verification]
    004 --> 005
```

### ✅ Phase 1: Shared rules
**Parallel Tasks:**
- ✔️ Task 001: HealthCore watch messages and rules

### ✅ Phase 2: Both ends' foundations
**Parallel Tasks:**
- ✔️ Task 002: HealthStore watch helpers (depends on: 001)
- ✔️ Task 004: Watch app target (depends on: 001)

### ✅ Phase 3: iPhone link
**Parallel Tasks:**
- ✔️ Task 003: iPhone WatchLink (depends on: 002)

### ✅ Phase 4: Docs and verification
**Parallel Tasks:**
- ✔️ Task 005: Docs, Mac VM verification and media (depends on: 003, 004)

### Post-phase Actions

### Execution Summary
- Total Phases: 4
- Total Tasks: 5

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-05

### Results
- HealthCore (`Watch/`): `WatchSnapshot`, `WatchLogRequest`, `WatchLogReply`, `WatchRequestLedger` (the last 100 applied IDs, plus the latest 20 outcomes), the food-list, staleness and weight-picker rules, and glance wording. It now declares `.watchOS("26.0")`, and `SiriAnswers.WeightUnit` is `Codable`. There are 16 new Linux tests, including a round-trip check of every 0.1 lb step.
- HealthStore (`WatchLogging.swift`): `WatchSnapshotStore.snapshot` and `WatchLogRequest.apply`, which reuse `SpokenLogTarget`, `FoodEntry.log` and `WeightEntry.log`. There are 6 tests (macOS job).
- App: `HealthTracker/Watch/WatchLink.swift` is iOS only and wired into `HealthTrackerApp`.
- Watch app: `HealthTrackerWatch/` has the Today, Log and Weight screens. The `project.yml` target is embedded in the iOS app only. The watch's `MARKETING_VERSION` line carries the release-please marker.
- README and CLAUDE.md are updated. There is no CI workflow change: the iPhone job's build compiles the watch app.
- Mac VM results:
  - All package tests pass (`run.sh packages`).
  - The iOS app's unit tests pass, with "iPhone build: no warnings" from `check-build-warnings.sh`.
  - A `generic/platform=iOS Simulator` build contains `HealthTracker.app/Watch/HealthTrackerWatch.app` with `MinimumOSVersion` 26.0, `WKApplication` true and `WKCompanionAppBundleIdentifier` `ca.furrypaws.healthtracker` (14 MB).
  - The macOS app has no `Watch` folder.
  - Neither VM has a watchOS simulator runtime, and the build still succeeds without one.

### Noteworthy Events
- The tasks were executed directly by the orchestrating agent rather than dispatched to sub-agents. They were small and tightly coupled, and every build check had to go through the shared Mac VMs.
- XcodeGen embedded the single-target watchOS app into "Embed Watch Content" through `destinationFilters: [iOS]`, so the copy-files fallback wasn't needed.
- Neither Mac VM has a watchOS simulator runtime (`xcrun simctl runtime list` on both: iOS 27.2 only). Per the coordinator's instruction, none was installed. So the watch screenshots, the weight video and Self Validation steps 3 to 6 (paired simulators, tapping a food, the unit change, the Health check, the empty states) were not done, and the PR lists them as unverified.
- Code review gate result, verbatim: `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. ...","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. ..."}` (the stderr/stdout detail is trimmed here; the harness asked for permission to write the readiness file).
- Independent review (a fresh general-purpose subagent on `git diff origin/main...HEAD`) found:
  - **Fixed:** (1) Watch requests made before activation, or failed `transferUserInfo` transfers, could be lost, and a queued request's outcome was never shown. Requests are now held until activation, transfer errors are reported, and the snapshot carries the latest outcomes, which resolve queued rows.
  - **Fixed:** (2) `edit(undoManager: nil)` swallows save errors, so a failed save was reported as logged and recorded as applied. `WatchLink` now saves again to surface the error, rolls back, and replies `notSaved` without recording the ID.
  - **Fixed:** (4) `sentUnits` was set before the send succeeded.
  - **Not fixed, left to the user:** (3) Linking HealthCore bundles its 7.6 MB `ReferenceFoods.json` into the watch app. Splitting the resource into its own target is a wider HealthCore change than this plan covers.

### Necessary follow-ups
- Watch screenshots, the weight video and the paired-simulator checks, which need a watchOS 26 simulator runtime on a Mac VM, if the user wants them.
- Installing on a real Series 7 with personal-team signing.
- Optionally, keep `ReferenceFoods.json` out of the watch app.
