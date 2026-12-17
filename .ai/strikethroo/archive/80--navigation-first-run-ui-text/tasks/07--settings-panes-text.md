---
id: 7
group: "settings-ui"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swiftui
  - xcuitest
complexity_score: 4
execution_profile: "standard-implementation"
---
# Settings panes: Health No data, denied reminders, headers and row label

## Objective
Explain Apple Health's "No data", disable reminders while notifications are denied, drop section headers that repeat the pane title, and rename the "Previous Data" row (plan 80, "Apple Health Pane", "Reminders When Notifications Are Denied", "Settings Headers and Row Label"; findings C19, C20, C21, D17, C22).

## Skills Required
SwiftUI; XCUITest.

## Acceptance Criteria
- [ ] `HealthTracker/Settings/HealthSettingsSection.swift` (iOS): when Active Energy shows "No data from Apple Health", a footnote (`health-no-data-help`, `.font(.footnote)`, secondary) follows that row: "Either nothing is recorded yet, or reading Active Energy is turned off. To check, open the Health app, tap your profile, then Apps > HealthTracker." The section footer becomes "HealthTracker reads weight and Active Energy from Apple Health, and writes the weights and food you log. To stop syncing, turn off HealthTracker’s access in the Health app."
- [ ] `HealthTracker/Settings/RemindersSettingsSection.swift`: while `reminders.authorization == .denied`, each reminder `Toggle` and time `DatePicker` is disabled; values unchanged. Footer: "A reminder is skipped when that meal or the day’s weight is already logged. Reminders are kept on this device only. They pause after \(days) days without opening HealthTracker, and start again when you open it.", with `days` from `ReminderPlanner.windowDays` through `String(localized:)` interpolation.
- [ ] Section headers removed from `UnitsSettingsSection`, `RemindersSettingsSection`, `HealthSettingsSection` (iOS and macOS branches) and `DataSettingsSection`; footers stay.
- [ ] `DataSettingsSection`: the "Previous Data" row title is "Undo Last Restore"; its button text, VoiceOver label ("Restore Previous Data"), detail and identifier are unchanged.
- [ ] `ReminderTests.testSettingsStates`: in the denied and revoked states, `reminder-toggle-*` elements are not enabled and keep their values (`"0"` denied, `"1"` revoked Breakfast). If `HealthUITests`' fakes can reach connected, synced, no Active Energy, assert `health-no-data-help`; otherwise note in the PR that only a screenshot covers it.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftUI `Section`, `.disabled(_:)`, `String(localized:)`.

## Input Dependencies
None.

## Output Artifacts
Updated Settings panes and reminder test assertions.

## Implementation Notes
<details>
- Verified: `ReminderPlanner.windowDays == 7` and the scheduler re-plans on `start()` and `sceneDidBecomeActive()`, so "start again when you open it" is accurate.
- The "No data" condition is the existing one in `statusText` (`category == .activeEnergy, lastSyncDate != nil, activity.isEmpty`); factor it into a computed property used by both the status and the footnote.
- "tap" is fine in iOS-only code (ui-text rule 10).
- Keep text drafts as written; the PR lists them under "Please check".
- Tests: "write a few tests, mostly integration".
- App code can't be built on Linux; use the Mac VM.
</details>
