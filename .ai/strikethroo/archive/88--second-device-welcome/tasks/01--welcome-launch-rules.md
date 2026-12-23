---
id: 1
group: "rules"
dependencies: []
status: "completed"
created: 2026-12-22
skills:
  - swift
  - swiftdata
complexity_score: 4
execution_profile: "standard-implementation"
---
# Welcome launch rule and user data check

## Objective
Decide in HealthCore what a launch shows, and tell in HealthStore whether the user's data exists.

## Skills Required
Swift with Swift Testing; SwiftData fetches.

## Acceptance Criteria
- [x] `OnboardingRules` returns full welcome, check iCloud, Apple Health only, or nothing for every path in the plan's diagram.
- [x] `swift test` in `Packages/HealthCore` passes on Linux with a test for each path.
- [x] HealthStore's helper is false for an empty store and for one with only a `Food`, and true with any one of `UserProfile`, `WeightGoal`, `CalorieGoal`, `WeightEntry`, `FoodEntry`; `scripts/mac-vm/run.sh packages` passes.

## Technical Requirements
HealthCore stays Foundation-only. HealthStore never imports UI frameworks. No schema change.

## Input Dependencies
None.

## Output Artifacts
The rule and its input type for task 2; the helper for task 2.

## Implementation Notes
<details>
Add to `Packages/HealthCore/Sources/HealthCore/Onboarding/Onboarding.swift`:

- `enum WelcomeLaunch { case none, checkingICloud, appleHealthOnly, full }`
- `enum ICloudAccount { case unknown, available, unavailable }`
- `struct WelcomeLaunchFacts` with `syncs: Bool`, `account`, `importFinished: Bool`, `hasUserData: Bool`, `stoppedWaiting: Bool` (time ran out or Set Up Now), `healthAvailable: Bool`, `healthConnected: Bool`.
- `OnboardingRules.launch(_ settings:, facts:) -> WelcomeLaunch`, in this order: welcome seen gives `none`; `tipGeneration > 0` (Show Welcome and Tips Again) gives `full`; not `syncs` gives `full`; `stoppedWaiting` with no data gives `full`; `hasUserData` gives `appleHealthOnly` when Health is available and not connected, else `none`; account `unavailable` or `importFinished` gives `full`; otherwise `checkingICloud`. `hasUserData` wins over `stoppedWaiting`.

Keep `showsWelcome` only if something still uses it when task 2 is done. Tests go in `OnboardingRulesTests`. Test philosophy: a few tests, mostly of the decision; no tests of getters or the framework.

The HealthStore helper is a static function taking a `ModelContext`, using `fetchLimit = 1` counts. Put it in its own small file with a Swift Testing test on an in-memory container.
</details>
