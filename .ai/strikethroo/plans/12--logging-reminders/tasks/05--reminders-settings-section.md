---
id: 5
group: "app"
dependencies: [3]
status: "pending"
created: 2026-12-04
skills:
  - swiftui
complexity_score: 4
---
# Settings > Reminders section (iOS)

## Objective
A Reminders section in the iOS Settings sheet: a switch per reminder, a time picker when on, and the denied or revoked message with an Open Settings button.

## Skills Required
SwiftUI forms.

## Acceptance Criteria
- [ ] `HealthTracker/Settings/RemindersSettingsSection.swift`, iOS only, in `SettingsView`'s iOS form; not on macOS.
- [ ] Breakfast, Lunch, Dinner and Weight rows: a switch and, when on, an hour-and-minute picker in the locale's format.
- [ ] Denied or revoked permission shows a clear message and an Open Settings button (like the camera message in `Foods/FoodForm.swift`); switches keep their values when revoked.
- [ ] A footer explains the skip rule, device-only storage and the 7-day limit.
- [ ] Controls have VoiceOver labels; nothing relies on colour.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Reads `ReminderScheduler` from the environment.

## Input Dependencies
Task 3.

## Output Artifacts
The screen captured by task 6.

## Implementation Notes
<details>
No unit tests: plain form UI, covered by task 6's UI tests.
</details>
