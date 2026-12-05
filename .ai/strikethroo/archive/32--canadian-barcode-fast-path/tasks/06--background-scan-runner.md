---
id: 6
group: "app"
dependencies: [3]
status: "completed"
created: 2026-12-05
skills:
  - swiftui
  - background-tasks
complexity_score: 5
---
# Background scan runner

## Objective
Run queued PendingScans on the capturing device: in the foreground, and on iOS as a background task when the app leaves the foreground. Write results to the PendingScan and post a local notification on iOS when one finishes.

## Skills Required
swiftui, background-tasks

## Acceptance Criteria
- [ ] A waiting scan from this device runs once and ends ready or failed; a scanning state left by a killed run is retried.
- [ ] The stubbed scanner drives it in UI tests.
- [ ] Builds on the Mac VM.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
LabelScanService, the app lifecycle, BackgroundTasks, UserNotifications.

## Input Dependencies
Task 3.

## Output Artifacts
The pending scan runner.

## Implementation Notes
<details>

The device ID is a UUID kept in device-local UserDefaults. Background running is unverified on a real iPhone.

Test philosophy (copied from task generation): write a few tests, mostly integration. Test custom business logic, critical workflows, data transformations, edge cases in core functionality and integration points. Don't test framework behaviour, trivial getters/setters, static configuration or simple CRUD.
</details>
