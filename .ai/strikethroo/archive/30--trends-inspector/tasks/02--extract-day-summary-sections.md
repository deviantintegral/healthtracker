---
id: 2
group: "app-ui"
dependencies: []
status: "completed"
created: 2026-12-06
skills:
  - swiftui
complexity_score: 3
execution_profile: "standard-implementation"
---
# Extract the shared day-summary sections from TodayView

## Objective
Move Today's Calories (Goal, Food) and Nutrients sections into one shared view so the Trends day inspector shows the same rows and formatting, read-only. Behaviour-preserving for Today.

## Skills Required
SwiftUI.

## Acceptance Criteria
- [ ] A shared view (`DaySummarySections`) draws the Calories and Nutrients sections from a `DaySummary?`, with the empty text, the "≥" footer and the Food identifier passed in, so Today keeps its exact strings and `today-food` identifier.
- [ ] Today uses it; its duplicated `NutrientTotalRow` is replaced by the shared `InspectorNutrientRow` (identical code).
- [ ] Existing Today UI tests (`TodayTests`) still pass on the Mac VM or CI.

## Technical Requirements
`HealthTracker/Today/TodayView.swift`, a new file beside it.

## Input Dependencies
None.

## Output Artifacts
`DaySummarySections`, used by the Trends day inspector.

## Implementation Notes
<details>
Plan 29 also changes these rows (adds selection tags). Keep the extraction minimal so whichever PR lands second can merge easily. No new tests: the extraction is covered by the existing Today UI tests.
</details>
