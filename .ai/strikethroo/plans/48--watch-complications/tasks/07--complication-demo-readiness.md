---
id: 7
group: "watch-widget"
dependencies: [1, 3]
status: "completed"
created: 2026-12-09
skills:
  - swiftui
  - widgetkit
complexity_score: 3
execution_profile: "standard-implementation"
---
# Fix the complication's over and no-data states (Demo Readiness)

## Objective
POST_EXECUTION's Demo Readiness gate failed on the watch-face screenshots (simulator, Infograph Modular and Infograph):
- Over the goal, the circular and corner complications show a bare "120" with a full ring, which reads as "120 left". Only the rectangular and inline say "Over".
- With no snapshot, the circular and corner stack two dashes ("—" over "—", reading as "="), and the rectangular shows a lone thin dash.

## Skills Required
SwiftUI and WidgetKit; HealthCore rules with Linux tests.

## Acceptance Criteria
- [x] HealthCore `WatchComplication` gains a lowercase `caption` ("left", "over", "eaten") shown with the figure in the circular and corner families, and `hasData`. (A combined "820 left" corner text was tried and dropped: the curve fits about five characters.) With no snapshot the label is "Calories", the rectangular title is "Calories" with the detail "Open HealthTracker on your iPhone" (the watch app's wording), and the figures stay "—".
- [x] Circular: the number with its caption under it, inside the ring; with no data a single "—".
- [x] Corner: the figure on the curve and the gauge ending in "left" or "over" ("eaten" on the edge without a goal); with no data "—" with "Calories" on the edge.
- [x] Rectangular with no data: "Calories", then the open-on-iPhone line (up to two lines).
- [x] `swift test` in `Packages/HealthCore` passes; `scripts/mac-vm/run.sh build` passes with no warnings; new face screenshots show the over and no-data states clearly.

## Technical Requirements
`Packages/HealthCore/Sources/HealthCore/Watch/WatchComplication.swift` and its tests, `HealthTrackerWatchWidgets/CaloriesWidget.swift`, README's Complications paragraph.

## Input Dependencies
Tasks 1 and 3.

## Output Artifacts
Demo-ready complication states.

## Implementation Notes
<details>
Screenshots are made by writing the widget descriptor into the simulator's face.json (see the plan's Execution Summary).
</details>
