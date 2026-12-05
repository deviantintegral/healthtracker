---
id: 3
group: "app-ui"
dependencies: [1]
status: "pending"
created: 2026-12-04
skills:
  - swiftui
complexity_score: 5
---
# Fresh Start action, confirmation, Settings row and menu

## Objective
Add `DataAction.freshStart`, its confirmation alert and result messages in `BackupFlow`, a Fresh Start row in Settings > Data, and File > Fresh Start… on the Mac with no shortcut.

## Skills Required
SwiftUI alerts and `Commands`.

## Acceptance Criteria
- [ ] Settings > Data has a last "Fresh Start" row with a destructive "Erase…" button (`data-fresh-start`), disabled when there's no food, meal, weight, goal or Active Energy day.
- [ ] File > Fresh Start… follows Restore Previous Data…, with no shortcut, disabled when no window can run it.
- [ ] The alert lists what's erased, mentions the safety copy and Restore Previous Data, adds a Health line on iOS when connected and an iCloud line in `HEALTHTRACKER_CLOUDKIT` builds, and has a destructive "Erase All Data" button.
- [ ] Success posts `.healthTrackerDataRestored` and shows a result message; a failed safety copy says nothing was erased.
- [ ] Previous Data copy mentions Fresh Start.
- [ ] CLAUDE.md records Fresh Start under the no-shortcut exception.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/Backup/BackupFlow.swift`, `DataCommands.swift`, `HealthTracker/Settings/DataSettingsSection.swift`, CLAUDE.md.

## Input Dependencies
Task 1.

## Output Artifacts
The Fresh Start UI.

## Implementation Notes
<details>
Read the presentation state in the body (`.observes`) per issue #34. Read `HealthSyncCoordinator` from the environment only under `#if os(iOS)`. Check the CloudKit compile flag name in `Config/` and `project.yml`. No unit test: the UI test (task 4) covers it.
</details>
