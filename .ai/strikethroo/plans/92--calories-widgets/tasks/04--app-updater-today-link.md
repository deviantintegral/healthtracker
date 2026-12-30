---
id: 4
group: "app"
dependencies: [1, 2, 3]
status: "completed"
created: 2026-12-29
skills:
  - swiftui
  - widgetkit
complexity_score: 5
execution_profile: "demanding"
---
# App: write the snapshot, reload widgets and open Today

## Objective
Keep the App Group file current on iOS and macOS, and open Today from a widget's link.

## Skills Required
swiftui, widgetkit

## Acceptance Criteria
- [x] `WidgetUpdater` writes at launch, after saves in the app's container, iCloud merges, day, clock and time zone changes and energy unit changes, and on iOS on becoming active and at once on entering the background.
- [x] It does nothing under `-ui-testing`, and on the Mac without a Team ID in the running app's signature.
- [x] It reloads timelines only when HealthCore's rule says so, and only after the file was written; on iOS also each time the app becomes active, in case the widget missed a reload (added after the independent review).
- [x] The Today link selects Today unless a form is open, and other URLs behave as before.
- [x] CI's builds and the unit tests pass with no warnings.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/Widgets/WidgetUpdater.swift`, `HealthTrackerWidgetsShared/WidgetSnapshotFile.swift`, small edits to `HealthTrackerApp.swift` and `RootView.swift`.

## Input Dependencies
Tasks 1 to 3.

## Output Artifacts
The file the extension reads.

## Implementation Notes
<details>
Follow `WatchLink` and `ReminderScheduler` for observers. Group saves for 500 ms only while a scene is active. Write atomically, readable after first unlock on iOS. Keep edits to the shared files small: plan 93 touches them. Write a few tests, mostly integration. Test custom logic, critical paths, edge cases, error conditions and integration points. Don't test framework or library behaviour, trivial accessors or static configuration. Combine related scenarios in one test.
</details>
