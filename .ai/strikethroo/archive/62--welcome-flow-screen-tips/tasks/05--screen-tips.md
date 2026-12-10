---
id: 5
group: "onboarding-app"
dependencies: [2]
status: "completed"
created: 2026-12-09
skills:
  - swiftui
  - tipkit
complexity_score: 4
execution_profile: "standard-implementation"
---
# TipKit screen tips on Today, Log, Foods, Weight and Trends

## Objective
Add one TipKit popover tip per screen on its key control, with a Turn Off Tips action, shown only while tips are on (plan 62, "Screen Tips").

## Skills Required
SwiftUI and TipKit.

## Acceptance Criteria
- [x] `HealthTracker/Onboarding/ScreenTips.swift` defines five `Tip` types (Today, Log, Foods, Weight, Trends) with the plan's draft titles and messages, a "Turn Off Tips" action (id `turn-off-tips`), and an `id` that includes the tip generation (for example `"today-tip-\(generation)"`).
- [x] A `.screenTip(_:)` view modifier reads `Onboarding` from the environment, attaches `.popoverTip` only while `onboarding.tipsOn`, and on Turn Off Tips calls `onboarding.turnOffTips()` and invalidates the tip (`.tipClosed`).
- [x] Anchors: Today's Calories Remaining figure (`today-remaining`), Log's New Meal (`add-meal`), Foods' Scan Food (`scan-food`), Weight's New Weight Entry (`add-weight`), Trends' range picker (`trends-range`). No tip in Settings, Siri or the scan sheet.
- [x] Tip text follows `docs/ui-text.md` (title case titles, sentence case messages, glossary terms).
- [x] Without TipKit configured (UI tests without `-show-tips`), the screens behave as before.
- [ ] Builds warning-free on iOS and macOS (Mac VM or CI).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`import TipKit`; `popoverTip(_:arrowEdge:action:)`. Tips are structs whose stored generation is set from `onboarding.tipGeneration`.

## Input Dependencies
Task 2's `Onboarding` (`tipsOn`, `tipGeneration`, `turnOffTips()`) and TipKit configuration.

## Output Artifacts
Five tips and `.screenTip` on five screens. Task 6 tests Today's tip.

## Implementation Notes
<details>
- Draft text:
  - Today: "Your Day at a Glance" / "Calories Remaining is your daily goal, minus what you’ve eaten, plus any Active Energy from Apple Health."
  - Log: "Log a Meal" / "Add a meal, then add foods to it. Your recent foods and favourites are at the top of Add Food."
  - Foods: "Scan a Food" / "Scan a barcode, or take photos of a nutrition label, to add a food without typing."
  - Weight: "Log Your Weight" / "Weigh in regularly. Trends smooths the ups and downs into your weight trend."
  - Trends: "Choose a Range" / "See your calories and weight over a week, a month or longer."
- Files: `HealthTracker/Today/TodayView.swift` (`remainingFigure`, `today-remaining`), `HealthTracker/Log/LogView.swift` (`add-meal`), `HealthTracker/Foods/FoodsView.swift` (`scan-food`), `HealthTracker/Weight/WeightView.swift` (`add-weight`), `HealthTracker/Trends/TrendsView.swift` (`trends-range`).
- Apply the modifier to the button or picker inside a `ToolbarItem`, not to the `ToolbarItem`.
- Read `Onboarding` as an optional environment value so previews without one don't crash (the codebase does this for `HealthSyncCoordinator`).
- If Trends' range picker shows no popover on a platform (for example a segmented picker in a toolbar), anchor the Trends tip to the picker's container instead and say so in your report.
</details>
