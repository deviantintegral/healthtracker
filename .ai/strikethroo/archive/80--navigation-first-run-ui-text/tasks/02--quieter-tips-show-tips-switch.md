---
id: 2
group: "first-run"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swiftui
  - xcuitest
complexity_score: 5
execution_profile: "standard-implementation"
---
# Tips without Turn Off Tips, and a Show Tips switch in Settings

## Objective
Remove the Turn Off Tips action from every screen tip, add a Show Tips toggle to Settings > About backed by a new HealthCore rule, update `WelcomeTests`, and check C18's Today layout after plan 69 (plan 80, "Quieter Screen Tips and a Show Tips Switch" and "Today's Connect Apple Health"; findings D6, C18).

## Skills Required
SwiftUI and TipKit with a small HealthCore rule; XCUITest.

## Acceptance Criteria
- [ ] HealthCore `Sources/HealthCore/Onboarding/Onboarding.swift`: `OnboardingRules.tipsTurnedOn(_:) -> OnboardingSettings` sets `tipsOff = false` and leaves `welcomeSeen` and `tipGeneration` unchanged. A test in `Tests/HealthCoreTests/` covers it (off → on, generation kept). `cd Packages/HealthCore && swift test` passes.
- [ ] `HealthTracker/Onboarding/Onboarding.swift`: `turnOnTips()` applies the rule and saves, like `turnOffTips()`.
- [ ] `HealthTracker/Onboarding/ScreenTips.swift`: no tip has `actions`; `turnOffTipsAction`, its id and the action handler in `ScreenTipModifier` are gone. `grep -rn "Turn Off Tips" HealthTracker/` prints nothing.
- [ ] `HealthTracker/Settings/AboutSettingsView.swift`: a `Toggle("Show Tips", …)` with identifier `settings-show-tips`, above Show Welcome and Tips Again, bound to `onboarding?.tipsOn` and calling `turnOnTips()` / `turnOffTips()`. Shown on iOS and macOS.
- [ ] `HealthTrackerUITests/WelcomeTests.swift`: `testTurnOffTips` is replaced by a gate test that launches with `-show-tips YES`, finds Today's tip by its title "Your Day at a Glance", asserts no "Turn Off Tips" button, closes the tip with its close button, opens Settings > About, switches `settings-show-tips` off, closes Settings, selects Log, and finds no "Log a Meal" tip within 5 seconds. `testEvidenceWelcomeAndTips` waits for the tip title instead of the removed button.
- [ ] C18: after merging `main` with plan 69, look at TodayTests' first-run screenshot. If Connect Apple Health (`today-connect-health`) wraps in a half-width column, give it a full-width row under the summary figures; otherwise change nothing and note it for the PR.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
TipKit `Tip`, `popoverTip`; SwiftUI `Toggle`; Swift Testing or XCTest as HealthCore's existing onboarding tests use.

## Input Dependencies
None.

## Output Artifacts
`OnboardingRules.tipsTurnedOn`, `Onboarding.turnOnTips()`, the toggle, updated `WelcomeTests`.

## Implementation Notes
<details>
- Follow the style of the existing `tipsTurnedOff` rule and its test.
- The toggle changes only device-local onboarding state: no undo, no menu command (plan's Plan Clarifications).
- TipKit's close button: on iOS it is a button labelled "Close" (check `app.buttons` in the popover; on macOS too). If its label differs, find it inside the popover by type.
- Under UI testing tips only exist with `-show-tips YES`; turning Show Tips off then sets `tipsOff`, so `showsTips` is false on Log.
- Tests: "write a few tests, mostly integration". Test the custom rule and the user flow, not TipKit itself.
- App code can't be built on Linux; use the Mac VM (`ios --changed`, `macos --changed`).
</details>
