---
id: 4
group: "ui"
dependencies: [2]
status: "completed"
created: 2026-12-29
skills:
  - swiftui
complexity_score: 5
execution_profile: "standard-implementation"
---
# Add Protein and Sodium to My Goals, with history

## Objective
Set, change and clear each goal the way Daily Goal works (plan: "My Goals").

## Skills Required
swiftui

## Acceptance Criteria
- [x] `NutrientGoalSettingsSection.swift` in `HealthTracker/Settings/` has one row view used for both nutrients, the section and `NutrientGoalHistorySection`. `MyGoalsSettingsView` shows them after Profile and after Goal History.
- [x] Saving matches `GoalSettingsSection`: focus loss, Return, close; empty, zero and unchanged save nothing; Return ends editing on the Mac; an outside change shows unless the user is typing.
- [x] The clear button is inside its goal's row, never a row of its own, and offers the Undo banner through `UndoOffer.after`.
- [x] `.github/scripts/check-ui-apostrophes.sh` and `scripts/check-ui-patterns.sh` pass.

## Technical Requirements
SwiftUI only. Every write goes through `NutrientGoal.set` inside `ModelContext.edit(undoManager:_:)`.

## Input Dependencies
Tasks 1 and 2.

## Output Artifacts
Identifiers for task 6: `nutrientGoal.protein`, `nutrientGoal.sodium` (fields), `nutrientGoal.clear.protein`, `nutrientGoal.clear.sodium`, `nutrient-goal-history-row`.

## Implementation Notes
<details>
<summary>Details</summary>

- Copy the behaviour and comments that matter from `GoalSettingsSection.swift`. No kJ conversion. `maximumFractionDigits: 0`. A stored amount shows rounded, and only a different number saves.
- Section header "Protein and Sodium". Footer: "Protein is an amount to reach, and sodium an amount to stay under. Each applies from today. Past days keep the goal they had."
- The button is a borderless destructive button under the field in a `VStack`, so a tap presses only it. Clearing sets the field and its shown value to nothing.
- History header "Protein and Sodium History". Read rows from `NutrientGoalSelector.history`. Combine each row into one accessibility element.
- `onClear` passes the `UndoOffer` to `MyGoalsSettingsView`, as `WeightGoalSettingsSection` does.
- No default, placeholder number or suggestion.

</details>
