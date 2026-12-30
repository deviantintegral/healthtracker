---
id: 5
group: "ui"
dependencies: [2]
status: "completed"
created: 2026-12-29
skills:
  - swiftui
complexity_score: 5
execution_profile: "standard-implementation"
---
# Show the goals on Today's Nutrients and in its inspector

## Objective
Draw each nutrient's progress and explain it (plan: "Today and its inspector").

## Skills Required
swiftui

## Acceptance Criteria
- [x] `DayNutrientsSection` lists `NutrientGoalRule.shownNutrients` and draws a goal's row with the amount, `ShareBar` and state line from `NutrientGoalText`. Rows without a goal are unchanged.
- [x] The unsettled bar is grey. Reached and over have a symbol as well as words.
- [x] The row is one accessibility element with its old identifier, the nutrient's name as label and the spoken text as value.
- [x] Today's inspector starts with the goal, and explains a goal no food lists.
- [x] `DaySummaryReader` and `TrendDayDetails` query `NutrientGoal`.

## Technical Requirements
Views only draw HealthCore's results.

## Input Dependencies
Tasks 1 and 2.

## Output Artifacts
Identifiers for task 6: `today-nutrient-protein`, `today-nutrient-sodium`, `inspector-nutrient-goal`.

## Implementation Notes
<details>
<summary>Details</summary>

- Files: `HealthTracker/Today/DaySummarySections.swift`, `TodayInspector.swift`, `TodayView.swift`, `HealthTracker/Trends/TrendsInspector.swift`, `HealthTracker/Shared/ShareBar.swift`, `HealthTracker/Inspector/InspectorPane.swift`.
- No `ProgressView` and no `ViewThatFits` around the bar (see `ShareBar`'s comment).
- At accessibility sizes the amount goes under the name, as `InspectorNutrientRow` does.
- Symbols: `checkmark.circle` and `exclamationmark.circle`, in the usual tint or secondary, hidden from VoiceOver.
- Inspector section: amount against the goal, state line, "In effect since" (as `inspector-goal-since`), and Change Goal (`openSettings`). `TodayInspector`'s `.nutrient` case shows it when there is a goal and anything is logged, even with no total.

</details>
