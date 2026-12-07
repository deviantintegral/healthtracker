---
id: 1
group: "today"
dependencies: []
status: "completed"
created: 2026-12-06
skills:
  - swiftui
complexity_score: 3
execution_profile: "standard-implementation"
---
# Move Set a Goal to Today's Goal row

## Objective
With no goal, Today's Goal row shows the Set a Goal button and Calories Remaining shows "No goal" (#112).

## Skills Required
SwiftUI views on iOS and macOS.

## Acceptance Criteria
- [ ] `DaySummarySections` takes an optional set-goal view; when given and there's no goal, it replaces "No goal set" in the Goal row, and the row carries no `<prefix>-row-goal` identifier.
- [ ] Today passes the button (`today-set-goal`: `SettingsLink` on macOS, a borderless button presenting the Settings sheet on iOS). Trends passes nothing and is unchanged.
- [ ] `remainingFigure` shows "No goal" in secondary text for `.noGoal`, without the `today-remaining` identifier.
- [ ] Verified by the Mac VM build (`scripts/mac-vm/run.sh build`, no warnings) and the UI tests in task 3.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/Today/DaySummarySections.swift`, `HealthTracker/Today/TodayView.swift`.

## Input Dependencies
None.

## Output Artifacts
The Goal row button with identifier `today-set-goal`.

## Implementation Notes
<details>
Keep the button borderless on iOS so a tap on a selectable row presses only the button. Leave `TodayInspector.setGoalLink` unchanged.
</details>
