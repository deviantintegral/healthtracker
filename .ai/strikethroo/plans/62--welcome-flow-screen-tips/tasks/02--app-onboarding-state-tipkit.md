---
id: 2
group: "onboarding-app"
dependencies: [1]
status: "completed"
created: 2026-12-09
skills:
  - swiftui
  - tipkit
complexity_score: 4
execution_profile: "standard-implementation"
---
# App onboarding state, TipKit setup and UI test overrides

## Objective
Add the app's shared `Onboarding` observable (plan 62, "Onboarding State in the App"): device-local storage of `OnboardingSettings` in `UserDefaults`, the welcome request that one window claims, the actions (finish, turn off tips, show again), TipKit configuration at launch, and the UI test overrides that keep every existing UI test free of the welcome and tips.

## Skills Required
SwiftUI app plumbing (Observation, environment), TipKit configuration.

## Acceptance Criteria
- [x] New folder `HealthTracker/Onboarding/` with `Onboarding.swift`: an `@MainActor @Observable final class Onboarding` holding the settings, loading and saving JSON under a new `PreferenceKey.onboarding` (`"onboarding"`), with `tipsOn`, `tipGeneration`, `welcomeRequested`, `claimWelcome() -> Bool`, `finishWelcome(showTips:)`, `turnOffTips()`, `showWelcomeAndTipsAgain()`, each applying the HealthCore rule (task 1) and saving.
- [x] `PreferenceKey.resetForUITesting()` also removes `onboarding`. The key is not mirrored by `PreferenceMirror` and not in `HealthBackup` (grep confirms).
- [x] `HealthTrackerApp.init` creates one `Onboarding` (UI test overrides from `-show-welcome` / `-show-tips` when `-ui-testing` is present; otherwise the stored value, a missing value meaning a fresh state) and injects it with `.environment(onboarding)` into `RootView` and the macOS `Settings` scene.
- [x] `Tips.configure([.displayFrequency(.immediate)])` runs at launch with the default (device-local) datastore, except under `-ui-testing` without `-show-tips`; with `-show-tips` it also calls `Tips.showAllTipsForTesting()`. A configuration error is ignored with a comment saying why.
- [x] Without `-show-welcome`, a UI test launch has `welcomeRequested == false` and tips off, so no existing UI test sees a sheet or popover.
- [x] `.github/scripts/ui-test-selection.sh` gains `HealthTracker/Onboarding/ WelcomeTests` in `gate_map`, following the file's order rules. (`--check` reports the class missing until task 6 adds it; task 6 rechecks.)
- [x] `project.yml` needs no change unless the app target lists frameworks explicitly (TipKit is a system framework imported in Swift; check, and only add it if required).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`import TipKit` (Apple framework; no new dependency). `@Observable` from Observation. Must compile warning-free on iOS 27 and macOS 27 (CI fails on any warning). App code can't be built on Linux: say so in your report.

## Input Dependencies
Task 1's `OnboardingSettings` and `OnboardingRules`.

## Output Artifacts
`Onboarding` in the environment of every window and the Mac Settings scene, plus a static shared reference for `Commands`; `PreferenceKey.onboarding`; the gate map entry. Tasks 3, 4 and 5 use them.

## Implementation Notes
<details>
- Read `HealthTracker/App/HealthTrackerApp.swift`, `HealthTracker/App/AppStore.swift` (`uiTestingArgument`), `HealthTracker/Shared/Units.swift` (`PreferenceKey`), `HealthTracker/Reminders/ReminderScheduler.swift` (how `ReminderSettings` JSON is loaded and saved from `UserDefaults`) and `ReminderRouting.swift` (an `@Observable` shared router injected into windows) before writing.
- Launch arguments are `-key value` pairs (see `HealthTrackerUITests/UITestSupport.swift`), so `-show-welcome YES` lands in the argument domain: `UserDefaults.standard.bool(forKey: "show-welcome")` reads it. Check how the app reads its other UI test arguments (grep `seedSampleDataArgument`, `-open-reminder`) and follow that.
- Under UI testing, don't save the override at launch; actions during a test may save normally (the next launch resets it).
- `claimWelcome()` returns true and clears `welcomeRequested` the first time; RootView (task 3) calls it only when the window can present.
- `showWelcomeAndTipsAgain()` applies `OnboardingRules.shownAgain` and sets `welcomeRequested = true`.
- The new folder is in the iOS/macOS app target only (check `project.yml` sources; the watch target must not include it).
- Doc comments explain why: device-local, not synced, not backed up; UI tests skip it.
</details>
