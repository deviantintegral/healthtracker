---
id: 8
group: "app-settings"
dependencies: [3, 6, 7]
status: "completed"
created: 2026-12-09
skills:
  - swiftui
  - healthkit
complexity_score: 4
execution_profile: "standard-implementation"
---
# Settings: Profile section with Fill from Health

## Objective
Add a Profile section (birth date, sex, height) to the General Settings tab after Weight Goal, with Fill from Health on iOS when Health is connected.

## Skills Required
SwiftUI; the app's HealthSync integration under `#if os(iOS)`.

## Acceptance Criteria
- [ ] Birth date (unset until chosen), sex (Female, Male, Not Set), height in cm when the weight unit is kg, ft + in when lb, stored in cm. Edits go through `UserProfile.update` in `edit(undoManager:)` named "Update Profile", saving like the Weight Goal fields.
- [ ] On iOS with Health connected, Fill from Health reads task 6's profile and fills only empty fields in one undoable edit; it never overwrites typed values or writes to Health. HealthSync is imported only under `#if os(iOS)`.
- [ ] Accessibility identifiers for task 11.
- [ ] Mac VM: `scripts/mac-vm/run.sh build` passes (or exit 75 noted).

## Technical Requirements
`HealthTracker/Settings/` (new `ProfileSettingsSection.swift`, `SettingsView.swift`), `HealthTracker/Settings/HealthSettingsSection.swift` and `HealthTracker/Health/` for how the app reaches HealthSync.

## Input Dependencies
Tasks 3, 6, 7.

## Output Artifacts
Profile UI for task 11.

## Implementation Notes
<details>
- Put ft+in ↔ cm conversion in HealthCore with a test if it's more than a one-liner (look for existing unit helpers in HealthCore's `Settings/`).
</details>
