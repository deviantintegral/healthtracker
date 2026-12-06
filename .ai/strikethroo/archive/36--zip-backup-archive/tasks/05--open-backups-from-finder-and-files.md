---
id: 5
group: "app"
dependencies: [4]
status: "completed"
created: 2026-12-05
skills:
  - swiftui
  - xcuitest
complexity_score: 6
complexity_notes: "Cross-platform document opening with window routing, iOS Inbox clean-up and busy-state queuing, all on the existing BackupFlow path; one modifier change plus a UI-test hook and two UI tests."
execution_profile: "demanding"
---
# Open .htbackup files from Finder and Files

## Objective
Opening a `.htbackup` from Finder or Files opens HealthTracker in one window and shows the existing restore confirmation through `BackupFlow.openBackup(at:)`; nothing restores without confirmation.

## Skills Required
swiftui, xcuitest

## Acceptance Criteria
- [x] `RootView` has `.onOpenURL`; file URLs with the `htbackup` extension (type conforming to `.healthTrackerBackup`) go to that window's `BackupFlow` through a new binding next to `request`. Other URLs are ignored.
- [x] The main `WindowGroup` in `HealthTrackerApp` uses `handlesExternalEvents(matching:)` so a file goes to one existing window rather than a new one (a window opens if none is open on the Mac).
- [x] Busy states: a confirmation that hasn't started is replaced by the new file; a running restore or Fresh Start delays the file until it ends; when another BackupFlow presentation is up the file waits until it closes.
- [ ] iOS Inbox: a URL inside `Documents/Inbox` is deleted after the confirmation or message closes (restore, Cancel or error). Leftover Inbox files are removed at launch. Files elsewhere are never deleted. (Changed: leftovers are swept when the app goes to the background, skipping files a window holds, because at a cold launch the file being opened is already in the Inbox before `onOpenURL` delivers it. Real Inbox path unverified.)
- [x] UI-test hook: under `-ui-testing -ui-test-backups YES`, `-open-backup sample` writes a backup of the seeded sample data into the UI-test folder and hands its URL to the same handler; `-open-backup not-a-backup` hands a text file named `.htbackup`.
- [x] Two new `BackupUITests` (iOS and macOS): `-open-backup sample` shows the restore confirmation naming the file and restores (screenshot attached); `-open-backup not-a-backup` shows the updated not-a-backup message (screenshot attached).
- [x] Warning-free build; the two new tests pass on the Mac VM with `-only-testing:` (macOS and iOS) or in CI.

## Technical Requirements
SwiftUI only. Presentation state must be read in the body (`.observes(...)`, issue #34). No new menu items (File > Open… is out of scope).

## Input Dependencies
Task 4 (`UTType.healthTrackerBackup`, Info.plist document type, `.htbackup` file helpers).

## Output Artifacts
`HealthTracker/App/RootView.swift`, `HealthTracker/App/HealthTrackerApp.swift`, `HealthTracker/Backup/BackupFlow.swift`, `HealthTracker/Backup/BackupFiles.swift`, `HealthTrackerUITests/BackupUITests.swift`.

## Implementation Notes
<details>
See `HealthTracker/Reminders/ReminderRouting.swift` for the `-open-reminder` pattern. A simple design: `backupFlow(request:openedFile:)` with `@Binding var openedFile: URL?`. On change: if a restore or Fresh Start is running (track a flag around `restore` / `freshStart`), keep it pending; else if the confirmation is showing and nothing started, replace it; else open it. Present a pending file when the flow becomes idle. Child-view sheets (a food editor) can't be detected cheaply: if the confirmation can't present over one, record it as a known limit and unverified.

Inbox: `URL.documentsDirectory.appending(path: "Inbox")`; compare standardized, symlink-resolved paths. Delete after the RestoreSheet dismisses or the alert closes. Sweep at launch on iOS.

The sample hook: export through `BackupService(...).export()` then `HealthBackupCodec.encode`, write with `BackupFiles.writeBackup`, then route the URL. Make sure sample seeding has finished first (see how `-seed-sample-data` runs at launch). UI tests: `launchApp(arguments:)`, shared wait helpers, `attachScreenshot(named:app:)`; never `swipeUp` or `sleep`.

Test philosophy: write a few tests, mostly integration. Test custom logic, edge cases and error conditions; don't test framework behaviour; combine related scenarios.
</details>
