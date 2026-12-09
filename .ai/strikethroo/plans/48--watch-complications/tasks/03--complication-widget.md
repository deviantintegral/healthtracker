---
id: 3
group: "watch-widget"
dependencies: [1, 2]
status: "completed"
created: 2026-12-09
skills:
  - swiftui
  - widgetkit
complexity_score: 5
execution_profile: "standard-implementation"
---
# The calories complication widget

## Objective
Implement the one WidgetKit widget in `HealthTrackerWatchWidgets` with the `.accessoryCircular`, `.accessoryRectangular`, `.accessoryInline` and `.accessoryCorner` families, drawing `WatchComplication` from the App Group snapshot, with a `widgetURL` that opens the watch app's Today page.

## Skills Required
SwiftUI and WidgetKit on watchOS.

## Acceptance Criteria
- [ ] A `TimelineProvider` whose `placeholder`, `getSnapshot` and `getTimeline` read `WatchSnapshotFile.load()` and return one entry with the `.never` policy (the watch app reloads timelines); a missing or unreadable file shows "—" (`WatchComplication(snapshot: nil)`).
- [ ] Circular: a `Gauge` of eaten against the goal with the short remaining figure in the middle (`.accessoryCircularCapacity`); without a goal, the eaten figure without a filled ring; "—" with no data.
- [ ] Rectangular: "Left 820 kcal" headline (label and value), then eaten and goal; eaten only without a goal.
- [ ] Inline: `WatchComplication.inline` ("820 kcal left").
- [ ] Corner: the gauge (`widgetLabel` with a `Gauge`) and the number.
- [ ] Over the goal reads clearly (label "Over"); reads in full colour and tinted (`widgetAccentable` where it helps).
- [ ] Each family has an accessibility label from `WatchComplication.accessibilityLabel`.
- [ ] `.widgetURL(WatchSnapshotFile.todayURL)`; configuration display name "Calories" and a description per `docs/ui-text.md`.
- [ ] Previews, if added, compile warning-free.
- [ ] `scripts/mac-vm/run.sh build` passes with no warnings (exit 75: record and move on).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Files under `HealthTrackerWatchWidgets/` (created by task 2). Imports: SwiftUI, WidgetKit, HealthCore only.
- Use `.containerBackground(.fill.tertiary, for: .widget)`.
- Swift 6 strict concurrency: the provider and entry must be `Sendable`-clean.

## Input Dependencies
Task 1 (`WatchComplication`), task 2 (target, `WatchSnapshotFile`, URL constant, placeholder bundle).

## Output Artifacts
The working complication, replacing task 2's placeholder.

## Implementation Notes
<details>
- Read `HealthTrackerWatch/TodayGlance.swift` for how the watch app words the figures, and `docs/ui-text.md`.
- Switch on `@Environment(\.widgetFamily)` in one entry view.
- Corner family example:

```swift
Text(c.shortValue)
    .widgetCurvesContent()
    .widgetLabel {
        if let f = c.gaugeFraction { Gauge(value: f) { Text(c.label) } } else { Text(c.label) }
    }
```
- Keep the widget's `kind` a stable string constant (e.g. "Calories") so users' faces survive releases.
</details>
