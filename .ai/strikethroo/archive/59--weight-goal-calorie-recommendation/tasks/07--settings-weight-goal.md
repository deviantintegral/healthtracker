---
id: 7
group: "app-settings"
dependencies: [5]
status: "completed"
created: 2026-12-09
skills:
  - swiftui
  - swiftdata
complexity_score: 6
complexity_notes: "One screen section, but it saves on focus loss like plan 52's Daily Goal and switches over four planner cases. The Profile section is split into task 8."
execution_profile: "standard-implementation"
---
# Settings: Weight Goal section and Daily Goal warnings

## Objective
Add a Weight Goal section to the General Settings tab after `GoalSettingsSection`, showing the planner's result with Use This Goal, and show floor and pace warnings below the Daily Goal field.

## Skills Required
SwiftUI (iOS and macOS Settings); SwiftData edits through HealthStore helpers.

## Acceptance Criteria
- [ ] Goal weight field in the user's `BodyWeightUnit`, a target-date toggle plus date picker (from tomorrow), and Clear Weight Goal. Saving follows `GoalSettingsSection`'s plan 52 pattern (focus loss, Return on Mac, Settings closing). Edits go through `ModelContext.edit(undoManager:_:)` named "Set Weight Goal" / "Clear Weight Goal".
- [ ] Below the fields, by planner case: recommended goal + Use This Goal + warnings; projected date (or "more than 2 years", or not moving towards the goal) + warnings on today's goal; Goal Reached + maintenance + Use This Goal; or what's missing. A footnote names the maintenance source ("From your last 28 days" / "Estimated from your profile") and value, and says the numbers are estimates.
- [ ] Use This Goal calls `CalorieGoal.set` for today inside `edit(undoManager:)` named "Set Goal"; Undo reverts it.
- [ ] The Daily Goal field shows the floor warning, and the pace warning when maintenance is known; neither blocks saving.
- [ ] Accessibility identifiers on the new controls and result text for task 11.
- [ ] Wording follows `docs/ui-text.md`; energy follows the energy unit preference.
- [ ] Mac VM: `scripts/mac-vm/run.sh build` passes with no warnings (or exit 75 noted).

## Technical Requirements
`HealthTracker/Settings/` (`SettingsView.swift`, `GoalSettingsSection.swift`, new `WeightGoalSettingsSection.swift`), `HealthTracker/Shared/Units.swift`. If a sheet is added, follow the `.observes(sheet == nil)` rule.

## Input Dependencies
Task 5's loader; task 3's helpers.

## Output Artifacts
The Weight Goal section used by UI tests (task 11).

## Implementation Notes
<details>
- App code can't build on Linux; use the Mac VM `build` target.
- Reuse the energy and weight formatting helpers already used by `GoalSettingsSection` and the Weight screens.
- Recompute when the goal, calorie goal, profile, weights or entries change (check how `GoalSettingsSection` observes its data).
</details>
