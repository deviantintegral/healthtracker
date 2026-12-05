---
id: 3
group: "settings-ui"
dependencies: [1, 2]
status: "completed"
created: 2026-12-05
skills:
  - swiftui
complexity_score: 5
---
# Developer settings section

## Objective
Add `DeveloperSettingsSection` (compiled only under `DEBUG && !HEALTHTRACKER_CLOUDKIT`), last in Settings on iOS and in the Mac's Data tab, with one row "Sample Data" and a "Fill…" button (`developer-fill-sample-data`) behind a destructive confirmation, and document it in the README.

## Skills Required
SwiftUI.

## Acceptance Criteria
- [ ] Confirming runs, in order: (iOS) `HealthSyncCoordinator.disconnect()`; `BackupService.freshStart(removingHealthSamples: false)`; `DemoData.seed` in a fresh context with one save. A failed safety copy stops before data changes.
- [ ] Afterwards it posts `.healthTrackerDataRestored` and shows a done message with the way back (Fresh Start, Restore Previous Data, reconnect Health).
- [ ] The section and both call sites sit inside `#if DEBUG && !HEALTHTRACKER_CLOUDKIT`.
- [ ] README has a short "Sample data for demos" note.
- [ ] The app builds without warnings on the Mac VM or CI.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
New `HealthTracker/Settings/DeveloperSettingsSection.swift`, `HealthTracker/Settings/SettingsView.swift`, `README.md`.

## Input Dependencies
Tasks 1 and 2.

## Output Artifacts
The developer option.

## Implementation Notes
<details>
Self-contained view: its own alert state and a service created off the main actor, like `BackupFlow.service()`. Save the main context first so the safety copy has pending edits.
</details>
