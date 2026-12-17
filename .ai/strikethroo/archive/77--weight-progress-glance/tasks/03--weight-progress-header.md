---
id: 3
group: "weight-screen"
dependencies: [1]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
  - xcuitest
complexity_score: 6
complexity_notes: "One view plus its gate and evidence tests on two platforms; the Settings-opening path reuses Today's existing pattern, so it is kept as one task rather than split into view and tests."
execution_profile: "standard-implementation"
---
# Weight tab progress header

## Objective
Replace the Weight tab's "Goal Weight" row with a progress header (trend weight, goal, start-to-goal bar, progress line, change line) that opens Settings > My Goals, show the trend weight alone with Set a Goal when there is no goal, and make the Trends goal footer show the progress line with the trend.

## Skills Required
SwiftUI (iOS and macOS) and XCUITest.

## Acceptance Criteria
- [ ] With a goal and weigh-ins, the Weight list's first row shows: "Trend Weight" caption, trend weight large with monospaced digits, "Goal 75.0 kg"; a single-tint linear bar at `progressFraction`, labelled with start and goal weights; the progress line without the trend; the change line. Reached: full bar and "Goal Reached". Goal but no trend: goal plus "Log your weight to see your progress.", no bar.
- [ ] Without a goal but with weigh-ins: trend weight and a Set a Goal button (`weight.setGoal`). No weigh-ins: no header.
- [ ] Tapping the header (with a goal) or Set a Goal opens Settings on My Goals: iOS/iPadOS a `SettingsView(initialPane: .myGoals)` sheet through the view's single `.sheet(item:)` (keep `.observes(sheet == nil)`); macOS `SettingsSelection.pane = .myGoals` + `openSettings`. On macOS it's a borderless button in a `.selectionDisabled()` row, so a click doesn't select.
- [ ] Layout stacks vertically when side-by-side doesn't fit (`ViewThatFits`), readable at accessibility sizes.
- [ ] VoiceOver: one button element; label trend weight and goal; value the spoken progress and change lines and the bar's percentage; hint "Opens My Goals in Settings.".
- [ ] Identifiers: `weight.goalHeader` (with goal), `weight.trendHeader` (no goal), `weight.trendValue`, `weight.goalProgressBar`, `weight.setGoal`.
- [ ] The Trends weight card's goal footer (`trends.weightGoalSummary`) shows "Trend 79.6 kg · 4.6 kg to go · …".
- [ ] `WeightGoalTests` gate test: with the `full` seed, the header shows the trend value, goal, bar, progress and change lines, and tapping it opens My Goals (iOS sheet; macOS Settings window, closed with `closeSettings`). A no-goal check uses the Trends seed. Evidence test `testEvidenceWeightHeader…`: with goal, reached, no goal; light, dark (`setAppearance(_:in:)`, one launch per seed) and larger text.
- [ ] `scripts/mac-vm/run.sh build` reports no warnings; `run.sh ios --changed` and `macos --changed` pass (or exit 75).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Files: `HealthTracker/Weight/WeightView.swift`, `HealthTracker/Shared/WeightGoalDisplay.swift` (split the Trends footer form from the new Weight header view), `HealthTracker/Trends/TrendCards.swift` (footer only), `HealthTrackerUITests/WeightGoalTests.swift`.
- Read goal data only through `WeightGoalStatus.load`; keep the whole status (for `trendKilograms` without a goal), not only `.summary`. The existing `goalKey` already watches weights and goals.

## Input Dependencies
Task 1: `WeightGoalSummary` fields and `WeightGoalText` options.

## Output Artifacts
The Weight header and its tests; Trends footer with trend.

## Implementation Notes
<details>
<summary>Guidance</summary>

- Follow `TodayView.openSettings()` and its `TodaySheet.goals` case for opening Settings on each platform; on macOS the view needs `@Environment(\.openSettings)` and `@Environment(SettingsSelection.self)`.
- `WeightView` currently has `sheet: WeightSheet?` with `.new` and `.edit`; add a `.goals` case (iOS only), keeping one `.sheet(item:)` (nested sheets don't present reliably on macOS, issue #34 rule in CLAUDE.md).
- Use `ProgressView(value:)` with `.progressViewStyle(.linear)` or `Gauge` with `.linearCapacity`; hide its own accessibility element and fold the percentage into the header's value.
- Plan 79 may move `WeightGoalHeader` within the Trends card; change only its content here.
- Seeds: `HealthTracker/App/UITestSeed+WeightGoal.swift` (`full`, `reached`); Trends seed for weigh-ins without goal (see `TrendsTests` launch arguments).
- UI test rules: an evidence test only takes screenshots and is named `testEvidence…`; switch colour scheme in place with `setAppearance(_:in:)`; larger text keeps its `-UIPreferredContentSizeCategoryName` launch argument.
- Test philosophy: write a few tests, mostly integration. Test critical user workflows; don't test framework behaviour.
</details>
