---
id: 25
summary: "Add a Debug-only developer option that replaces the app's data with the generated seven-month sample data the Trends UI tests already use, after turning off Apple Health sync on this device"
created: 2026-12-04
---

# Plan: Generated Demo Data

## Original Work Order

> **#91 Add a developer option to fill the database with generated data for demos and testing**
>
> We likely already have this in our automated tests.
>
> This should probably turn off Apple Health syncing first?

(The issue has no comments.)

## Plan Clarifications

The plan was first written while the user wasn't available, with autonomous operation authorized. The user answered its four open questions on 2026-12-04, choosing the recommended default each time; those rows start with "User:". Each other row says where its answer came from.

| Question | Answer |
| --- | --- |
| Do generators already exist? | Auto-resolved: yes, two, both in the app target and reachable only under `-ui-testing` (an in-memory store). `SampleData` (`HealthTracker/Backup/SampleData.swift`, `-seed-sample-data`) makes three weeks with 10 foods. `TrendsSampleData` (`HealthTracker/App/UITestSeed+Trends.swift`, `-seed-trends`, `private`) makes about seven months: 16 foods, three or four meals a day, weigh-ins drifting from 84 to 79 kg, a goal lowered from 2,000 to 1,800 kcal, Active Energy and a few unlogged days, from a fixed seed so it's the same every run. `UITestSeed`'s scenario seeds (quick logging, duplicates, empty meals, recipes) are small, made for one test each. |
| Which data does the developer option generate? | Assumption: the seven-month `TrendsSampleData` set, relative to today. Rationale: it is the only set that fills every screen, Trends included, and it is already reviewed for realistic screenshots. The three-week `SampleData` stays for the tests that use it. Recipes and favourites aren't generated (YAGNI); the user can ask for them later. |
| Who sees the option, and where? | User: as recommended, Debug builds only (`#if DEBUG`), in a "Developer" section at the end of Settings (iOS) and of the Mac's Data tab, with one row, "Sample Data", and a "Fill…" button. Note that the user's own phone runs Debug builds (Xcode, Personal Team), so the option is there too, behind a confirmation. CI's UI tests also build Debug, so they can test it. No menu item, since it's a developer tool. |
| Does it add to the data or replace it? | User: as recommended, replace. It runs plan 26's Fresh Start first (a safety copy, then an empty store), keeping Apple Health untouched, and then generates. Adding to real data would mix fake meals into real days and Trends, and couldn't be undone cleanly. |
| Should it turn off Apple Health syncing first? (the issue's question) | User: as recommended, yes, on iPhone and iPad, before anything else. Otherwise the generated meals and weights would be written to Health as real nutrition and weight samples. The coordinator gets a small "turn off" that saves `HealthSyncState.isConnected = false`, the same flag `connect()` sets. Settings > Apple Health then shows Connect Apple Health. The confirmation says to Restore Previous Data before reconnecting. The Mac has no Health store, so it skips this step. |
| What about iCloud (CloudKit builds)? | User: as recommended, don't offer the option in `HEALTHTRACKER_CLOUDKIT` builds. Generated data would mirror to every device on the account, and an iPhone connected to Health would write it to Health, which turning off sync on this device can't stop. CloudKit is off in every current build (`Config/HealthTracker.xcconfig`), so nothing is lost today. |
| How does the user get their real data back? | Auto-resolved from plan 26 and `BackupService`: Fresh Start saved a safety copy before generating. To go back, run Fresh Start, then Restore Previous Data and choose the copy from before the sample data (`RestoreSheet` lists every safety copy, newest first; five are kept). The Fresh Start step matters: a restore keeps Active Energy days already on the device (`BackupRestorer.addMissingActivity`), so restoring straight over the sample data would keep its generated Active Energy. Then reconnect Apple Health. A one-tap "Remove Sample Data" was considered and left out (YAGNI); it is an open follow-up. |
| Where does the generator live? | Assumption: it stays in the app target, moved out of `UITestSeed+Trends.swift` into `HealthTracker/Backup/` next to `SampleData`, no longer `private`. The `-seed-trends` UI-test seed and the developer option both call it. It can't go in HealthCore: it builds SwiftData models (`Food`, `Meal`, `WeightEntry`, `CalorieGoal`, `DailyActivityStore`) from HealthStore. |
| Is backwards compatibility needed? | Auto-resolved: no. No SwiftData schema, migration, backup format or Health sync change. The generated data is ordinary records. |
| Where do safety copies go in UI tests? (refinement) | Auto-resolved: through `BackupFiles.safetyBackups`, which uses a scratch folder under `-ui-testing -ui-test-backups YES` and `SafetyBackupStore.standard` otherwise. The developer option uses the same store as plan 26's Fresh Start, and its UI test passes `-ui-test-backups YES`, as `BackupUITests` does, so tests never write to the real safety folder. |
| Do HealthKit observer updates still sync after turning off? (refinement) | Auto-resolved: no. Observer callbacks, `sceneDidBecomeActive` and the after-save sync all go through `syncNow()`, which returns early while `isConnected` is false (`HealthSyncCoordinator.swift`). Background delivery stays registered until the next launch, when `start()` skips it. |
| Depends on plan 26? | Auto-resolved: yes. Plan 26 (#93, Fresh Start) provides the HealthStore function that writes a safety copy and empties the store, Active Energy included. Implement plan 26 first. |
| Which Fresh Start mode does it use? | User (via plan 26): keep Health. It calls plan 26's Fresh Start with Health samples kept (`removingHealthSamples: false`), so no `PendingHealthDeletion` tombstone is written for the real weights and food entries it removes. The user's real Health data is untouched, and nothing waits to delete it when sync is turned back on. |

## Executive Summary

Demos, screenshots and manual testing need an app full of realistic data, and the UI tests already make it: `-seed-trends` fills an in-memory store with about seven months of meals, weigh-ins, goals and Active Energy. That generator can't reach a real store. This plan adds a Debug-only developer option, Settings > Developer > Sample Data, that fills the real store with that same data.

Filling is replacing. It first turns off Apple Health sync on this device, so no fake meal or weight reaches Health. Then it runs plan 26's Fresh Start with Apple Health kept, which saves a safety copy and empties the store without queuing any Health deletion, so no real Health sample is deleted. Then it generates the data relative to today. Restore Previous Data brings the real data back.

The option is left out of CloudKit builds, where generated data would spread to other devices and to Health through another iPhone. The work is: move the generator, add a "turn off" to `HealthSyncCoordinator`, add one Debug-only Settings row with a confirmation, and add a UI test with screenshots.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Realistic data exists only in UI tests' in-memory stores | A Debug build can fill its real store with it | Demos and manual testing (#91) |
| `TrendsSampleData` is `private` to `UITestSeed+Trends.swift` | It's a shared generator used by the UI-test seed and the developer option | One generator, not two |
| Apple Health sync can't be turned off in the app | The developer option turns it off on this device before generating | Keep fake data out of Health (the issue's question) |
| Settings has no developer section | Debug, non-CloudKit builds show Settings > Developer | Keep the option out of builds where it does harm |

### Background

- `HealthTrackerApp.init` runs the UI-test seeds only under `AppStore.uiTestingArgument`, which also picks `.inMemory`, so no seed can touch real data today. This plan keeps that for the seeds and adds the developer option as a separate, confirmed path.
- `TrendsSampleData.seed(into:)` inserts foods, calls `CalorieGoal.set` and `DailyActivityStore.upsert`, inserts meals and entries, and leaves saving to the caller. It assumes an empty store.
- `HealthSyncCoordinator` (iOS) keeps the connection in device-local `HealthSyncState.isConnected` (`saveConnected`). `syncNow`, `sceneDidBecomeActive` and the after-save sync all do nothing while `isConnected` is false, and `start()` doesn't start background updates then.
- Plan 26 adds a `BackupService` Fresh Start function that writes a safety copy and then empties the store (user records, goals and Active Energy) in one save. The caller chooses whether to leave tombstones for app-written Health samples; this plan never does.

## Architectural Approach

```mermaid
flowchart TD
    S[Settings > Developer<br/>Sample Data: Fill…<br/>DEBUG, not CloudKit] --> C[Confirmation alert]
    C -->|Fill with Sample Data| H[iOS: turn off Health sync<br/>on this device]
    H --> F[Plan 26 Fresh Start, Health kept:<br/>safety copy, empty store, no tombstones]
    F --> G[Generator: seven months<br/>relative to today, one save]
    G --> D[Done message:<br/>how to go back]
    T[UI tests: -seed-trends] --> G2[Same generator,<br/>in-memory store]
```

### Shared generator

**Objective**: one generator for the UI tests and the developer option.

Move `TrendsSampleData` and its `SampleFood` and `SeededRandom` helpers out of `UITestSeed+Trends.swift` into a file in `HealthTracker/Backup/`. Give it a name that reads well outside tests (for example `DemoData`), keep its fixed seed and output unchanged so the Trends screenshots don't move, and make its seed function callable from the app. `UITestSeed.seedTrendsIfRequested` keeps its `-ui-testing` guard and calls it. `SampleData` (three weeks) is untouched.

### Turning off Health sync

**Objective**: make sure nothing generated reaches Health, and no real sample is deleted.

Add a method to `HealthSyncCoordinator` that waits for any running pass, saves `isConnected = false` and sets the published flag, so Settings > Apple Health shows Connect Apple Health. It doesn't revoke HealthKit permission (apps can't) or delete anything. Tombstones from the user's earlier deletes stay queued while it is off; Fresh Start adds none. Reconnecting is the existing Connect Apple Health button. A unit test in `HealthTrackerTests` (`HealthSyncCoordinatorTests`, with the fake gateway) checks that after turning off, a save doesn't start a pass.

### Developer option

**Objective**: one confirmed action, in builds where it is safe.

A `DeveloperSettingsSection`, compiled only when `DEBUG` is set and `HEALTHTRACKER_CLOUDKIT` isn't, shown last in Settings on iOS and at the end of the Mac's Data tab. One row: "Sample Data", detail "Replace all data with seven months of generated meals, weights and Active Energy.", button "Fill…" (identifier `developer-fill-sample-data`).

The button shows a destructive confirmation alert: it replaces all data; a safety copy is saved first; on iOS, Apple Health sync is turned off on this device so sample data stays out of Health; to go back, run Fresh Start, then Restore Previous Data with the copy from before, and then reconnect Apple Health. Confirming runs, in order: turn off Health sync (iOS), plan 26's Fresh Start with Health kept, then the generator in a fresh context and one save. A failed safety copy stops everything before any data changes (Health sync is turned off first either way, which is harmless). Afterwards it posts `.healthTrackerDataRestored` (clears undo stacks, refreshes Previous Data) and shows a done message with the same way back.

### UI test and evidence

**Objective**: prove it works and show it.

A UI test on iOS and macOS launches with `-ui-testing -seed-sample-data YES -ui-test-backups YES` (an in-memory store with three weeks of data, and a scratch safety-copy folder), opens Settings, fills sample data, confirms, and checks that the three-week foods are gone, Today shows today's meals, Trends draws its charts, and Settings > Data's Previous Data is enabled. On iOS it launches with `-fake-health` connected and checks Settings > Apple Health shows Connect Apple Health afterwards. Screenshots: the Developer row and the confirmation, on iOS and macOS, light and dark.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Real data replaced on the user's own phone**: Debug builds are what the user installs.
    - **Mitigation**: a destructive confirmation, a safety copy taken first (via plan 26), and a done message that says how to go back.
- **Reconnecting Health while sample data is loaded** writes fake samples to Health. Real samples are safe: Fresh Start left no tombstones for them.
    - **Mitigation**: the confirmation and done message say to restore first. On the way back, Fresh Start runs with Health disconnected, so it keeps Health; the restored real entries keep their sync identifiers and this device's written versions, so the next pass after reconnecting rewrites nothing (plan 26 tests this). If the user did reconnect early, they can turn on Fresh Start's "Also remove from Apple Health" on the way back, which removes only the fake samples, since only sample data is in the store then. Recorded as unverified on a device.
- **Generated Active Energy surviving a restore**: a restore keeps Active Energy days already on the device.
    - **Mitigation**: the way back runs Fresh Start first, which removes Active Energy (plan 26).
- **Screenshot drift**: moving the generator could change the Trends screenshots.
    - **Mitigation**: keep the seed, order of random draws and output unchanged; compare the CI Trends screenshots before and after.

</details>

<details>
<summary>Implementation Risks</summary>

- **Plan 26 not merged yet**: this plan needs its Fresh Start function.
    - **Mitigation**: implement plan 26 first; this plan's blueprint starts from its merged code.
- **Overlap with plan 15** (health sync fixes, #45–#47) in `HealthSyncCoordinator` and the engine.
    - **Mitigation**: the turn-off method is small and separate from reconciliation; whichever merges second rebases.

</details>

## Success Criteria

### Primary Success Criteria

1. In a Debug, non-CloudKit build, Settings shows Developer > Sample Data on iOS and macOS; Release and CloudKit builds don't compile it in.
2. Confirming replaces all data with the seven-month set relative to today; a safety copy of the previous data exists.
3. On iOS, Health sync is off afterwards and no Health write or delete happens; the fake-gateway test shows no pass after a save.
4. The `-seed-trends` UI tests still pass with unchanged screenshots.
5. HealthCore `swift test` passes; app unit and UI tests pass on iOS and macOS in CI.
6. Screenshots of the Developer row and the confirmation, iOS and macOS, light and dark, are in the PR and meet Demo Readiness.

## Self Validation

1. Run `cd Packages/HealthCore && swift test` on Linux; it passes (no HealthCore change expected).
2. Push and wait for CI. Confirm the new UI test and `HealthSyncCoordinatorTests` ran and passed on iOS and macOS, and that `TrendsTests` still passed.
3. Download `ui-media` (`gh run download <run-id> -n ui-media`). Open the new screenshots with Read: the row and alert copy are finished, and Today and Trends after filling show realistic meals and charts. Compare a Trends screenshot with one from `main` to confirm the data didn't change.
4. Confirm the option is gated: check that `DeveloperSettingsSection` and every call to it sit inside `#if DEBUG && !HEALTHTRACKER_CLOUDKIT`. If a Mac VM is free (`scripts/mac-vm/run.sh`), also build the app with `-configuration Release` and confirm the build succeeds and Settings has no Developer section; otherwise record the Release check as unverified in the PR.
5. Embed the screenshots in the PR per POST_EXECUTION and confirm each attachment URL returns HTTP 200.
6. State in the PR that real HealthKit behaviour (turning off and reconnecting) is **unverified** on a device.

## Documentation

- README: a short "Sample data for demos" note (under "Backup and export" or "Where things run"): Debug, non-CloudKit builds only; what it generates; that it turns off Health sync; and the way back (Fresh Start, Restore Previous Data, reconnect Health).
- `docs/backup-format.md` and CLAUDE.md: no change.

## Resource Requirements

### Development Skills

SwiftUI, SwiftData, the app's HealthKit coordinator, XCUITest.

### Technical Infrastructure

GitHub Actions macOS and iOS Simulator jobs; optionally the UTM Mac VMs. No new dependencies.

## Integration Strategy

The developer option is a thin sequence over existing pieces: the coordinator's connection flag, plan 26's Fresh Start, and the UI tests' generator. It posts the same notification as a restore, so Settings, undo and Spotlight update the usual way.

## Notes

### Ordering With Other Plans

Suggested overall order: plan 28 first; then plans 15, 16, 17, 18, 20, 21, 22, 23, 26 and 27 in any order; then plan 19 (after 20), 25 (after 26), 29 (after 21 and 22), 30 and 31 (after 21); plan 24 last. Separately, plan 15 (at least its #46 part) must land before CloudKit sync is turned on.

- **Lands after:**
  - plan 26 (Fresh Start reset), required. Sample data runs plan 26's Fresh Start, in keep-Health mode.
  - plan 28 (build warnings CI gate), recommended. Once plan 28's CI gate is in, every later PR must build without warnings.
- **Lands before:** nothing.
- **No required order (whichever lands second rebases):**
  - plan 24 (UI text review): New developer option text: reviewed by plan 24 if it lands first, otherwise it follows `docs/ui-text.md`.

- **Depends on plan 26** (Fresh Start, #93): implement it first.
- **Plan 15** (#45–#47) touches Health sync; keep the turn-off method separate from it.
- **Plan 12** (logging reminders, open PR #67) re-plans reminders on data changes. Generated meals for today mean today's reminders are skipped while sample data is loaded, which is expected.
- **Plan 27** (watchOS, #94): out of scope; the Watch would see sample data only through CloudKit, which this option excludes.
- Follow-up candidates, not in scope: a one-tap "Remove Sample Data" that restores the pre-fill copy; recipes and favourites in the generated set; a Disconnect button in Settings > Apple Health.

### Change Log

- 2026-12-04: Created by `/st-create-plan` and refined by `/st-refine-plan` in an autonomous subagent run. The user was not available; the approval gate was skipped. Open questions are marked "Open — needs user" with the default the plan follows.
- 2026-12-04 (refinement): Routed safety copies through `BackupFiles.safetyBackups` and gave the UI test `-ui-test-backups YES` and a starting data set to replace; confirmed from the coordinator that observer updates don't sync once turned off; made the Release-build check concrete and allowed it to be recorded as unverified when no Mac is free.
- 2026-12-04 (user answers): Recorded the user's answers to the four open questions, each the recommended default (Debug only; replace via Fresh Start with a safety copy first; turn off Health sync first on iPhone and iPad; not in CloudKit builds). Plan 26 now leaves Apple Health untouched unless the user opts in; this plan calls Fresh Start with Health kept, so it no longer queues tombstones for real samples. Updated the summary, background, diagram, flow and reconnect risk to match.
- 2026-12-04: Added an "Ordering With Other Plans" section listing which plans this one lands before and after, from one dependency graph shared by plans 15 to 31.

## Task Dependencies

```mermaid
graph TD
    001[Task 001: Shared demo data generator] --> 003[Task 003: Developer settings section]
    002[Task 002: Turn off Health sync] --> 003
    003 --> 004[Task 004: UI test and screenshots]
```

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### ✅ Phase 1: Building blocks
**Parallel Tasks:**
- ✔️ Task 001: Shared demo data generator
- ✔️ Task 002: Turn off Health sync on this device

### ✅ Phase 2: Developer option
**Parallel Tasks:**
- ✔️ Task 003: Developer settings section (depends on: 001, 002)

### ✅ Phase 3: Evidence
**Parallel Tasks:**
- ✔️ Task 004: UI test and screenshots (depends on: 003)

### Post-phase Actions

### Execution Summary
- Total Phases: 3
- Total Tasks: 4

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-05

### Results
- `TrendsSampleData` moved, unchanged, to `HealthTracker/Backup/DemoData.swift` as `DemoData` (not main-actor bound); `-seed-trends` calls it.
- `HealthSyncCoordinator.disconnect()` turns Health sync off on this device without deleting anything; a running pass finishes, queued reruns are dropped. `HealthSyncCoordinatorTests.nothingSyncsAfterDisconnecting` covers it.
- `DeveloperSettingsSection` (Settings > Developer > Sample Data > Fill…) and its `sampleDataFlow` modifier, compiled only under `DEBUG && !HEALTHTRACKER_CLOUDKIT`: confirmation, then disconnect (iOS), `BackupService.freshStart(removingHealthSamples: false)`, `DemoData.seed` in a background context, `.healthTrackerDataRestored`, and a result message with the way back.
- `DeveloperSettingsUITests` (iOS and macOS, plus an iOS Apple Health test), a README note, and a CLAUDE.md recorded exception (no menu command).
- Verification: HealthCore `swift test` (226 passed, Linux). Mac VM: macOS `DeveloperSettingsUITests` and `TrendsTests/testTrendsWithSampleDataLight` passed; iPhone 17 `DeveloperSettingsUITests` (3) and `HealthSyncCoordinatorTests` passed; no Swift warnings. Release macOS build succeeded on the VM and contains none of the section's strings (the Debug build has them).

### Noteworthy Events
- Tasks were executed directly by the orchestrating agent rather than dispatched to sub-agents (task routing is disabled in config).
- The first iOS VM run failed `testFillTurnsOffAppleHealth`: the result alert never showed. The section's state and alerts lived in a Form list cell, which was rebuilt when the Apple Health section above it collapsed on disconnect. Moving the flow to a modifier on the form fixed it.
- Code review gate JSON line, verbatim:
  `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. ...","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. ..."}` (the readiness probe's write was blocked by a permission prompt; codex, cursor, gemini, copilot and opencode aren't installed).
- Independent review (fresh general-purpose subagent) found nothing serious. Acted on: (1) Health stayed off when Fresh Start failed — now reconnects if it was connected; (2) every Fresh Start error was reported as a failed safety copy — now distinguished; (3) CLAUDE.md menu rule — recorded exception added; (4) Settings could be swiped away mid-fill — `interactiveDismissDisabled(isFilling)`; (5) a UI test text check also matched the Data row — now matches the message's own phrase; (6) a 15 s identifier wait — now 3 s. Ignored: edits made in another window during the fill could mix with sample data (developer tool, rare).

### Necessary follow-ups
- Follow-ups from the plan, not in scope: a one-tap "Remove Sample Data", recipes and favourites in the generated set, a Disconnect button in Settings > Apple Health.
- Real HealthKit disconnect and reconnect are unverified on a device.
