---
id: 1
group: "today-summary"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swiftui
complexity_score: 3
execution_profile: "standard-implementation"
---
# Split the day summary sections and trim Today's inspector

## Objective
Split `DaySummarySections` into a Calories section and a Nutrients section that tag rows through a caller-given mapping, delete the Weight Goal section, and remove `TodayRow.meal`/`.weightGoal` and their inspector panes.

## Skills Required
SwiftUI list sections and tags.

## Acceptance Criteria
- [ ] `DayCaloriesSection` and `DayNutrientsSection` exist, generic over the tag type; Trends' inspector composes them with `TodayRow` tags and looks unchanged.
- [ ] No Weight Goal row or pane remains in `Today/`; `TodayRow` has no `.meal` or `.weightGoal`.
- [ ] Accessibility identifiers (`today-row-goal`, `today-food`, `today-nutrient-…`, `day-…`) are unchanged.
- [ ] Verified by the macOS/iOS build on a Mac VM (`scripts/mac-vm/run.sh build`), warning-free.

## Technical Requirements
`HealthTracker/Today/DaySummarySections.swift`, `TodayInspector.swift`, `HealthTracker/Trends/TrendsInspector.swift`.

## Input Dependencies
None.

## Output Artifacts
The two section views, used by task 2.

## Implementation Notes
<details>
Keep the Goal row's existing two shapes (Set a Goal HStack; LabeledContent with a goal). Task 3 makes the goal row tappable on iPhone; leave a hook for it (an optional goal action). The tag mapping is `(TodayRow) -> Tag`.
</details>
