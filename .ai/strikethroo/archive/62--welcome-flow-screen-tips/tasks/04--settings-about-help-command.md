---
id: 4
group: "onboarding-app"
dependencies: [3]
status: "completed"
created: 2026-12-09
skills:
  - swiftui
complexity_score: 3
execution_profile: "standard-implementation"
---
# Settings > About disclaimer and Show Welcome and Tips Again command

## Objective
Keep the disclaimer reachable in Settings > About and add Show Welcome and Tips Again there and in the Help menu (plan 62, "Settings and Help Menu").

## Skills Required
SwiftUI settings forms and `Commands`.

## Acceptance Criteria
- [x] `GeneralSettingsSection`'s About section shows the shared `MedicalDisclaimer` text as its footer (`settings-disclaimer`) and a "Show Welcome and Tips Again" button (`settings-show-welcome`), on iPhone, iPad and the Mac's General tab.
- [x] The button calls `onboarding.showWelcomeAndTipsAgain()`. On iOS the Settings sheet then dismisses itself so RootView can present the welcome, as it does for a tapped reminder.
- [x] New `WelcomeCommands` (in `HealthTracker/Onboarding/`) adds Help > "Show Welcome and Tips Again" with no keyboard shortcut, on macOS and iOS (iPad menu bar), registered in `HealthTrackerApp`'s `.commands`. It only sets the request; the frontmost window claims it.
- [x] CLAUDE.md's Mac-assed exceptions gain: "Recorded exception: Help > Show Welcome and Tips Again has no shortcut, because Help items conventionally have none."
- [ ] Builds warning-free on iOS and macOS (Mac VM or CI). UNVERIFIED: written on Linux, not built.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftUI `CommandGroup(after: .help)`. Works with multiple windows (task 3's claim).

## Input Dependencies
Tasks 2 and 3 (`Onboarding`, `MedicalDisclaimer`, RootView claim).

## Output Artifacts
Settings About changes, `WelcomeCommands`, the CLAUDE.md exception. Task 6 tests the Settings button.

## Implementation Notes
<details>
- Read `HealthTracker/Settings/SettingsView.swift` (`GeneralSettingsSection`, iOS `closeForTappedReminder`) and `FoodDataSourcesCommands` in `HealthTracker/Foods/ReferenceFoods.swift`.
- On iOS, simplest: `SettingsView` observes `onboarding.welcomeRequested` and dismisses itself when it becomes true, alongside `closeForTappedReminder`.
- On macOS the Settings window stays open; the welcome appears in the main window when it becomes frontmost (as the plan says).
- No ellipsis on the button: it acts at once (`docs/ui-text.md` rule 3).
</details>
