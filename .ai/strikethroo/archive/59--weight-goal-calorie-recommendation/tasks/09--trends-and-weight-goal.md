---
id: 9
group: "app-display"
dependencies: [5]
status: "completed"
created: 2026-12-09
skills:
  - swiftui
  - swift-charts
complexity_score: 4
execution_profile: "standard-implementation"
---
# Trends weight chart goal line and Weight header

## Objective
Draw the goal on Trends' weight chart and inspector, and add a goal header row to the Weight screen.

## Skills Required
SwiftUI and Swift Charts.

## Acceptance Criteria
- [ ] Trends' weight chart draws a dashed horizontal `RuleMark` labelled "Goal" when `TrendReport` has a goal; the weight chart's y-axis domain spans the data and the goal (replacing `.automatic(includesZero: false)` there only).
- [ ] `TrendsInspector` and the weight card summary show the weight to go and the target or projected date (or Goal Reached), from the loader.
- [ ] `WeightView` shows a header row at the top: goal, weight to go (in the user's unit), date (target or projected), or Goal Reached; hidden with no goal.
- [ ] Accessibility identifiers and VoiceOver text per `docs/ui-text.md`.
- [ ] Mac VM: `scripts/mac-vm/run.sh build` passes (or exit 75 noted).

## Technical Requirements
`HealthTracker/Trends/`, `HealthTracker/Weight/WeightView.swift`. Trends views only draw `TrendReport`; no aggregation in views.

## Input Dependencies
Task 5.

## Output Artifacts
Goal display on Trends and Weight, and a shared progress-text formatter.

## Implementation Notes
<details>
- Add one small formatter for text like "2.4 kg to go · Mar 12" / Goal Reached that Weight, Today and the watch share (HealthCore if it's pure text rules, so the watch can use it).
</details>
