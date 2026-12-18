---
id: 5
group: "watch-ui"
dependencies: [1]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
complexity_score: 4
execution_profile: "standard-implementation"
---
# Watch: Today gauge and waiting states

## Objective
Draw today's calories as a gauge at the top of Today, and replace the single "Open HealthTracker on your iPhone" view with the two waiting states.

## Skills Required
SwiftUI on watchOS.

## Acceptance Criteria
- [ ] With a goal, Today's top is a circular `Gauge` filled with `WatchComplication(snapshot:).gaugeFraction`, with `shortValue` and `caption` ("left"/"over") in the centre, tinted as the complication widget is when over, and `detail` ("1,180 eaten · 2,000 goal") as one footnote line below. Accessibility label: the complication's `accessibilityLabel`. Identifiers `watch-remaining` (gauge) and `watch-eaten` (footnote) are kept.
- [ ] Without a goal: Eaten stays the prominent figure with the existing "Set a calorie goal on your iPhone to see what's left." line; no gauge.
- [ ] Meals below are unchanged; three pages stay.
- [ ] `OpenOnIPhoneView` shows task 1's state: "Waiting for Your iPhone" with no snapshot (Today, Log, Weight) and "Waiting for Today's Calories" on Today with an earlier day's snapshot, each with its description. Log and Weight keep showing their content with any snapshot.
- [ ] The complication's code comment that cites the Today page's wording is updated; its text is unchanged.
- [ ] `scripts/mac-vm/run.sh build` passes with no warnings (or exits 75; then CI).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTrackerWatch/TodayGlance.swift`, `HealthTrackerWatchApp.swift` (`OpenOnIPhoneView`), `FoodLogPage.swift`, `WeightLogView.swift`, `HealthCore/Watch/WatchComplication.swift` (comment only). Follow `docs/ui-text.md` rules 2, 7 and 8.

## Input Dependencies
Task 1 (the glance state rule).

## Output Artifacts
The new Today glance and waiting states.

## Implementation Notes
<details>
- Look at `HealthTrackerWatchWidgets/CaloriesWidget.swift` for how the circular complication draws the gauge and its over tint; match it in the app (`.gaugeStyle(.accessoryCircularCapacity)` or `.circular` at a size readable in-app).
- Keep `TimelineView(.everyMinute)` so the state flips at midnight.
- Check the centre text at the largest accessibility size; allow `minimumScaleFactor` rather than clipping.
</details>
