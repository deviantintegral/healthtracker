---
id: 88
summary: "On a second device, check iCloud before the welcome and skip it once synced data arrives (iPhone and iPad then offer only Apple Health), and fill the profile's empty fields when Apple Health is connected in the welcome"
created: 2026-12-22
---

# Plan: Second-Device Welcome

## Original Work Order

> I think most users will start on iphone, or ipad, and use the mac app later. I want to make sure we are syncing our profile settings. Then, when you first open the mac app, it should skip onboarding since all of the info is there. That should also make it so that we by proxy pull in the profile data from apple health like age and height.

## Plan Clarifications

| Question | Answer |
| --- | --- |
| What shows while iCloud data is still arriving on a new device? | **User** (2026-12-22): check iCloud first. Show "Checking iCloud for your data…" with a Set Up Now button. Skip the welcome if data arrives; show it if iCloud is off, has no data, or the check takes too long. |
| What does the check say? | **User** (2026-12-22, after seeing the screenshots): "Syncing with iCloud…", with no further description. This replaces "Checking iCloud for your data…" below. |
| What counts as already set up? | **User** (2026-12-22): any synced data: a profile, goal, weight or logged food. Someone who skipped the profile on iPhone isn't asked again on the Mac. |
| What does a second iPhone or iPad show? | **User** (2026-12-22): only the Apple Health page, because Health is connected on each device. |
| Does connecting Health in the welcome fill the profile? | **User** (2026-12-22): yes, automatically, empty fields only. They show on the Profile page, can be changed, and sync to the Mac. |
| Do profile settings sync already? | **Auto-resolved (codebase)**: yes. `UserProfile` (birth date, sex, height), `WeightGoal`, `CalorieGoal` and weights are in the CloudKit-mirrored store, and the units go through `PreferenceMirror`. This plan adds no synced data. |
| How long is "too long"? | **Auto-resolved**: 60 seconds. Set Up Now is there throughout. |
| Does Show Welcome and Tips Again skip too? | **Auto-resolved**: no. The user asked for the whole welcome, so it never checks iCloud and shows every page. |
| Do the screen tips change? | **Auto-resolved**: no. Tips stay per device and on by default, so a new Mac still explains its screens. |
| Backwards compatibility? | **Auto-resolved**: none needed. No schema, backup or stored-setting change. A device that has seen the welcome is unaffected. |

## Executive Summary

Each device shows the welcome once, whatever iCloud already holds. Someone who set up HealthTracker on an iPhone is asked for their units, profile and goal again on their Mac, although all of it is on its way through iCloud. This plan makes the first launch look at iCloud first. If data arrives, a Mac goes straight to the app and an iPhone or iPad offers only Apple Health, the one step that belongs to a device.

SwiftData gives no "sync finished" signal, but the mirroring underneath posts one: `NSPersistentCloudKitContainer.eventChangedNotification` reports each import. The app combines that with the iCloud account status, a query for user data and a time limit. HealthCore turns those facts into one decision, so every case is tested on Linux, and the app only gathers them and draws the result.

The Mac has no Apple Health, so it can only show birth date, sex and height if the iPhone saved them. Today that needs a tap on Fill from Apple Health. Connecting in the welcome will now fill the empty fields itself.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| The welcome opens on every device's first launch. | An iCloud build checks iCloud first, and skips the welcome when the user's data is there. | The answers already exist. |
| An empty app or a full welcome is all a new device can show. | A short "Checking iCloud for your data…" with Set Up Now. | Data takes seconds to minutes to arrive. |
| A second iPhone or iPad shows every page. | It shows only Apple Health, or nothing if Health is unavailable or connected. | Only the Health permission belongs to the device. |
| Connecting Health in the welcome imports weights; the profile needs a tap. | It also fills the profile's empty fields. | The Mac gets them through iCloud. |

### Background

- `HealthTracker/Onboarding/Onboarding.swift`: `welcomeRequested`, `claimWelcome()`, `finishWelcome(showTips:)`; `RootView` presents the sheet.
- `HealthTracker/Onboarding/WelcomeView.swift`: pages, `frozenSteps`, `connectHealth()`. Plan 86 changes `connectHealth()` and the Apple Health page (progress while connecting), so this plan's app work starts from `main` after plan 86 merges.
- `HealthSyncCoordinator.connect()` already asks for the profile types (`HealthDataType.readTypes`), and `readProfile()` reads them, so filling shows no extra permission sheet.
- `BodyProfile.filling(from:)` keeps typed values. `UserProfile.update` is the only way to write the profile.
- `OnboardingSettings.tipGeneration` is above 0 only after Show Welcome and Tips Again, so it tells that request from a first launch without a new stored field.
- Data can't sync between TestFlight builds until plan 85 lands and the CloudKit schema is deployed to Production. Until then this shows the check, then the welcome.

## Architectural Approach

```mermaid
flowchart TD
  L[First launch, welcome not seen] --> B{iCloud build, not asked for again?}
  B -- no --> F[Full welcome]
  B -- yes --> D{User data in the store?}
  D -- yes --> S{Health available and not connected?}
  D -- no --> A{Account available, import not finished, under 60 s, Set Up Now not pressed?}
  A -- yes --> C[Checking iCloud for your data…]
  C -- anything changes --> D
  A -- no --> F
  S -- yes: iPhone, iPad --> H[Apple Health page only]
  S -- no: Mac --> N[No welcome; recorded as seen]
```

### Decision in HealthCore
**Objective**: One tested rule for what a launch shows.

`OnboardingRules` gains a function from facts to a result: full welcome, check iCloud, Apple Health only, or nothing. The facts are the settings, whether this build syncs, the account status (unknown, available, unavailable), whether the first import finished, whether user data exists, whether time ran out or Set Up Now was pressed, and Health's availability and connection. User data wins over every other fact except Show Welcome Again.

### User data in HealthStore
**Objective**: Know whether another device already set the app up.

A HealthStore helper says whether any `UserProfile`, `WeightGoal`, `CalorieGoal`, `WeightEntry` or `FoodEntry` exists, fetching at most one of each.

### Watching iCloud in the app
**Objective**: Gather the facts, only while a first launch needs them.

A small observable class in `HealthTracker/Onboarding` starts before the container is created, so no import event is missed. It listens for finished import events and for remote store changes, asks `CKContainer` for the account status, and runs the 60-second limit. It stops when the decision is final. A successful import that brought nothing gets a few seconds' grace, because events and saved records can arrive in either order. A failed import (offline) is not "no data": the time limit decides. UI tests replace it with a scripted source; they never touch iCloud.

### The sheet
**Objective**: Move from the check to the right page without a flash.

The check is the welcome sheet's first content, so the sheet stays put and its content changes to the full welcome or the Apple Health page, or it closes. With data already there at launch, no sheet opens on the Mac. The check can't be dismissed except by Set Up Now, so it can't be recorded as a finished welcome by accident; quitting during it checks again next time. Skipping records the welcome as seen and leaves tips on. The Apple Health page alone has no "Step 1 of 1" and no Skip Setup beside Not Now.

### Filling the profile
**Objective**: Get Health's birth date, sex and height into the synced profile.

After a successful `connect()` in the welcome, the app reads Health's profile and fills the empty fields through `UserProfile.update`, in one undoable edit named Update Profile, on both the full welcome and the Apple Health page alone. Denied or missing values are skipped silently. Settings keeps its Fill from Apple Health button, and connecting from Settings is unchanged.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **SwiftData may not post the Core Data import event as expected**, or its first import may finish before the records come.
    - **Mitigation**: data arriving is noticed through remote changes as well, and the time limit always ends the check. The real behaviour is a manual check on two devices.
- **Two devices write the profile.** A fill on an iPad before the iPhone's profile arrives makes a second record.
    - **Mitigation**: a profile created by a fill is dated 1970 (`UserProfile.fill`), so the one the user saved wins when it arrives. (Changed after review: data arriving doesn't mean the profile has, and the newest record used to win.)
</details>

<details>
<summary>Implementation Risks</summary>

- **Plans 85 and 86 edit nearby code** (`AppStore`, `HealthTrackerApp`; `WelcomeView`).
    - **Mitigation**: the packages' work goes first; the app work starts after plan 86 merges, and this branch merges `main` before CI.
- **It can't be tried end to end before the Production schema exists.**
    - **Mitigation**: scripted UI tests for each path, and steps in a `manual testing` issue.
</details>

## Success Criteria

### Primary Success Criteria
1. In an iCloud build, a first launch with synced data arriving shows the check and then the app on the Mac, or only the Apple Health page on iPhone and iPad.
2. With iCloud unavailable, no data, 60 seconds passed or Set Up Now pressed, the full welcome opens.
3. Data already in the store at launch opens no check.
4. Builds without iCloud, and Show Welcome and Tips Again, behave as before.
5. Connecting Apple Health in the welcome fills only the empty profile fields, and they show on the Profile page.
6. Screenshots of the check and the Apple Health page alone, in light and dark, on iPhone and (the check) on the Mac, are in the PR and meet Demo Readiness.

## Self Validation

1. `swift test` in `Packages/HealthCore` passes, with a case for each branch of the diagram.
2. `scripts/mac-vm/run.sh packages`, `build`, `ios --changed` and `macos --changed` pass; build once with `HEALTHTRACKER_CLOUDKIT=YES CODE_SIGNING_ALLOWED=NO` so the CloudKit path compiles.
3. UI tests drive: check then data; check then nothing, giving the full welcome; Set Up Now; and Connect Apple Health filling an empty height without replacing a saved one.
4. Look at the screenshots: the check, and the Apple Health page alone, light and dark. States: checking, arrived, none. Sample data: the existing seeds and a realistic Health profile.
5. Add the `ui-evidence` label once the code is final for iPad screenshots, re-run CI, and remove it after.
6. A `manual testing` issue lists the two-device check.

## Documentation

- `README.md`: Welcome and tips, "Kept on the device", Health permissions (the profile types are now also read when connecting in the welcome), and the two-device checklist.
- `docs/ui-text.md`: Welcome entry (the check, Set Up Now, the Apple Health page alone).
- `CLAUDE.md`: the profile write rule names `UserProfile.fill`.

## Resource Requirements

### Development Skills
SwiftUI, SwiftData with CloudKit mirroring, Swift Testing, XCUITest.

### Technical Infrastructure
Linux for HealthCore; the Mac VMs and CI for the rest. No new dependency: CloudKit and Core Data are Apple frameworks.

## Notes

Not in scope: syncing reminders or tips, a sync status in Settings, and filling the profile when connecting from Settings.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

```mermaid
graph TD
    001[Task 001: Launch rule and data check] --> 002[Task 002: iCloud check sheet]
    002 --> 003[Task 003: Fill profile on connect]
    002 --> 004[Task 004: Tests and docs]
    003 --> 004
```

### ✅ Phase 1: Rules
**Parallel Tasks:**
- ✔️ Task 001: Welcome launch rule and user data check

### ✅ Phase 2: iCloud Check
**Parallel Tasks:**
- ✔️ Task 002: Check iCloud before the welcome (depends on: 001; starts after plan 86 merges)

### ✅ Phase 3: Profile Fill
**Parallel Tasks:**
- ✔️ Task 003: Fill the profile when connecting Apple Health (depends on: 002)

### ✅ Phase 4: Verification
**Parallel Tasks:**
- ✔️ Task 004: UI tests, evidence and documentation (depends on: 002, 003)

### Post-phase Actions

### Execution Summary
- Total Phases: 4
- Total Tasks: 4

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-22

### Results

- An iCloud build's first launch shows "Syncing with iCloud…". When the user's data arrives, the Mac opens the app, and iPhone and iPad offer only Apple Health. Otherwise the full welcome opens.
- Connecting Apple Health in the welcome fills the profile's empty fields.
- Checks: 606 HealthCore tests on Linux; every package's tests, warning-free macOS and iPhone builds, and the UI tests of the changed files on both platforms, on the Mac VMs.

### Code Review

Failed: no certified review ran (`no-reviewer-candidate`). See Noteworthy Events.

### Noteworthy Events

- **Review gate.** Result: `kind` skipped, `action` continue. The reviewer session the gate starts had no permission to write its readiness file, and no other reviewer is installed. (The full JSON line isn't copied: it holds local account details.) A separate agent then reviewed the whole diff read-only. It doesn't replace the gate. The gate's base commit was moved to `main` after plan 86 merged, so plan 86's changes weren't in the review.
- **Findings acted on:** a profile filled from Apple Health could win over one the user saved on another device that hadn't arrived yet, and the next edit would delete theirs (`UserProfile.fill` now dates it 1970); the 60-second limit ran while the app was suspended; and an import's start handled after its end counted as still running.
- **Finding not acted on:** if data arrives in the moment before the sheet presents, tips may stay hidden until the next launch. It's low confidence, and the suggested change could show a tip under a closing sheet.
- The check's text changed after the user saw the screenshots.
- Built on plan 86's branch before it merged. Resolving the later merge by side alone would have dropped plan 85's schema launch argument; it's kept, before the iCloud check starts.

### Necessary follow-ups

- The device checks in #385: real iCloud and Apple Health are untested, and SwiftData doesn't document the notifications the check relies on.
