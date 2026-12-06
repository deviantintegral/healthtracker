---
id: 2
group: "settings"
dependencies: []
status: "completed"
created: 2026-12-06
skills:
  - swiftui
complexity_score: 4
execution_profile: "standard-implementation"
---
# Save the goal without Save Goal

## Objective
Settings' goal field shows today's goal and saves on focus loss, on disappear and on Return, with no Save Goal button (#115).

## Skills Required
SwiftUI forms and focus state.

## Acceptance Criteria
- [ ] No `goal-save` button. The field is pre-filled with today's goal in the energy unit, rounded to whole numbers, and the pre-filled value is remembered.
- [ ] Saves through `CalorieGoal.set` in `ModelContext.edit(undoManager:_:)` only when the value is positive and differs from the remembered value; then the remembered value becomes the saved one.
- [ ] Empty, zero or invalid values save nothing and restore the field.
- [ ] An outside change to today's goal (Undo, sync, another window) or a unit change refreshes the field when it isn't focused.
- [ ] Verified by the Mac VM build and the UI tests in task 3.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/Settings/GoalSettingsSection.swift`; the existing `commitsOnSubmitOrFocusChange` helper.

## Input Dependencies
None.

## Output Artifacts
The auto-saving goal field (`goal-value`).

## Implementation Notes
<details>
Compare typed values with the remembered displayed value, never the stored kcal, so kJ rounding never saves.
</details>
