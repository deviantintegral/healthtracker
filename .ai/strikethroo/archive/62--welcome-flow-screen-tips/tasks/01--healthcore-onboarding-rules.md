---
id: 1
group: "onboarding-rules"
dependencies: []
status: "completed"
created: 2026-12-09
skills:
  - swift
  - swift-testing
complexity_score: 3
execution_profile: "standard-implementation"
---
# HealthCore onboarding rules and Linux tests

## Objective
Add the pure onboarding rules to HealthCore (plan 62, "HealthCore Onboarding Rules"): the stored settings value, the welcome steps, and every decision (show the welcome, tips on, steps and next step, finish, turn off tips, show again, UI test launch overrides), tested on Linux.

## Skills Required
Swift (Foundation only) and Swift Testing.

## Acceptance Criteria
- [x] `Packages/HealthCore/Sources/HealthCore/Onboarding/` holds `OnboardingSettings`, `WelcomeStep` and `OnboardingRules`, all `public`, Foundation-only.
- [x] `OnboardingSettings` (`Codable`, `Equatable`, `Sendable`): `welcomeSeen`, `tipsOff`, `tipGeneration`; decoding `{}` or a partial object gives the defaults for missing keys (false, false, 0).
- [x] Rules cover: show welcome at launch, tips on, steps for a device (`appleHealth` only when Health is available and not connected), next step (nil after the last), finish (with the Show Tips toggle value), turn off tips, show welcome and tips again (not seen, tips on, generation + 1), and the UI test launch state (stored ignored; seen + tips off by default; `showWelcome` makes it unseen; `showTips` turns tips on).
- [x] Tests in `Packages/HealthCore/Tests/HealthCoreTests/OnboardingRulesTests.swift` cover each rule, partial decoding and a round trip.
- [x] `cd Packages/HealthCore && swift test --filter Onboarding` passes, and the full `swift test` passes with no new warnings.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Foundation only (CLAUDE.md: HealthCore builds on Linux). No `ProcessInfo` reads: the UI test arguments come in as Bool parameters.

## Input Dependencies
None.

## Output Artifacts
The public HealthCore API used by task 2 (`OnboardingSettings`, `WelcomeStep`, `OnboardingRules`).

## Implementation Notes
<details>
Look at `Sources/HealthCore/Reminders/Reminders.swift` (`ReminderSettings`) for the style of a device-local settings value stored as JSON, and `Sources/HealthCore/Settings/PreferenceSyncRule.swift` for a pure rule enum. Follow the existing doc-comment style (explain why, plainly).

Suggested shape (adjust names if they read better, but keep them documented):

- `public struct OnboardingSettings: Codable, Equatable, Sendable` with `welcomeSeen = false`, `tipsOff = false`, `tipGeneration = 0`, a public memberwise init with defaults, and a custom `init(from:)` using `decodeIfPresent` for each key.
- `public enum WelcomeStep: String, CaseIterable, Sendable { intro, appleHealth, units, weightGoal }`.
- `public enum OnboardingRules` with static functions:
  - `showsWelcome(_:) -> Bool`
  - `tipsOn(_:) -> Bool`
  - `steps(healthAvailable:healthConnected:) -> [WelcomeStep]`
  - `step(after:in:) -> WelcomeStep?`
  - `finished(_:showTips:) -> OnboardingSettings` (seen; `tipsOff = !showTips`; the welcome's toggle starts from the current tips state)
  - `tipsTurnedOff(_:) -> OnboardingSettings`
  - `shownAgain(_:) -> OnboardingSettings` (welcomeSeen false, tipsOff false, tipGeneration + 1)
  - `uiTestLaunch(showWelcome:showTips:) -> OnboardingSettings` (welcomeSeen = !showWelcome, tipsOff = !showTips, tipGeneration 0)

Test philosophy: write a few tests, mostly integration. Test custom business logic, edge cases and error conditions in core functionality; do not test trivial getters/setters, static configuration or framework behaviour. Combine related scenarios in one test where it reads well. Use Swift Testing (`import Testing`, `@Test`, `#expect`) like the other HealthCore tests.
</details>
