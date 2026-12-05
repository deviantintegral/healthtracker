---
id: 26
summary: "Add a Fresh Start action in Settings > Data (and the Mac's File menu) that empties the app's data after taking a safety copy, reusing the restore path, and leaves Apple Health untouched unless the user opts in"
created: 2026-12-04
---

# Plan: Fresh Start

## Original Work Order

> **#93 Add a “Fresh Start” option to reset the database**
>
> (The issue has no body and no comments.)

Context given with the assignment: consider iCloud/CloudKit, Health-synced samples and backups. Plan 25 (generated demo data, #91) will probably reuse the reset.

## Plan Clarifications

The plan was first written while the user wasn't available, with autonomous operation authorized. The user answered its open questions on 2026-12-04; those rows start with "User:". Each other row says where its answer came from.

| Question | Answer |
| --- | --- |
| What does Fresh Start remove? | User: all app data, as recommended: foods, recipes and their ingredients, meals, food entries, weights logged in the app, calorie goals, and every day of Active Energy. Weights imported from Apple Health stay: they're Health's read-only records, and the anchored weight query wouldn't bring them back (see #47). Active Energy can go because it is re-read by date: clearing this device's last sync date makes the next sync re-read it all from Health. |
| Are samples HealthTracker wrote to Apple Health removed too? | User (changed from the default): the user chooses. The confirmation has an option, **off by default**, "Also remove from Apple Health". Off: nothing in Health changes. Removed weights and food entries get no `PendingHealthDeletion` tombstone, so the restorer's removal needs a mode that skips them. On: it works as a restore and an ordinary delete do (`BackupRestorer.removeAppRecords`, `HealthRecords.delete`): each removed app weight and food entry gets a tombstone and its samples leave Health at the next sync; Restore Previous Data writes them back. On the Mac (no Health store) the option isn't shown and Fresh Start always leaves Health alone. |
| Is Fresh Start reversible? | Auto-resolved: yes, through the existing safety copy. `BackupService.restore` writes a safety copy before every restore and refuses to run if it can't (`BackupServiceError.safetyBackupFailed`). Fresh Start runs through the same service, so Restore Previous Data brings everything back. After Fresh Start the store has no Active Energy, so `addMissingActivity` restores every day from the copy. Edit > Undo can't reverse it, as with a restore (README, "Backup and export"). |
| What about iCloud (CloudKit builds)? | Auto-resolved from `HealthStoreContainer`: the main store mirrors to the private CloudKit database, so the deletions reach every device on the account, and, when the user chose to remove Health samples, their tombstones let whichever iPhone syncs with Health remove them. In keep mode there are no tombstones, so no device touches Health. `HealthSyncState` is device-local, so only this device's last sync date is cleared. In CloudKit builds the confirmation says the data is erased on the user's other devices too. CloudKit is off in every current build (`Config/HealthTracker.xcconfig`), so this is unverified. |
| What stays? | Assumption: safety copies (they are how Fresh Start is undone), display units and other `UserDefaults` preferences (`PreferenceKey`; plan 12's reminder settings), the Apple Health connection and query anchors (`HealthSyncState`), and the bundled reference foods (read-only, not in the store). Rationale: Fresh Start is about the user's data, not the app's settings or its link to Health, and keeping the copies keeps it reversible. |
| Where is it in the UI? | Assumption: a "Fresh Start" row at the end of Settings > Data (iOS section and Mac Data tab), with an "Erase…" button, plus File > Fresh Start… on the Mac next to the restore items, with no keyboard shortcut (the recorded exception for actions that replace all data, `DataCommands`). It is disabled when there is nothing to erase. Rationale: it is the counterpart of Restore, and every Data action is in both places today. |
| How is it confirmed? | Assumption: one destructive confirmation (an alert with a destructive "Erase All Data" button and Cancel) that lists what goes, says a safety copy is saved first and how to get it back, and adds the Health and iCloud lines where they apply. No typed confirmation: the safety copy makes it reversible. |
| Is backwards compatibility needed? | Auto-resolved: nothing to keep compatible. No SwiftData schema, migration, backup format or Health sync change. Fresh Start reuses `BackupRestorer` and writes an ordinary safety copy. |
| Does plan 25 depend on this? | Auto-resolved: yes. Plan 25 (#91) empties the store before generating demo data and uses this plan's HealthStore function to do it. This plan doesn't depend on plan 25. |
| Which mode does plan 25 use? | User: keep Health. Plan 25 turns off Health sync and then calls Fresh Start with Health samples kept, so the user's real Health data is untouched and no tombstone waits for the day sync is turned back on. Plan 25's file says the same. |
| When is Fresh Start enabled? (refinement) | Assumption: when the store has any food, meal, weight, calorie goal or Active Energy day. `DataSettingsSection.isEmpty` already checks the first four with `fetchLimit = 1` queries; add one for `DailyActivity`. A store with only Health-imported weights stays enabled; Fresh Start then removes nothing visible, which is harmless. |
| Do Health samples come back after Restore Previous Data, whether or not the tombstones were already applied? (refinement) | Auto-resolved from `HealthSyncEngine`: applying a tombstone also forgets this device's written version (`state.removeWrittenVersion`), and restored entries keep their sync identifiers, so the next pass rewrites them. If the restore happens before the tombstones are applied, the pass deletes the samples first and then rewrites them. The plan adds a HealthSync test for this, next to `undoingADeletionThatReachedHealthWritesTheWeightAgain`. |
| How does the confirmation know whether Health is connected? (refinement) | Auto-resolved: `BackupFlow` reads the optional `HealthSyncCoordinator` from the environment on iOS, as `HealthSettingsSection` does, and uses `isConnected` (false whenever HealthKit is unavailable). The Mac has no coordinator. |
| Alert or sheet? (refinement, revised) | Assumption: a sheet, `FreshStartSheet`, presented by `backupFlow` the way `RestoreSheet` is, on every platform. Alerts can't hold a toggle, and one sheet everywhere is simpler than an alert on the Mac and a sheet on iOS. It lists what is erased and how to undo it, has the Health toggle where it applies, and has Cancel and a destructive "Erase All Data" button. Rationale: `RestoreSheet` is the existing pattern for a confirmed, data-replacing action with a choice to make. |
| When is the Health option shown? | Assumption: on iOS when the coordinator is present and connected (`isConnected`). When Health isn't connected (never connected, or plan 25 turned sync off), the option is hidden and Fresh Start keeps Health, the default. Rationale: a tombstone queued while disconnected would delete samples on some later reconnect, long after the user confirmed, which is the surprise the user asked to avoid. |
| What happens in Health on later syncs when Health is kept? | Auto-resolved from `HealthSyncEngine` and `WeightReconciler`: nothing. With no tombstones, section 1 deletes nothing. The rows are gone, so section 2 writes nothing. Section 3 never imports the app's own weight samples (`isOwnSample` is filtered out, also when an invalid anchor forces a full re-read), and a Health deletion of an own sample with no matching entry is ignored. Section 4 re-reads Active Energy, which is Health's data. The left-behind samples stay in Health as ordinary records the user can delete in the Health app. The plan adds HealthSync tests for this. |
| What happens to this device's written versions when Health is kept? | Assumption: they stay in `HealthSyncState`, as a restore keeps them. Then Restore Previous Data brings back rows whose samples are still in Health at the recorded version, and the next pass writes nothing. If they were cleared, the pass would rewrite them; HealthKit replaces samples by sync identifier, so that would also be safe, just slower. Rationale: least change, and it matches the restorer. |
| What about tombstones already queued when Fresh Start runs? | Assumption: they stay in both modes. They come from the user's earlier deletes, not from Fresh Start, and the restorer doesn't touch them today. |

## Executive Summary

HealthTracker can replace its data with a backup, but there is no way to start over with an empty app short of deleting it, which on a CloudKit build would not even work: the data comes back from iCloud. This plan adds **Fresh Start**: one confirmed action that erases the user's foods, recipes, meals, weights, goals and Active Energy.

Fresh Start is built on the restore path, not beside it. It runs through `BackupService`, so a safety copy is written first and Restore Previous Data undoes it. It removes records the way `BackupRestorer` does, iCloud carries the deletions to other devices, and weights imported from Health stay. Active Energy days are removed too, and the device's next sync re-reads them from Health.

Apple Health is left alone unless the user asks. On iPhone and iPad with Health connected, the confirmation offers "Also remove from Apple Health", off by default. Off, the removed rows leave no tombstones, so nothing in Health changes and later syncs neither delete nor re-import anything. On, removed app weights and food entries leave tombstones, as a restore does, and their samples leave Health at the next sync. The Mac has no Health store and doesn't show the option.

The work is a small HealthStore function with a keep-or-remove-Health flag and its HealthStore and HealthSync tests, a `DataAction` case handled by the existing `backupFlow` with a confirmation sheet, a row in Settings > Data and a Mac menu item, and UI tests with screenshots.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| The only way to empty the app is to delete it (iCloud brings data back on CloudKit builds) | Settings > Data > Fresh Start, and File > Fresh Start… on the Mac | The user asked for a reset (#93) |
| `BackupService` has `restore` and `restorePrevious` | It also has a Fresh Start function that writes a safety copy, then empties the store in one save, with or without Health tombstones | Reuse the tested safety copy and removal rules |
| Removing app records always leaves Health tombstones | The restorer's removal can skip them, for Fresh Start's keep-Health mode | The user wants Health untouched by default |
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
    A --> F[backupFlow: FreshStartSheet<br/>Health toggle, off by default,<br/>iOS with Health connected only]
    F -->|Erase All Data| B[BackupService<br/>fresh start]
    B --> C[Safety copy<br/>SafetyBackupStore]
    B --> R[BackupRestorer:<br/>remove app records,<br/>remove goals and Active Energy,<br/>clear last sync date, one save]
    R -->|toggle on| T[Tombstones:<br/>Health sync deletes the samples]
    R -->|toggle off| N[No tombstones:<br/>Health unchanged]
    R --> K[iCloud mirrors deletions]
```

### Erasing in HealthStore

**Objective**: one tested function that empties the store with the restore's rules.

Add a Fresh Start function to `BackupService`, taking whether to remove HealthTracker's samples from Health (for example `freshStart(removingHealthSamples: Bool)`, with no default, so every caller chooses). It writes a safety copy exactly as `restore` does (and throws `safetyBackupFailed` if it can't), then calls a `BackupRestorer` function that does what `replaceAll(with: HealthBackup())` does and also deletes every `DailyActivity`, all in the same single save with the same rollback. Share the removal code rather than copying it: `removeAppRecords` gains a flag that says whether removed app weights and food entries get tombstones. `replaceAll` always passes yes, so restores behave as today; Fresh Start passes the user's choice. Health-origin weights, existing tombstones, `HealthSyncState` (apart from the cleared last sync date), its written versions and its anchors are untouched in both modes.

Removing Active Energy needs no extra rule for the next sync: clearing `lastSyncDate` already makes this device re-read every day (see the restorer's doc comment). Update the restorer's doc comment to describe the keep-Health mode.

HealthStore tests (macOS CI) cover, in both modes: every user record and Active Energy day is gone; Health-imported weights stay; tombstones queued before Fresh Start stay; the last sync date is cleared and the written versions are kept; a safety copy is written first, and a failure to write it leaves the store unchanged; restoring that copy brings everything back, including Active Energy. Remove mode adds a tombstone for each removed app weight and food entry; keep mode adds none.

HealthSync engine tests with `FakeHealthGateway`:

- **Remove mode** round trip: written samples are deleted after Fresh Start and written again after the safety copy is restored, with and without a sync pass in between.
- **Keep mode**: after Fresh Start, a pass deletes no sample, writes none and imports no weight, and the fake still holds every sample it had. Run it again with the weight anchor cleared, so the full re-read returns the app's own samples, and check none is imported. Deleting one of the app's samples in the fake then changes nothing in the store. After Restore Previous Data, a pass writes nothing and the fake holds each sample once.

### Action and confirmation

**Objective**: run Fresh Start from the existing backup flow, on the window that asked.

Add `DataAction.freshStart`. `BackupFlow` handles it by presenting `FreshStartSheet`, as it presents `RestoreSheet`. Confirming calls the service with the toggle's value, posts `.healthTrackerDataRestored` (which already clears every window's undo stack and refreshes the Previous Data row), and shows a result message ("Fresh Start" done, with how to get the data back). Errors use the existing message style: a failed safety copy says nothing was erased.

The sheet names what is erased, says a safety copy is saved first and that Restore Previous Data brings it back, and has Cancel and a destructive "Erase All Data" button. On iOS with Apple Health connected (the optional `HealthSyncCoordinator` from the environment), it adds a toggle, "Also remove from Apple Health", off each time the sheet opens, with a footer that follows it: off, nothing in Apple Health changes; on, the weights and food HealthTracker wrote to Apple Health are removed too, and Restore Previous Data writes them back. Elsewhere there is no toggle and the service is called with Health kept. In `HEALTHTRACKER_CLOUDKIT` builds, it adds that the data is erased on the user's other devices. All text is localized. Identifiers: `fresh-start-health-toggle`, `fresh-start-confirm`.

### Settings row and Mac menu

**Objective**: put Fresh Start next to Restore, where users look for it.

`DataSettingsSection` gets a "Fresh Start" row, last in the section, with a short detail ("Erase all foods, meals, weights and goals. A safety copy is saved first.") and an "Erase…" button styled as destructive, accessibility identifier `data-fresh-start`. It is disabled when there is nothing to erase: no food, meal, weight, goal or Active Energy day (one more `fetchLimit = 1` query, for `DailyActivity`). The Previous Data row's detail and the "No Previous Data" message mention Fresh Start alongside restores.

`DataCommands` gets File > Fresh Start… after Restore Previous Data…, with no shortcut, disabled when no window can run it, like its neighbours.

### UI tests and evidence

**Objective**: prove the flow on iOS and macOS and produce the PR's screenshots.

Extend `BackupUITests` (or add a sibling) using `-seed-sample-data YES -ui-test-backups YES`: open Settings > Data, tap Fresh Start's Erase…, screenshot the sheet, confirm, check Today and the Log are empty and Previous Data is enabled, then restore previous data and check the sample meals are back. On iOS, a second test adds `-fake-health YES` and connects Health: it checks the toggle starts off and screenshots the sheet with it off and on. On macOS, the test checks the sheet has no toggle. Screenshot the Data section before and after, and the sheet, on iOS and macOS, in light and dark mode. The Health effects of each mode are proven by the HealthSync tests, not the UI tests. Numbered screenshots stand in for a video (XCTest under `xcodebuild test` can't record the screen, as plan 14 recorded).

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Erasing a connected user's Health nutrition history**: in remove mode, tombstones delete every sample HealthTracker wrote.
    - **Mitigation**: it is opt-in (off by default) and the footer says what happens; the safety copy and Restore Previous Data write the samples back (restored entries keep their sync identifiers, and applied tombstones forget the written version, so they are rewritten).
- **Keep mode surprising a later sync**: a pass could delete or re-import the samples left in Health.
    - **Mitigation**: no tombstones means no deletion, and own samples are never imported; the keep-mode HealthSync tests pin both, including a full re-read after the anchor is cleared.
- **Left-behind samples in keep mode**: Health keeps HealthTracker's old nutrition and weight samples with no matching row in the app, and the app can no longer remove them.
    - **Mitigation**: that is what the user chose; the footer says nothing in Health changes, and the README says to delete them in the Health app, or to turn on the option, if they want them gone.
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
2. After confirming, the store has no foods, recipes, meals, entries, app weights, goals or Active Energy; Health-imported weights and earlier tombstones stay; a new safety copy exists.
3. The confirmation sheet shows "Also remove from Apple Health" only on iOS with Health connected, off by default; the Mac never shows it.
4. Keep mode (the default, and every Mac or disconnected run) leaves no tombstones, and in the HealthSync tests later passes delete, write and import nothing.
5. Remove mode leaves a tombstone for each removed app weight and food entry, and the next pass deletes their samples.
6. Restore Previous Data brings back everything Fresh Start removed, including Active Energy, and (in the HealthSync fake-gateway tests) leaves Health with each sample once in both modes.
7. If the safety copy can't be written, nothing is erased and the user is told.
8. HealthStore and HealthSync tests and `swift test` in HealthCore pass; UI tests pass on iOS and macOS in CI.
9. Screenshots of the Data section (before and after) and the confirmation sheet (iOS with the toggle off and on, macOS without it), light and dark, are embedded in the PR and meet the Demo Readiness checklist.

## Self Validation

1. Run `cd Packages/HealthCore && swift test` on Linux; confirm it passes (nothing in HealthCore should change).
2. Push and wait for CI. Confirm the new HealthStore and HealthSync tests ran and passed (find them by name in `gh run view <id> --log`), and that `BackupUITests` passed on iOS and macOS.
3. Download the `ui-media` artifact (`gh run download <run-id> -n ui-media`), open each Fresh Start screenshot with Read, and check: the row and sheet copy are finished (no placeholders or identifiers), the Erase button reads as destructive, the iOS toggle is off by default and its footer matches each state, the macOS sheet has no toggle, the Log and Today show their empty states after Fresh Start, and the sample meals are back after Restore Previous Data.
4. Embed the screenshots in the PR per POST_EXECUTION "Pull Request UI Evidence" and confirm every attachment URL returns HTTP 200.
5. If the Mac VMs are free, run the macOS UI test there first (`scripts/mac-vm/run.sh`) to save a CI round trip.
6. State in the PR that both Health modes on a real device (samples kept, or deleted and written back) and the CloudKit behaviour are **unverified**.

## Documentation

- README "Backup and export": describe Fresh Start, what it removes and keeps, the Apple Health option (off by default: Health is untouched; on: HealthTracker's samples are removed), its effect on iCloud, and that Restore Previous Data undoes it.
- README "Health integration" (or its on-device checklist): add steps for Fresh Start with the option off (Health unchanged after a sync) and on (HealthTracker's samples removed, then written back by Restore Previous Data).
- `docs/backup-format.md`: no change. CLAUDE.md: no change.

## Resource Requirements

### Development Skills

SwiftData (`ModelActor`, deletes, rollback), SwiftUI sheets and `Commands`, XCUITest.

### Technical Infrastructure

GitHub Actions macOS and iOS Simulator jobs for HealthStore and UI tests; optionally the UTM Mac VMs. No new dependencies.

## Integration Strategy

Fresh Start is one more `DataAction`, so it inherits the backup flow's window handling, undo clearing and Previous Data refresh. Health sync and Spotlight pick up the deletions through their existing save observers.

## Notes

### Ordering With Other Plans

Suggested overall order: plan 28 first; then plans 15, 16, 17, 18, 20, 21, 22, 23, 26 and 27 in any order; then plan 19 (after 20), 25 (after 26), 29 (after 21 and 22), 30 and 31 (after 21); plan 24 last. Separately, plan 15 (at least its #46 part) must land before CloudKit sync is turned on.

- **Lands after:**
  - plan 28 (build warnings CI gate), recommended. Once plan 28's CI gate is in, every later PR must build without warnings.
- **Lands before:**
  - plan 25 (generated demo data), required. Sample data runs plan 26's Fresh Start, in keep-Health mode.
- **No required order (whichever lands second rebases):**
  - plan 15 (health sync fixes): Both touch `HealthSyncState`; Fresh Start keeps the sync bookkeeping, including plan 15's new columns.
  - plan 24 (UI text review): The Fresh Start sheet's text: reviewed by plan 24 if it lands first, otherwise it follows `docs/ui-text.md`.

- **Plan 25 (generated demo data, #91)** depends on this plan's HealthStore function to empty the store before generating, in keep-Health mode, and on Active Energy being removed, so generated Active Energy can be cleared later. Implement this plan first.
- **Plan 15 (health sync fixes, #45–#47)** changes `HealthSyncEngine` and weight reconciliation; Fresh Start only adds tombstones (in remove mode) and clears the last sync date, and keep mode relies on the app's own weight samples never being imported; plan 15 must keep all of that working. #47 is why Health-imported weights are kept.
- **Plan 16 (settings sync, #83)**: if preferences sync, Fresh Start still leaves them alone.
- **Plan 24 (UI text review, #82)** may reword Settings > Data; rebase copy as needed.
- **Plan 12 (logging reminders, open PR #67)** re-plans reminders on data changes; an empty store simply means nothing is logged yet.

### Change Log

- 2026-12-04: Created by `/st-create-plan` and refined by `/st-refine-plan` in an autonomous subagent run. The user was not available; the approval gate was skipped. Open questions are marked "Open — needs user" with the default the plan follows.
- 2026-12-04 (refinement): Defined when Fresh Start is enabled (adds a `DailyActivity` check), how the confirmation learns the Health connection, and why it is an alert; confirmed from `HealthSyncEngine` that Restore Previous Data rewrites Health samples and added a HealthSync fake-gateway test for it; removed the duplicated undo-clearing step (the existing notification does it); added a progress fallback for large stores.
- 2026-12-04 (user answers): Recorded the user's answers. What Fresh Start removes is unchanged. Apple Health is now the user's choice: a toggle, off by default, shown only on iOS with Health connected; off leaves no tombstones and Health unchanged. Switched the confirmation from an alert to `FreshStartSheet`; added a tombstone flag to the shared removal; added keep-mode HealthStore and HealthSync tests (no deletes, writes or re-imports, including after a full weight re-read); recorded that plan 25 uses keep mode and updated plan 25 to match.
- 2026-12-04: Added an "Ordering With Other Plans" section listing which plans this one lands before and after, from one dependency graph shared by plans 15 to 31.

## Task Dependency Diagram

```mermaid
graph TD
    001[Task 001: Fresh Start erase in HealthStore] --> 002[Task 002: HealthSync tests for both modes]
    001 --> 003[Task 003: Fresh Start action, sheet, row and menu]
    003 --> 004[Task 004: UI tests, screenshots and README]
```

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### ✅ Phase 1: HealthStore
**Parallel Tasks:**
- ✔️ Task 001: Fresh Start erase in HealthStore

### ✅ Phase 2: Sync tests and UI
**Parallel Tasks:**
- ✔️ Task 002: HealthSync tests for both modes (depends on: 001)
- ✔️ Task 003: Fresh Start action, confirmation sheet, Settings row and menu (depends on: 001)

### ✅ Phase 3: Evidence
**Parallel Tasks:**
- ✔️ Task 004: UI tests, screenshots and README (depends on: 003)

### Post-phase Actions

### Execution Summary
- Total Phases: 3
- Total Tasks: 4

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-05

### Results
Fresh Start is in Settings > Data (iOS and Mac) and File > Fresh Start… (Mac, no shortcut). `BackupService.freshStart(removingHealthSamples:)` writes a safety copy, then `BackupRestorer.eraseAll(removingHealthSamples:in:)` empties the store with the restore's shared removal (now with a tombstone flag) plus every Active Energy day, in one save. Apple Health is kept by default: `FreshStartSheet` offers "Also remove from Apple Health", off each time, only on iOS with Health connected. Restore Previous Data undoes it.

Verified on the UTM Mac VMs: HealthStore (100 tests) and HealthSync (28) packages, and `BackupUITests` on macOS (3) and the iPhone simulator (4), all passing. HealthCore `swift test` passes on Linux (183). No schema, backup format or Health sync change. CLAUDE.md records Fresh Start under the no-shortcut exception, as the coordinator asked (the plan said no CLAUDE.md change).

### Noteworthy Events
- Tasks 001 and 003 were first built on the plan's earlier defaults (always tombstone, an alert). The user then answered the open questions (keep Health by default, opt-in toggle, a sheet); main's final plan was merged and the code, tests and task files were reworked to match.
- Tasks were executed directly by the orchestrating agent rather than by dispatched sub-agents.
- The iOS UI test first failed to find `data-fresh-start` after Restore Previous Data: restoring the calorie goal regrows the Settings sections above the Data rows, scrolling the row out of the accessibility tree. The test now scrolls back to the row after each data change.
- Code review gate result (verbatim):

  `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code stopped the shell command because writing a file with output redirection needs your approval in this session, even inside the workspace. I haven't tried another way around that check.\n\nThis is the command:\n\n```bash\nprintf 'strikethroo-readiness:b3f4273f-1b4e-4e9f-a838-8406d4a8aa3c\\n' > strikethroo-readiness.txt\n```\n\nIf you approve it when asked, or allow shell writes in this workspace, I'll run it and then check that the file holds exactly those bytes, ending in one newline. (cached readiness result) codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code stopped the shell command because writing a file with output redirection needs your approval in this session, even inside the workspace. I haven't tried another way around that check. This is the command: ```bash printf 'strikethroo-readiness:b3f4273f-1b4e-4e9f-a838-8406d4a8aa3c\\n' > strikethroo-readiness.txt ``` If you approve it when asked, or allow shell writes in this workspace, I'll run it and then check that the file holds exactly those bytes, ending in one newline. (cached readiness result) codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}`

- Independent review (fresh subagent on `git diff origin/main...HEAD`), no correctness bugs found. Acted on: an unused `erase` constant that would warn on macOS UI tests; Fresh Start's tombstones now trigger `syncNow()` in remove mode (the service's context isn't watched by the coordinator); README notes that another iCloud iPhone re-reads only recent Active Energy; the row detail now mentions Active Energy and "the weights you entered"; UI tests wait for sheets to close before the next press. Not acted on: a possible race where a sync pass running during Fresh Start re-sets the last sync date (restores share it; recorded as a follow-up); the CLAUDE.md edit (kept, at the coordinator's request).

- After plans 15 (SchemaV8, Health sync fixes) and 20 landed, main was merged again. The only conflict was the README on-device checklist (renumbered: Fresh Start is now steps 16 and 17). Plan 15's new `HealthSyncState` bookkeeping (`allowedDietaryTypes`, `foodLeftovers`) is kept by Fresh Start in both modes, as the restore keeps it: leftovers point at samples still in Health, and after Restore Previous Data the engine deletes the stale sample and rewrites the entry. The HealthStore test now pins that.

### Necessary follow-ups
- A Health sync pass that overlaps Fresh Start or a restore can save `lastSyncDate` after the reset clears it, so older Active Energy days aren't re-read until the next reset. Consider pausing sync or skipping the date update when it was cleared mid-pass.
- Real-device checks of both Health modes and CloudKit behaviour (README on-device checklist steps 16 and 17) remain unverified.
