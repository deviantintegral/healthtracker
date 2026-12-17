---
id: 3
group: "goal-settings"
dependencies: [2]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
complexity_score: 3
execution_profile: "standard-implementation"
---
# Goal row opens My Goals; Daily Calorie Goal first

## Objective
Make Today's goal row open Settings > My Goals (iPhone: whole row button with a goal; Mac: list primary action), and reorder My Goals to Daily Calorie Goal, Weight Goal, result, Profile, Goal History.

## Skills Required
SwiftUI.

## Acceptance Criteria
- [ ] iPhone: tapping the goal row (with a goal) or Set a Goal opens the Settings sheet on My Goals; the row has a button trait and the hint "Opens My Goals in Settings."
- [ ] Mac: double-click or Return on the Goal row opens the Settings window on My Goals; no new shortcut.
- [ ] My Goals shows Daily Calorie Goal first and Goal History last.
- [ ] `scripts/mac-vm/run.sh build` passes warning-free.

## Technical Requirements
`HealthTracker/Today/`, `HealthTracker/Log/LogView.swift` (primary action), `HealthTracker/Settings/MyGoalsSettingsView.swift`, `GoalSettingsSection.swift`.

## Input Dependencies
Task 2.

## Output Artifacts
Goal tap and reordered My Goals.

## Implementation Notes
<details>
Move Goal History into its own `GoalHistorySection` view. The existing `openSettings` (sheet `.goals` on iOS, `settingsSelection.pane = .myGoals` + `openSettings()` on Mac) is the one path.
</details>
