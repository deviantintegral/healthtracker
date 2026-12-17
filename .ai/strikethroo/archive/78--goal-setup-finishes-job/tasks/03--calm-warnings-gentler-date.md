---
id: 3
group: "settings-ui"
dependencies: [1]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
complexity_score: 4
execution_profile: "standard-implementation"
---
# Calm warning row and gentler target date offer

## Objective
Make goal warnings explain why and what helps in one calm row, and offer the gentler target date from HealthCore as one tap (C11). Warnings never block.

## Skills Required
SwiftUI.

## Acceptance Criteria
- [ ] `CalorieGoalWarningRow` takes a list of warnings and draws one row: `info.circle`, secondary style, each warning as a "why" sentence ("Below 1,200 kcal a day is lower than usually advised without medical support.", "This would lose about 1.1 kg a week, more than 1% of your weight."), plus "A later target date raises it." (floor) / "…slows it." (pace) only when a gentler date exists. Units follow the user's settings.
- [ ] `WeightGoalResultSection` shows, under a recommendation with a gentler target, "By May 30 this would be 1,450 kcal a day." and a "Change Target Date to May 30" button that calls `WeightGoal.set` with the saved goal kg and the new day inside `edit(undoManager:)`, named "Set Weight Goal".
- [ ] Use This Goal is never disabled by warnings (only by being today's goal already).
- [ ] `GoalSettingsSection`'s Daily Goal uses the same row without the "what helps" line.
- [ ] `.noCalorieGoal`'s text drops "below": "Set a Daily Goal to see when you would reach this goal, or add a target date to get a recommended daily goal."
- [ ] Identifiers: `weightGoal.warning`, `dailyGoal.warning` (one element each), `weightGoal.gentlerDate`. Build passes warning-free (`scripts/mac-vm/run.sh build`, or CI on exit 75).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/Settings/WeightGoalSettingsSection.swift` (row), `WeightGoalResultSection.swift`, `GoalSettingsSection.swift`. Dates formatted `.abbreviated` without year when in the current year, as the result already does.

## Input Dependencies
Task 1's `Recommendation.gentlerTarget`.

## Output Artifacts
Updated warning UI, exercised by task 6.

## Implementation Notes
<details>
- Combine the row for VoiceOver (`accessibilityElement(children: .combine)`). Don't rely on colour: the icon and sentence carry meaning.
- Plan 69 must be merged first (it moves Goal History out of `GoalSettingsSection` and reorders My Goals); rebase on it.
- Add new strings to the String Catalog as the project does.
</details>
