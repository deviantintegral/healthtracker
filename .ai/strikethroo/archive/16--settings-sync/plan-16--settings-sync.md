---
id: 16
summary: "Sync the body weight and energy unit preferences across the user's devices through iCloud key-value storage in iCloud builds, keeping UserDefaults as what the app's screens read"
created: 2026-12-04
---

# Plan: Settings Sync

## Original Work Order

> **#83 Make sure settings are synced**
>
> For example, the preference for energy and weight units.

## Plan Clarifications

The user authorized this plan to be written without questions (a batch of plans run by subagents). Every row says where its answer came from. The approval gate was skipped. **Update 2026-12-04:** the user has since answered every open question in conversation; those rows are now marked **User**.

| Question | Answer |
| --- | --- |
| Which settings exist, and which are synced already? | Auto-resolved. The app's own preferences are `PreferenceKey.bodyWeightUnit` and `PreferenceKey.energyUnit` (`HealthTracker/Shared/Units.swift`), read through `@AppStorage` in about 20 views and through `BodyWeightUnit.current` and `EnergyUnit.current` (Siri). The calorie goal is a SwiftData `CalorieGoal`, so it already syncs with the store. Other `UserDefaults` keys are internal (`SpotlightIndexer.versionKey`) or test-only (`UITestSeed`'s appearance key). |
| Which settings does this plan sync? | **User** (2026-12-04): chose the recommended default: the two unit preferences only. Apple Health connection and permissions are per device by nature. Plan 12's reminders are device-local by the user's decision (PR #67). |
| How are they synced? | **User** (2026-12-04): chose the recommended default: iCloud key-value storage (`NSUbiquitousKeyValueStore`), Apple's store for small preferences. The alternative, a settings model in the SwiftData store, needs a schema version, an additive CloudKit schema change and a rule for merging two devices' singleton rows. That's more than two strings warrant. Plan 3 kept units out of SwiftData for the same reason. |
| Do free (non-iCloud) builds sync settings? | Auto-resolved: no. iCloud key-value storage needs an iCloud entitlement, which needs a paid account, like CloudKit (`Config/HealthTracker.xcconfig`, README "Turning on iCloud sync"). Settings sync is on exactly when `HEALTHTRACKER_CLOUDKIT` is on: the key-value entitlement is added to the four CloudKit entitlements files. Free builds keep today's per-device behaviour. |
| What wins when two devices differ? | Assumption: the most recent explicit change, which is iCloud key-value storage's own last-writer-wins behaviour. |
| What happens on first launch on a new device, or the first iCloud build on an existing one? | Assumption: a value already in iCloud wins and is copied to this device. If iCloud has none and this device has an explicit choice, the device's choice is uploaded. If neither has one, the device keeps its locale default and nothing is uploaded, so a US iPhone and an Australian iPad each keep their own default until the user picks a unit. |
| Do the app's views change? | Auto-resolved: no. `UserDefaults` stays what every view reads. A small mirror copies changes between `UserDefaults` and iCloud key-value storage, and `@AppStorage` updates the views when an iCloud change lands. |
| Do UI tests touch iCloud? | Assumption: no. Under `-ui-testing` the mirror doesn't start, as the store is already in-memory. CI builds have `HEALTHTRACKER_CLOUDKIT = NO` anyway. |
| Are units added to backups? | Assumption: no. The issue is about sync, and the backup format says units stay out (README, `DataSettingsSection`'s footer). Out of scope. |
| How does the mirror notice a local change? (refinement) | Assumption: `UserDefaults.didChangeNotification`, comparing the two keys with the values it last saw. That catches every writer (`@AppStorage` in any window) without changing the views. |
| Does the plan need screenshots? (refinement) | Auto-resolved from POST_PLAN's UI Evidence rule: no. No screen, text or control changes. A synced unit shows through the existing screens, which plan 3's tests already capture in kJ and lb. |
| Is backwards compatibility needed? | Auto-resolved: nothing to migrate. Keys and values stay the same strings in `UserDefaults`. There's no SwiftData schema, CloudKit schema or backup format change. |

## Executive Summary

The user picks body weight (kg or lb) and energy (kcal or kJ) units in Settings. Today those choices are stored on each device, so switching to pounds on the iPhone leaves the Mac in kilograms. This plan syncs the two unit preferences across the user's devices.

They're synced through iCloud key-value storage (`NSUbiquitousKeyValueStore`), Apple's mechanism for small preferences, in builds with iCloud on. The app's screens keep reading `UserDefaults` through `@AppStorage`. A small mirror in the app copies a local change up to iCloud and an iCloud change down to `UserDefaults`, and the views update on their own. Nothing in SwiftData, the CloudKit schema or the backup format changes. Builds without a paid account have no iCloud, so they behave as they do now.

The rules for which value wins at startup and on a change are a pure function in HealthCore, tested on Linux. The mirror takes its stores as protocols, so app unit tests cover it with in-memory fakes. Real iCloud propagation between two devices can only be checked by hand with a paid account. The README's two-device checklist gets a step for it.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Unit preferences live only in each device's `UserDefaults`. | In iCloud builds they're also in iCloud key-value storage, and a change on one device reaches the others. | #83: the same units on every device. |
| A new device starts from its locale default. | A new device takes the units already chosen in iCloud. | Same choice everywhere without setting it twice. |
| `PreferenceKey` says units are "not synced". README says "per-device preferences … not synced". | The comment, the `UnitsSettingsSection` doc comment and README say they sync through iCloud when iCloud sync is on. | Docs match behaviour. |
| CloudKit entitlements declare CloudKit only. | They also declare `com.apple.developer.ubiquity-kvstore-identifier`. | Key-value storage needs it. |

### Background

- `PreferenceKey` (`HealthTracker/Shared/Units.swift`) holds the two keys and `resetForUITesting()`. `BodyWeightUnit` is app-side; `EnergyUnit` is a HealthCore type with app extensions. Both are stored by raw value (`"kg"`, `"lb"`, `"kcal"`, `"kJ"`).
- Plan 3 (`.ai/strikethroo/archive/03--data-model-basic-logging-ui`) chose per-device storage as an assumption: "Revisit if mismatched units across devices become annoying." This issue is that revisit.
- `HEALTHTRACKER_CLOUDKIT` picks the CloudKit entitlements files (`HealthTracker-CloudKit-iOS`, `-CloudKit-macOS`, `-CloudKit-PCC-iOS`, `-CloudKit-PCC-macOS`) and the compilation condition. `AppStore.isCloudKitBuild` reports it at run time. CI builds with it off.
- `NSUbiquitousKeyValueStore` posts `didChangeExternallyNotification` with the changed keys and a reason (server change, initial sync, quota, account change). It's last-writer-wins per key.
- Siri reads units through `SiriSetup.spokenUnits`, which reads `UserDefaults`, so it follows synced values with no change. The Spotlight index isn't rebuilt when units change locally today. That stays out of scope.

## Architectural Approach

```mermaid
flowchart LR
    V[Settings pickers<br/>@AppStorage] -->|write| U[UserDefaults]
    U -->|observed change| M[PreferenceMirror<br/>app]
    M -->|upload| K[iCloud key-value store]
    K -->|didChangeExternally| M
    M -->|download| U
    U -->|@AppStorage refresh| S[Every screen and Siri]
    R[PreferenceSyncRule<br/>HealthCore, pure] -.decides.-> M
```

### Merge Rules in HealthCore

**Objective**: Keep "which value wins" deterministic and testable on Linux.

A pure `PreferenceSyncRule` takes, for one key, the local explicit value (or none), the iCloud value (or none) and the event: startup, local change or iCloud change. It returns what to write where: set local, set iCloud, or nothing.

- Startup: iCloud value present → set local. Otherwise local value present → set iCloud. Neither → nothing.
- Local change → set iCloud. A local removal (only `resetForUITesting` removes keys) → nothing.
- iCloud change → set local, unless it's equal. An iCloud value that isn't a known raw value is ignored. That guards against a newer app version's units on an older one.

Tests cover each case, including equal values (no write, so no echo loop) and unknown raw values. The rule takes the set of valid raw values per key, so HealthCore needn't know `BodyWeightUnit`.

### Preference Mirror in the App

**Objective**: Connect `UserDefaults` and iCloud key-value storage without touching the views.

- `PreferenceMirror` (in `HealthTracker/Shared/`, beside `Units.swift`) works on the keys in `PreferenceKey`. It talks to two small protocols: the local defaults, and the cloud store (`NSUbiquitousKeyValueStore` in the app, an in-memory fake in tests). Both compile in every build, so CI type-checks them.
- On start it applies the startup rule and calls `synchronize()`. It observes `UserDefaults.didChangeNotification` for local changes, reading the two keys and acting only on ones that differ from what it last saw, and `didChangeExternallyNotification` for iCloud changes, applying the rule each time. Writes it makes itself don't trigger another upload. The rule's equal-value case covers that.
- `HealthTrackerApp.init` starts it only when `AppStore.isCloudKitBuild` and not under `-ui-testing`.
- The four CloudKit entitlements files gain `com.apple.developer.ubiquity-kvstore-identifier` set to `$(TeamIdentifierPrefix)$(CFBundleIdentifier)`, so iOS and macOS share one store. The free-build entitlements files don't change.
- Doc comments on `PreferenceKey` and `UnitsSettingsSection` change from "per device" to "synced through iCloud when iCloud sync is on". No visible UI text changes.

### Tests

**Objective**: Cover what CI can run, and say what it can't.

- HealthCore (Linux): `PreferenceSyncRule` tests as above.
- App unit tests (`HealthTrackerTests`, macOS and iOS Simulator in CI): the mirror with an isolated `UserDefaults` suite and a fake cloud store. Startup with a cloud value updates the defaults. A defaults change reaches the fake. A fake external change reaches the defaults. Equal values cause no writes.
- Real two-device propagation needs a paid account and two devices: README checklist step, unverified in CI.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Echo loops**: a downloaded value written to `UserDefaults` looks like a local change and is uploaded again.
    - **Mitigation**: the rule writes nothing when the values are equal. A unit test checks a download causes no upload.
- **Startup race on a new device**: iCloud's first sync can arrive after launch, so the locale default shows briefly, then switches.
    - **Mitigation**: accepted. The locale default isn't uploaded (startup rule), so it can't overwrite the iCloud value. The initial-sync notification then sets the right unit.
- **Account changes**: signing out of iCloud or switching accounts posts an account-change notification.
    - **Mitigation**: the local value stays as is. A new account's value applies like any iCloud change.
- **The entitlement path isn't built in CI** (`HEALTHTRACKER_CLOUDKIT = NO`).
    - **Mitigation**: the mirror and its `NSUbiquitousKeyValueStore` adapter compile in every build. Only the start call depends on the flag. The entitlements change is a plist edit checked with `plutil -lint`.

</details>

<details>
<summary>Implementation Risks</summary>

- **App code can't be built in the Linux VM.**
    - **Mitigation**: HealthCore rules run on Linux. The mirror and its tests run on a UTM Mac VM and in CI. The PR says what's unverified.
- **Overlap with plan 12 (reminders)**: if it lands first, its `UserDefaults` keys must not join the mirror.
    - **Mitigation**: the mirror syncs only the keys it's given (the two unit keys), not every `PreferenceKey`.

</details>

## Success Criteria

### Primary Success Criteria

1. In an iCloud build, changing a unit on one device changes it on the user's other devices. The README checklist step describes this, and it's **unverified** until the user runs it.
2. On a device with no iCloud value and an explicit local choice, the choice is uploaded. On a new device, an iCloud value replaces the locale default.
3. Free builds behave as they do now, and UI tests never touch iCloud.
4. `PreferenceSyncRule` tests pass on Linux. Mirror tests pass in CI's app unit test jobs.
5. No visible UI change, so no screenshots (PR says "Screenshots: None").
6. No change to the SwiftData schema, the migration plan, CloudKit models or the backup format. No new package dependency.

## Self Validation

1. Run `swift test` in `Packages/HealthCore` on Linux. Confirm the `PreferenceSyncRule` tests pass with the rest.
2. Run `plutil -lint` on the four CloudKit entitlements files (on a UTM Mac VM, or `python3 -c "import plistlib,sys; plistlib.load(open(sys.argv[1],'rb'))"` on Linux). Grep them for `ubiquity-kvstore-identifier`. Confirm the free-build entitlements files don't have it.
3. On a UTM Mac VM, run `xcodegen generate` and the macOS `xcodebuild test` command from CLAUDE.md. Confirm the mirror tests pass.
4. Run `git diff --stat origin/main`. Confirm no file under `Packages/HealthStore/`, no backup code and no `project.yml` dependency changed.
5. Push and wait for CI. Confirm every job passes.
6. In the PR body, mark real iCloud propagation between two devices as unverified and point to the new README checklist step.

## Documentation

- README: change the "Display units are per-device preferences … not synced" paragraph. In iCloud builds, units sync through iCloud key-value storage. Free builds keep them per device.
- README "Turning on iCloud sync": the CloudKit entitlements files also declare iCloud key-value storage.
- README "Two-device sync checklist": add a step. Change Energy to kJ on device A, and device B shows kJ after it comes to the foreground.
- CLAUDE.md: no change.

## Resource Requirements

### Development Skills

- `NSUbiquitousKeyValueStore` and its change notifications; `UserDefaults` observation; `@AppStorage`.
- Entitlements for iCloud key-value storage on iOS and macOS.

### Technical Infrastructure

- Existing CI. A UTM Mac VM for local app tests. A paid Apple Developer account and two devices for the manual check, which isn't available today.

## Notes

### Ordering With Other Plans

Suggested overall order: plan 28 first; then plans 15, 16, 17, 18, 20, 21, 22, 23, 26 and 27 in any order; then plan 19 (after 20), 25 (after 26), 29 (after 21 and 22), 30 and 31 (after 21); plan 24 last. Separately, plan 15 (at least its #46 part) must land before CloudKit sync is turned on.

- **Lands after:**
  - plan 28 (build warnings CI gate), recommended. Once plan 28's CI gate is in, every later PR must build without warnings.
- **Lands before:** nothing.
- **No required order (whichever lands second rebases):**
  - plan 27 (watchOS app): The watch snapshot carries the unit settings that plan 16 syncs.
  - plan 24 (UI text review): New settings text: reviewed by plan 24 if it lands first, otherwise it follows `docs/ui-text.md`.
- **Plan 12 (logging reminders, PR #67, in progress):** no required order; its reminder `UserDefaults` keys must not join the synced settings.

### Overlap With Other Plans

- **Plan 12 (logging reminders, PR #67)**: its reminder settings are device-local by the user's decision. This plan doesn't sync them, and the mirror is limited to the two unit keys.
- **Plan 15 (health sync fixes, #45–#47)**: no code overlap. Plan 15 bumps the schema to `SchemaV8`, and this plan doesn't touch the schema, so there's no conflict. If the user picks the SwiftData alternative for this plan, it needs the schema version after plan 15's.
- **Plan 26 (fresh-start reset, #93)**: if a fresh start resets settings, it should reset the units in `UserDefaults` only. Clearing them in iCloud would reset every device. Plan 26 should decide that.
- **Plan 24 (UI text review, #82)**: no overlap. This plan changes no visible text.

### Decision Log

- iCloud key-value storage over a SwiftData settings model: no schema or CloudKit change, no singleton merge, and it's Apple's store for this.
- `UserDefaults` stays the source the views read, so about 20 `@AppStorage` sites don't change.
- Locale defaults are never uploaded, so one device's region can't override another's explicit choice.

### Change Log

- 2026-12-04: Created and refined without the user (autonomous batch). The approval gate was skipped. Open questions are marked "Open — needs user" in Plan Clarifications, and the plan follows each recommended default.
- 2026-12-04: Refined (autonomous). Settled how the mirror notices local changes and recorded why no screenshots are needed.
- 2026-12-04: The user answered every "Open — needs user" row, choosing the recommended default each time; those rows are now marked **User**. The plan's scope is unchanged.
- 2026-12-04: Added an "Ordering With Other Plans" section listing which plans this one lands before and after, from one dependency graph shared by plans 15 to 31.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

```mermaid
graph TD
    001[Task 001: PreferenceSyncRule in HealthCore] --> 002[Task 002: PreferenceMirror, adapter and entitlements]
    003[Task 003: README settings sync]
```

### ✅ Phase 1: Rules and Docs
**Parallel Tasks:**
- ✔️ Task 001: PreferenceSyncRule in HealthCore, with Linux tests
- ✔️ Task 003: README: settings sync

### ✅ Phase 2: App Mirror
**Parallel Tasks:**
- ✔️ Task 002: PreferenceMirror, iCloud key-value adapter and entitlements (depends on: 001)

### Post-phase Actions

### Execution Summary
- Total Phases: 2
- Total Tasks: 3

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-04

### Results
- HealthCore `PreferenceSyncRule` decides, per key, whether a unit moves from iCloud to the device or the other way on startup, a local change or an iCloud change. Equal values write nothing (no echo); unknown raw values and locale defaults never move. 11 Linux tests; `swift test` passes all 193.
- `PreferenceMirror` (`HealthTracker/Shared/`) mirrors only `bodyWeightUnit` and `energyUnit` between `UserDefaults` and `NSUbiquitousKeyValueStore` through two small protocols, so tests use an isolated defaults suite and a fake cloud store. It compiles in every build; `HealthTrackerApp.init` starts it only when `AppStore.isCloudKitBuild` and not under `-ui-testing`. Reminder settings are never mirrored.
- The four CloudKit entitlements files declare `com.apple.developer.ubiquity-kvstore-identifier`; the default entitlements files don't change.
- README covers synced units, the key-value entitlement and a two-device checklist step (12).
- `PreferenceMirrorTests` passed on the UTM Mac VMs: 8 tests on macOS after the review fixes, 6 on iOS before them.

### Noteworthy Events
- Code review gate JSON line (verbatim): `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code needs your approval before a shell command writes files in this workspace, and that approval wasn't given, so nothing was written.\n\nThis is the command I tried:\n\n```bash\nprintf 'strikethroo-readiness:cb181b3c-129b-4886-965b-0503dc8f3377\\n' > strikethroo-readiness.txt\n```\n\nTo go ahead, approve it when Claude Code prompts you, or allow shell writes in this directory, and I'll run it again and check the file's bytes. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code needs your approval before a shell command writes files in this workspace, and that approval wasn't given, so nothing was written. This is the command I tried: ```bash printf 'strikethroo-readiness:cb181b3c-129b-4886-965b-0503dc8f3377\\n' > strikethroo-readiness.txt ``` To go ahead, approve it when Claude Code prompts you, or allow shell writes in this directory, and I'll run it again and check the file's bytes. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}`
- Independent review (a general-purpose subagent on `git diff origin/main...HEAD`) found no blocking bugs or CLAUDE.md violations.
  - Acted on: iCloud's initial sync and account changes were treated as ordinary iCloud changes, so an upload made before the first download (which iCloud discards) or a new account never got this device's choice. The mirror now applies the startup rule to every key on `NSUbiquitousKeyValueStoreInitialSyncChange` and `NSUbiquitousKeyValueStoreAccountChange`, with two new tests.
  - Acted on: tests left `UserDefaults` suites behind. The suite is now a class that removes its domain in `deinit`.
  - Acted on: the static and instance `start()` were easy to confuse; the static one is now `startShared()`.
- Tasks were small, so the orchestrator executed them directly rather than through sub-agents.
- The coordinator paused execution until the user answered the plan's open questions. They chose the recommended defaults, so the work was unchanged after merging origin/main.

### Necessary follow-ups
- Real two-device iCloud propagation needs a paid account: README "Two-device sync checklist" step 12.
