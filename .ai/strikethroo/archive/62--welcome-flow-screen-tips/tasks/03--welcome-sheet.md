---
id: 3
group: "onboarding-app"
dependencies: [2]
status: "completed"
created: 2026-12-09
skills:
  - swiftui
complexity_score: 5
execution_profile: "standard-implementation"
---
# Welcome sheet and its presentation from RootView

## Objective
Build `WelcomeView` (intro, privacy, disclaimer, Show Tips toggle, Get Started; then Apple Health on iOS when available and not connected, Units, Weight Goal) and present it from `RootView` in one window when the welcome is requested (plan 62, "Welcome Sheet").

## Skills Required
SwiftUI views, sheets and navigation.

## Acceptance Criteria
- [x] `HealthTracker/Onboarding/WelcomeView.swift` with the pages and text in the plan; the steps come from `OnboardingRules.steps(...)` and `step(after:in:)`.
- [x] The Units step embeds the existing `UnitsSettingsSection`; the Weight Goal step embeds the existing `WeightGoalSettingsSection(status:)` and `ProfileSettingsSection` in a `Form` (no duplicated settings code). The Apple Health step calls `HealthSyncCoordinator.connect()` (iOS only) and moves on whatever the result.
- [x] Skip Setup (toolbar cancellation slot) on the steps after the intro closes the welcome; Done on the last step closes it; any dismissal (swipe, Escape) calls `onboarding.finishWelcome(showTips:)` exactly once.
- [x] A shared `MedicalDisclaimer` (one localized text) is used by the welcome and by Settings (task 4).
- [x] Privacy wording differs by `#if HEALTHTRACKER_CLOUDKIT` (iCloud mentioned only in iCloud builds).
- [x] `RootView` presents the sheet when `onboarding.welcomeRequested` and the window can claim it: frontmost, no opened backup or recipe or Siri New Food waiting, and on iOS no pending reminder, `!settingsShown` and `reminderRouter.openSettingsSheets == 0`. It re-checks on appear and whenever those values change.
- [x] Accessibility identifiers: `welcome-sheet`, `welcome-get-started`, `welcome-show-tips`, `welcome-disclaimer`, `welcome-connect-health`, `welcome-not-now`, `welcome-continue`, `welcome-done`, `welcome-skip-setup`.
- [x] Every string follows `docs/ui-text.md` (title case buttons and titles, sentence case descriptions, Canadian English, glossary terms, device-neutral wording in shared code).
- [x] Builds warning-free on iOS and macOS (verified on a Mac VM or CI; can't be built on Linux). NOT verified here: written on Linux, awaiting Mac VM or CI.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftUI; a sheet on `RootView`'s content; on macOS give the sheet a frame (about 520 × 600) so the Weight Goal form fits; on iOS the standard large sheet. `NavigationStack` with a path of `WelcomeStep`.

## Input Dependencies
Task 2's `Onboarding` in the environment; task 1's rules.

## Output Artifacts
`WelcomeView`, `MedicalDisclaimer`, RootView presentation. Tasks 4 and 6 rely on the identifiers.

## Implementation Notes
<details>
- Read `HealthTracker/App/RootView.swift` (`claimSiriRequest`, `openTappedReminder`, `canPresentOpenedFile`, `settingsShown`), `HealthTracker/Settings/SettingsView.swift`, `UnitsSettingsSection.swift`, `WeightGoalSettingsSection.swift`, `ProfileSettingsSection.swift`, `HealthSettingsSection.swift`, and `ConnectHealthPrompt` in `HealthTracker/Today/TodayView.swift`.
- `WeightGoalSettingsSection` needs a `Binding<WeightGoalStatus?>`: hold a `@State` in the step, as `GeneralSettingsSection` does.
- Page 1 (draft, keep it short):
  - Title "Welcome to HealthTracker".
  - Three short points with SF Symbols: "Log what you eat and what you weigh." / "See your trends and set goals." / privacy: iCloud build "Your data stays on your devices and in your own iCloud account. There are no accounts and no servers." Other builds: "Your data stays on this device. There are no accounts and no servers."
  - Disclaimer (exact draft): "HealthTracker isn’t a doctor and doesn’t give medical advice. Its numbers, including calorie and weight goal recommendations, are estimates. Talk to a health professional before you change how you eat, especially before you set a weight goal."
  - Toggle "Show Tips" (`welcome-show-tips`), starting from `onboarding.tipsOn`.
  - Button "Get Started" (`welcome-get-started`, prominent, default action).
- Apple Health page: title "Apple Health"; text "HealthTracker can read your weight and Active Energy from Apple Health, and write the weights and food you log."; buttons "Connect Apple Health" (`welcome-connect-health`) and "Not Now" (`welcome-not-now`).
- Units page: title "Units", `Form { UnitsSettingsSection() }`, button "Continue" (`welcome-continue`).
- Weight Goal page: title "Weight Goal", description "Set a goal weight to get a recommended daily goal. You can change it later in Settings.", `Form { WeightGoalSettingsSection(status: $status); ProfileSettingsSection() }`, button "Done" (`welcome-done`).
- Record the finish once, from the sheet's `onDismiss` (or a guarded `onDisappear`), so Skip Setup, Done and swipe all count.
- RootView's `isFrontmost` is already `appearsActive` on macOS and `scenePhase == .active` on iOS.
- Let the sheet dismiss normally so the Weight Goal section's save-on-disappear runs.
</details>
