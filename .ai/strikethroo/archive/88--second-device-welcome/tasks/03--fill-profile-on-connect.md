---
id: 3
group: "app"
dependencies: [2]
status: "completed"
created: 2026-12-22
skills:
  - swiftui
complexity_score: 3
execution_profile: "standard-implementation"
---
# Fill the profile when connecting Apple Health

## Objective
Connecting Apple Health in the welcome fills the profile's empty fields.

## Skills Required
SwiftUI, and the app's undoable edits.

## Acceptance Criteria
- [x] After Connect Apple Health in the welcome, empty birth date, sex and height come from Health; saved values stay.
- [x] Nothing is written when Health has no values or access was refused.
- [x] It's one undoable edit named Update Profile, and `scripts/mac-vm/run.sh build` has no warnings.

## Technical Requirements
`HealthSyncCoordinator.readProfile()`, `BodyProfile.filling(from:)`, `UserProfile.update` inside `ModelContext.edit(undoManager:_:)`.

## Input Dependencies
Task 2, which edits the same view.

## Output Artifacts
A Health profile in the fake gateway for UI tests, for task 4.

## Implementation Notes
<details>
- In `WelcomeView.connectHealth()`, after `connect()` and while the progress still shows, call `readProfile()` and, if it returns a value, fill. Then move on.
- Don't duplicate the edit from `ProfileSettingsSection.fillFromHealth`: share one small function.
- The `-fake-health` gateway in `HealthSyncCoordinator.make` has an empty profile. Give it a realistic one with `setProfile` only when a UI test asks with a launch argument, so existing tests don't change.
</details>
