---
id: 4
group: "app"
dependencies: [2, 3]
status: "completed"
created: 2026-12-03
skills:
  - swiftui
complexity_score: 6
complexity_notes: "Two entry points (File menu, Settings) share one flow; kept together so the flow is written once."
---
# Export, CSV and restore UI on iOS, iPadOS and macOS

## Objective
Add the File menu commands and the Settings > Data section, driving one shared flow for Export Backup…, Export as CSV…, Restore from Backup… and Restore Previous Data.

## Skills Required
SwiftUI.

## Acceptance Criteria
- [ ] macOS File menu (focused window): Export Backup… ⇧⌘E, Export as CSV… ⌥⇧⌘E, Restore from Backup… (no shortcut).
- [ ] Settings: a Data section on iOS and iPadOS and a Data tab on macOS, with the four actions and a one-line explanation of each. Export is disabled with "Nothing to export yet" when the store is empty; Restore Previous Data shows the safety backup's date or explains it is disabled.
- [ ] Backup export uses `fileExporter` with a name like `HealthTracker Backup 2026-12-03.json`; CSV export picks a folder and writes both files without overwriting (numeric suffix); restore uses `fileImporter`, then a summary sheet (date, app version, counts, newer-version warning, replace warning, CloudKit variant), a destructive Restore button, progress and a result. Errors have plain-language copy. The undo stack is cleared after a restore.
- [ ] `ENABLE_USER_SELECTED_FILES = readwrite` in `Config/HealthTracker.xcconfig`.
- [ ] Under `-ui-testing`, `-seed-sample-data YES` seeds a few weeks of realistic data and `-ui-test-backups YES` makes export and restore use a temporary folder instead of the system pickers.
- [ ] CI compiles the app on iOS and macOS.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftUI `fileExporter`/`fileImporter`, `FileDocument`, `Commands` with `FocusedValues`. Security-scoped URLs for picked files and folders. No new dependency.

## Input Dependencies
Tasks 2 and 3.

## Output Artifacts
`HealthTracker/Backup/` views, flow and commands; Settings changes; xcconfig change.

## Implementation Notes
<details>

- Follow `NewItemCommands`: a `FocusedValues` binding set by each window's `RootView`, so commands act on the focused window.
- Run export and restore through `BackupService` off the main actor and show a `ProgressView` meanwhile.
- No new tests here beyond compile: the UI test in task 5 drives the flow.
</details>
