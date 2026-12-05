---
id: 26
summary: "Add a Fresh Start action in Settings > Data (and the Mac's File menu) that empties the app's data after taking a safety copy, reusing the restore path"
created: 2026-12-04
---

# Plan: Fresh Start

## Original Work Order

> **#93 Add a “Fresh Start” option to reset the database**
>
> (The issue has no body and no comments.)

Context given with the assignment: consider iCloud/CloudKit, Health-synced samples and backups. Plan 25 (generated demo data, #91) will probably reuse the reset.

## Plan Clarifications

The user wasn't available and authorized autonomous operation, so the approval gate was skipped. Each row says where its answer came from. No row is a user answer.

| Question | Answer |
| --- | --- |
| What does Fresh Start remove? | **Open — needs user**: recommended default, and what this plan does: everything the user entered (foods, recipes and their ingredients, meals, food entries, weights logged in the app, calorie goals) and every day of Active Energy. Weights imported from Apple Health stay: they're Health's read-only records, and the anchored weight query wouldn't bring them back (see #47). Active Energy can go because it is re-read by date: clearing this device's last sync date makes the next sync re-read it all from Health. |
| Are samples HealthTracker wrote to Apple Health removed too? | **Open — needs user**: recommended default, and what this plan does: yes. Removed weights and food entries get a `PendingHealthDeletion` tombstone, exactly as a restore and an ordinary delete do (`BackupRestorer.removeAppRecords`, `HealthRecords.delete`), so their samples leave Health at the next sync. The confirmation says so. Restore Previous Data writes them back. The alternative is to leave Health untouched, which would need a separate path that skips tombstones. |
| Is Fresh Start reversible? | Auto-resolved: yes, through the existing safety copy. `BackupService.restore` writes a safety copy before every restore and refuses to run if it can't (`BackupServiceError.safetyBackupFailed`). Fresh Start runs through the same service, so Restore Previous Data brings everything back. After Fresh Start the store has no Active Energy, so `addMissingActivity` restores every day from the copy. Edit > Undo can't reverse it, as with a restore (README, "Backup and export"). |
| What about iCloud (CloudKit builds)? | Auto-resolved from `HealthStoreContainer`: the main store mirrors to the private CloudKit database, so the deletions reach every device on the account, and their tombstones let whichever iPhone syncs with Health remove the samples. `HealthSyncState` is device-local, so only this device's last sync date is cleared. In CloudKit builds the confirmation says the data is erased on the user's other devices too. CloudKit is off in every current build (`Config/HealthTracker.xcconfig`), so this is unverified. |
| What stays? | Assumption: safety copies (they are how Fresh Start is undone), display units and other `UserDefaults` preferences (`PreferenceKey`; plan 12's reminder settings), the Apple Health connection and query anchors (`HealthSyncState`), and the bundled reference foods (read-only, not in the store). Rationale: Fresh Start is about the user's data, not the app's settings or its link to Health, and keeping the copies keeps it reversible. |
| Where is it in the UI? | Assumption: a "Fresh Start" row at the end of Settings > Data (iOS section and Mac Data tab), with an "Erase…" button, plus File > Fresh Start… on the Mac next to the restore items, with no keyboard shortcut (the recorded exception for actions that replace all data, `DataCommands`). It is disabled when there is nothing to erase. Rationale: it is the counterpart of Restore, and every Data action is in both places today. |
| How is it confirmed? | Assumption: one destructive confirmation (an alert with a destructive "Erase All Data" button and Cancel) that lists what goes, says a safety copy is saved first and how to get it back, and adds the Health and iCloud lines where they apply. No typed confirmation: the safety copy makes it reversible. |
| Is backwards compatibility needed? | Auto-resolved: nothing to keep compatible. No SwiftData schema, migration, backup format or Health sync change. Fresh Start reuses `BackupRestorer` and writes an ordinary safety copy. |
| Does plan 25 depend on this? | Auto-resolved: yes. Plan 25 (#91) empties the store before generating demo data and uses this plan's HealthStore function to do it. This plan doesn't depend on plan 25. |
| When is Fresh Start enabled? (refinement) | Assumption: when the store has any food, meal, weight, calorie goal or Active Energy day. `DataSettingsSection.isEmpty` already checks the first four with `fetchLimit = 1` queries; add one for `DailyActivity`. A store with only Health-imported weights stays enabled; Fresh Start then removes nothing visible, which is harmless. |
| Do Health samples come back after Restore Previous Data, whether or not the tombstones were already applied? (refinement) | Auto-resolved from `HealthSyncEngine`: applying a tombstone also forgets this device's written version (`state.removeWrittenVersion`), and restored entries keep their sync identifiers, so the next pass rewrites them. If the restore happens before the tombstones are applied, the pass deletes the samples first and then rewrites them. The plan adds a HealthSync test for this, next to `undoingADeletionThatReachedHealthWritesTheWeightAgain`. |
| How does the confirmation know whether Health is connected? (refinement) | Auto-resolved: `BackupFlow` reads the optional `HealthSyncCoordinator` from the environment on iOS, as `HealthSettingsSection` does, and uses `isConnected`. The Mac has no coordinator, so it never shows the Health line. |
| Alert or sheet? (refinement) | Assumption: an alert, as `BackupFlow` already uses for its messages. `RestoreSheet` is a sheet because it lists backups to choose from; Fresh Start has no choice to make. |

## Executive Summary

HealthTracker can replace its data with a backup, but there is no way to start over with an empty app short of deleting it, which on a CloudKit build would not even work: the data comes back from iCloud. This plan adds **Fresh Start**: one confirmed action that erases the user's foods, recipes, meals, weights, goals and Active Energy.

Fresh Start is built on the restore path, not beside it. It runs through `BackupService`, so a safety copy is written first and Restore Previous Data undoes it. It removes records the way `BackupRestorer` does, so app-written weights and food entries leave tombstones and their samples leave Apple Health too, iCloud carries the deletions to other devices, and weights imported from Health stay. The only new rule is that Active Energy days are removed too, and the device's next sync re-reads them from Health.

The work is a small HealthStore function with HealthStore tests, a `DataAction` case handled by the existing `backupFlow`, a row in Settings > Data and a Mac menu item, and UI tests with screenshots.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| The only way to empty the app is to delete it (iCloud brings data back on CloudKit builds) | Settings > Data > Fresh Start, and File > Fresh Start… on the Mac | The user asked for a reset (#93) |
| `BackupService` has `restore` and `restorePrevious` | It also has a Fresh Start function that writes a safety copy, then empties the store in one save | Reuse the tested safety copy and removal rules |
| A restore keeps Active Energy days already on the device | Fresh Start removes them; the next sync re-reads them | An empty app shouldn't keep old Active Energy, and plan 25's generated Active Energy must be removable |
| "Previous Data" says it undoes a restore | It says it undoes a restore or a Fresh Start | Fresh Start also writes a safety copy |

### Background

- `BackupRestorer.replaceAll(with:in:)` (`Packages/HealthStore/Sources/HealthStore/BackupRestorer.swift`) deletes every food, recipe ingredient, meal, food entry and app-origin weight, writes `PendingHealthDeletion` tombstones for weights and entries not in the backup, replaces calorie goals, adds missing Active Energy days, clears `HealthSyncState.lastSyncDate`, and saves once, rolling back on error. Restoring an empty `HealthBackup()` does all of Fresh Start except removing Active Energy.
- `BackupService` (`BackupService.swift`) is a `ModelActor` with its own context. `restore` exports the current data to a dated safety copy in `SafetyBackupStore.standard` (the newest five are kept) before calling the restorer.
- `BackupFlow` (`HealthTracker/Backup/BackupFlow.swift`) runs `DataAction`s from `DataCommands` (File menu) and `DataSettingsSection` (Settings > Data). After a restore it clears the undo stack and posts `.healthTrackerDataRestored`, which refreshes the Previous Data row.
- `HealthSyncCoordinator` (iOS) starts a sync after saves that touch synced models, so tombstones apply right away when Health is connected. `SpotlightIndexer` (HealthIntents) follows `ModelContext.didSave`, which the restore path already relies on.
- `DataSettingsSection.isEmpty` treats the store as empty when it has no foods, meals, weights or goals (Active Energy alone isn't worth exporting).

## Architectural Approach

```mermaid
flowchart LR
    S[Settings > Data<br/>Fresh Start row] --> A[DataAction.freshStart]
    M[Mac File menu<br/>Fresh Start…] --> A
    A --> F[backupFlow:<br/>confirmation alert]
    F -->|Erase All Data| B[BackupService<br/>fresh start]
    B --> C[Safety copy<br/>SafetyBackupStore]
    B --> R[BackupRestorer:<br/>remove app records + tombstones,<br/>remove goals and Active Energy,<br/>clear last sync date, one save]
    R --> H[Health sync applies tombstones]
    R --> K[iCloud mirrors deletions]
```

### Erasing in HealthStore

**Objective**: one tested function that empties the store with the restore's rules.

Add a Fresh Start function to `BackupService` that writes a safety copy exactly as `restore` does (and throws `safetyBackupFailed` if it can't), then calls a `BackupRestorer` function that does what `replaceAll(with: HealthBackup())` does and also deletes every `DailyActivity`, all in the same single save with the same rollback. Share the removal code rather than copying it: the empty-backup replace and the Active Energy removal live in the restorer. Health-origin weights, `HealthSyncState` (apart from the cleared last sync date) and its anchors are untouched.

Removing Active Energy needs no extra rule for the next sync: clearing `lastSyncDate` already makes this device re-read every day (see the restorer's doc comment).

HealthStore tests (macOS CI) cover: every user record and Active Energy day is gone; Health-imported weights stay; a tombstone exists for each removed app weight and food entry; the last sync date is cleared; a safety copy is written first, and a failure to write it leaves the store unchanged; restoring that copy brings everything back, including Active Energy. A HealthSync engine test with `FakeHealthGateway` covers the round trip: written samples are deleted after Fresh Start and written again after the safety copy is restored, with and without a sync pass in between.

### Action and confirmation

**Objective**: run Fresh Start from the existing backup flow, on the window that asked.

Add `DataAction.freshStart`. `BackupFlow` handles it by showing a destructive confirmation alert, then calling the service and posting `.healthTrackerDataRestored` (which already clears every window's undo stack and refreshes the Previous Data row), and showing a result message ("Fresh Start" done, with how to get the data back). Errors use the existing message style: a failed safety copy says nothing was erased.

The alert text names what is erased, says a safety copy is saved first and that Restore Previous Data brings it back. On iOS with Apple Health connected (the optional `HealthSyncCoordinator` from the environment), it adds that what HealthTracker wrote to Health is removed too. In `HEALTHTRACKER_CLOUDKIT` builds, it adds that the data is erased on the user's other devices. All text is localized.

### Settings row and Mac menu

**Objective**: put Fresh Start next to Restore, where users look for it.

`DataSettingsSection` gets a "Fresh Start" row, last in the section, with a short detail ("Erase all foods, meals, weights and goals. A safety copy is saved first.") and an "Erase…" button styled as destructive, accessibility identifier `data-fresh-start`. It is disabled when there is nothing to erase: no food, meal, weight, goal or Active Energy day (one more `fetchLimit = 1` query, for `DailyActivity`). The Previous Data row's detail and the "No Previous Data" message mention Fresh Start alongside restores.

`DataCommands` gets File > Fresh Start… after Restore Previous Data…, with no shortcut, disabled when no window can run it, like its neighbours.

### UI tests and evidence

**Objective**: prove the flow on iOS and macOS and produce the PR's screenshots.

Extend `BackupUITests` (or add a sibling) using `-seed-sample-data YES`: open Settings > Data, tap Fresh Start's Erase…, screenshot the confirmation, confirm, check Today and the Log are empty and Previous Data is enabled, then restore previous data and check the sample meals are back. Screenshot the Data section before and after, and the confirmation, on iOS and macOS, in light and dark mode. Numbered screenshots stand in for a video (XCTest under `xcodebuild test` can't record the screen, as plan 14 recorded).

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Erasing a connected user's Health nutrition history**: tombstones delete every sample HealthTracker wrote.
    - **Mitigation**: the confirmation says so on iOS when connected; the safety copy and Restore Previous Data write the samples back (restored entries keep their sync identifiers, and applied tombstones forget the written version, so they are rewritten). Whether to touch Health at all is an open question for the user.
- **Active Energy on other iCloud devices**: only this device's last sync date is cleared, so an iPhone that didn't run Fresh Start may re-read only recent days.
    - **Mitigation**: CloudKit is off in every current build; record it as unverified and as a follow-up if CloudKit is turned on.
- **Large stores**: one save deletes everything.
    - **Mitigation**: the restore path already does this in one save on `BackupService`'s background context, so the UI stays responsive; the result message appears when it finishes. If UI tests with seven months of data (`-seed-trends`) show a noticeable wait, show a "Erasing…" progress state as `RestoreSheet` does with "Restoring…".

</details>

<details>
<summary>Implementation Risks</summary>

- **Duplicating restore logic**: a second removal path could drift from the restore's.
    - **Mitigation**: one shared removal in `BackupRestorer`, called by both.
- **Overlap with open plans**: plan 24 (#82) reviews UI text, including Settings; plan 16 (#83) may move preferences to iCloud.
    - **Mitigation**: whichever merges second rebases its copy. If plan 16 syncs preferences, Fresh Start still leaves them alone.

</details>

## Success Criteria

### Primary Success Criteria

1. Settings > Data on iOS and macOS, and File > Fresh Start… on the Mac, offer Fresh Start; it is disabled with nothing to erase.
2. After confirming, the store has no foods, recipes, meals, entries, app weights, goals or Active Energy; Health-imported weights stay; tombstones exist for removed app weights and entries; a new safety copy exists.
3. Restore Previous Data brings back everything Fresh Start removed, including Active Energy, and (in the HealthSync fake-gateway test) the samples HealthTracker wrote to Health.
4. If the safety copy can't be written, nothing is erased and the user is told.
5. HealthStore tests and `swift test` in HealthCore pass; UI tests pass on iOS and macOS in CI.
6. Screenshots of the Data section (before and after) and the confirmation, on iOS and macOS, light and dark, are embedded in the PR and meet the Demo Readiness checklist.

## Self Validation

1. Run `cd Packages/HealthCore && swift test` on Linux; confirm it passes (nothing in HealthCore should change).
2. Push and wait for CI. Confirm the new HealthStore and HealthSync tests ran and passed (find them by name in `gh run view <id> --log`), and that `BackupUITests` passed on iOS and macOS.
3. Download the `ui-media` artifact (`gh run download <run-id> -n ui-media`), open each Fresh Start screenshot with Read, and check: the row and alert copy are finished (no placeholders or identifiers), the Erase button reads as destructive, the Log and Today show their empty states after Fresh Start, and the sample meals are back after Restore Previous Data.
4. Embed the screenshots in the PR per POST_EXECUTION "Pull Request UI Evidence" and confirm every attachment URL returns HTTP 200.
5. If the Mac VMs are free, run the macOS UI test there first (`scripts/mac-vm/run.sh`) to save a CI round trip.
6. State in the PR that the Health tombstone behaviour on a real device and the CloudKit behaviour are **unverified**.

## Documentation

- README "Backup and export": describe Fresh Start, what it removes and keeps, its effect on Apple Health and iCloud, and that Restore Previous Data undoes it.
- README "Health integration" (or its on-device checklist): add a step for Fresh Start removing HealthTracker's samples and Restore Previous Data writing them back.
- `docs/backup-format.md`: no change. CLAUDE.md: no change.

## Resource Requirements

### Development Skills

SwiftData (`ModelActor`, deletes, rollback), SwiftUI alerts and `Commands`, XCUITest.

### Technical Infrastructure

GitHub Actions macOS and iOS Simulator jobs for HealthStore and UI tests; optionally the UTM Mac VMs. No new dependencies.

## Integration Strategy

Fresh Start is one more `DataAction`, so it inherits the backup flow's window handling, undo clearing and Previous Data refresh. Health sync and Spotlight pick up the deletions through their existing save observers.

## Notes

- **Plan 25 (generated demo data, #91)** depends on this plan's HealthStore function to empty the store before generating, and on Active Energy being removed, so generated Active Energy can be cleared later. Implement this plan first.
- **Plan 15 (health sync fixes, #45–#47)** changes `HealthSyncEngine` and weight reconciliation; Fresh Start only adds tombstones and clears the last sync date, which plan 15 must keep working. #47 is why Health-imported weights are kept.
- **Plan 16 (settings sync, #83)**: if preferences sync, Fresh Start still leaves them alone.
- **Plan 24 (UI text review, #82)** may reword Settings > Data; rebase copy as needed.
- **Plan 12 (logging reminders, open PR #67)** re-plans reminders on data changes; an empty store simply means nothing is logged yet.

### Change Log

- 2026-12-04: Created by `/st-create-plan` and refined by `/st-refine-plan` in an autonomous subagent run. The user was not available; the approval gate was skipped. Open questions are marked "Open — needs user" with the default the plan follows.
- 2026-12-04 (refinement): Defined when Fresh Start is enabled (adds a `DailyActivity` check), how the confirmation learns the Health connection, and why it is an alert; confirmed from `HealthSyncEngine` that Restore Previous Data rewrites Health samples and added a HealthSync fake-gateway test for it; removed the duplicated undo-clearing step (the existing notification does it); added a progress fallback for large stores.

## Task Dependency Diagram

```mermaid
graph TD
    001[Task 001: Fresh Start erase in HealthStore] --> 002[Task 002: HealthSync round-trip test]
    001 --> 003[Task 003: Fresh Start action, confirmation, row and menu]
    003 --> 004[Task 004: UI test, screenshots and README]
```

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### ✅ Phase 1: HealthStore
**Parallel Tasks:**
- ✔️ Task 001: Fresh Start erase in HealthStore

### Phase 2: Sync test and UI
**Parallel Tasks:**
- Task 002: HealthSync round-trip test (depends on: 001)
- Task 003: Fresh Start action, confirmation, Settings row and menu (depends on: 001)

### Phase 3: Evidence
**Parallel Tasks:**
- Task 004: UI test, screenshots and README (depends on: 003)

### Post-phase Actions

### Execution Summary
- Total Phases: 3
- Total Tasks: 4
