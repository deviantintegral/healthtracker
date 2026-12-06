---
id: 52
summary: "Move Today's Set a Goal button from Calories Remaining to the Goal row, and save the daily goal without a Save Goal button: when the field is submitted or left, or Settings closes"
created: 2026-12-06
---

# Plan: Goal Setting Tweaks

## Original Work Order

> **#112: Set a goal link should be in the goal, not remaining part of the Today screen**
>
> (No body.)
>
> **#115: See if we can remove the "Save" button for setting a daily goal - just use Done**
>
> (No body.)

(Neither issue has comments. Both change how the daily goal is set, so one plan covers them.)

## Plan Clarifications

The plan was written and refined in autonomous mode while the user was away. Every row says where its answer came from.

| Question | Answer |
| --- | --- |
| Where does Set a Goal go? | From #112: into Today's Goal row (`DaySummarySections`, "Goal · No goal set"), as a trailing button in place of "No goal set", only on Today (the Trends inspector shows the same sections read-only and gets no button). It opens Settings as it does now (a sheet on iOS, the Settings window via `SettingsLink` on the Mac). |
| What does Calories Remaining show without a goal? | Assumption: "No goal" in secondary text where the number goes, with no button. Today's inspector keeps its own Set a Goal / Change Goal button. |
| Does the Goal row get a button when a goal exists? | Assumption, kept minimal: no; the row shows the goal as now. Changing it stays in Settings (and the inspector's Change Goal). |
| Can the Save Goal button be removed? | From #115 ("just use Done") and platform convention: yes. On iOS and iPad the goal is saved when the field is submitted (Return), when it loses focus, and when Settings is closed with Done. The Mac Settings window has no Done, so there it saves on Return and when the field loses focus or the window closes. |
| What does the field show? | Assumption: today's goal, pre-filled in the user's energy unit (it's empty after each save today). An unchanged value saves nothing. |
| What about an empty, zero or invalid value? | Assumption: nothing is saved and the field returns to the current goal. Removing a goal isn't possible today and isn't added. |
| Is each save undoable? | Auto-resolved from CLAUDE.md: yes, through `ModelContext.edit(undoManager:_:)` and `CalorieGoal.set` (which updates today's goal instead of adding one), named "Set Goal". Saving on submit and focus loss, not per keystroke, keeps one undo step per change. |
| Is backwards compatibility needed? | Auto-resolved: no stored data change. |
| Which UI tests change? (refinement) | Auto-resolved: tests using `today-set-goal` or `goal-save` in `TodayTests`, `SmokeTests`, `LoggingFlowTests` and `BackupUITests` are updated to the Goal row button and to submitting the field. Changing those classes runs their evidence tests in CI without the `ui-evidence` label. |

## Executive Summary

Two small goal fixes. On Today, the Set a Goal button sits in the Calories Remaining figure; #112 moves it to the Goal row, where a missing goal is shown, and Calories Remaining just says "No goal". In Settings, the goal has its own Save Goal button even though the iOS Settings sheet has Done; #115 removes it. The goal field shows today's goal and saves when submitted, when it loses focus, or when Settings closes, through `CalorieGoal.set` as one undoable change.

Both are SwiftUI changes in the app, verified with UI tests in CI and on a Mac VM; no HealthCore or schema change.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Without a goal, Calories Remaining shows a Set a Goal button. | The Goal row shows Set a Goal; Calories Remaining shows "No goal". | #112. |
| Settings' goal field is empty, with a Save Goal button. | The field shows today's goal and saves on Return, focus loss and Done (iOS), or Return and focus loss (Mac). | #115. |

### Background

- `TodayView.remainingFigure` and `setGoalButton` (`HealthTracker/Today/TodayView.swift`); the Goal row is in `DaySummarySections`, shared with `TrendsInspector`.
- `GoalSettingsSection` (`HealthTracker/Settings/GoalSettingsSection.swift`) saves with `CalorieGoal.set`; `SettingsView` has Done on iOS.

## Architectural Approach

```mermaid
flowchart LR
    T[Today Goal row: No goal set → Set a Goal] --> S[Settings]
    S --> F[Goal field, pre-filled]
    F -->|Return / focus lost / Done / window closes| C[CalorieGoal.set in ModelContext.edit]
```

### Today (#112)

**Objective**: put the button where the missing goal is shown.

`DaySummarySections` takes an optional "set goal" action; when given and there's no goal, the Goal row's value is the Set a Goal button (gear icon, borderless, identifier `today-set-goal`). Today passes it; Trends doesn't. `remainingFigure` shows "No goal" for `.noGoal`.

### Settings (#115)

**Objective**: save without a Save button.

`GoalSettingsSection` drops Save Goal, pre-fills the field from today's goal, and saves on `onSubmit`, on focus loss (`@FocusState`), and on disappear (covers Done and closing the Mac window), only when the value changed and is positive. The footer stays ("A new goal applies from today…").

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Saving twice or not at all**: focus loss and disappear can both fire.
    - **Mitigation**: save only when the value differs from today's goal, so a second call is a no-op; UI tests cover Done, Return and switching tabs.
- **Undo names on the Mac**: a save on window close lands in the Settings window's undo manager.
    - **Mitigation**: the UI test checks Edit > Undo Set Goal after closing and reopening Settings; if the undo manager is gone, the plan accepts that and says so in the PR.
</details>

## Success Criteria

### Primary Success Criteria

1. With no goal, Today's Goal row shows Set a Goal and Calories Remaining shows "No goal"; the Trends inspector shows "No goal set" without a button.
2. Settings has no Save Goal button; typing a goal and pressing Done (iOS), Return, or moving to another field saves it; Today then shows Calories Remaining.
3. The field shows today's goal; leaving it unchanged, empty or zero saves nothing.
4. Each change is one undoable "Set Goal".
5. UI tests pass in CI; screenshots of Today without a goal (iPhone, iPad, macOS; light and dark) and of the goal settings section are in the PR and meet Demo Readiness.

## Self Validation

1. Run `scripts/mac-vm/run.sh build` and confirm no warnings.
2. Run the updated tests with `-only-testing:` on iOS and macOS (`TodayTests`, `SmokeTests`, `LoggingFlowTests`, `BackupUITests` cases that set a goal): set a goal from Today's Goal row, confirm Calories Remaining shows a number, change it with Return, Undo, and on iOS close with Done.
3. Attach screenshots as XCUITest attachments (evidence tests named `testEvidence…`, `setAppearance(_:in:)`), with a fresh-install seed (no goal) and a seeded day.
4. Check Demo Readiness: the Goal row's button fits beside "Goal" at the largest text size.

## Documentation

- README.md: where the goal is described (Today and Settings), say Set a Goal is on the Goal row and that the goal saves when you finish editing it.
- CLAUDE.md: no change.

## Resource Requirements

### Development Skills

SwiftUI forms, focus state, `SettingsLink`, XCUITest.

### Technical Infrastructure

Xcode with the iOS and macOS 27 SDKs (CI or a Mac VM). No new dependencies.

## Notes

### Out of Scope

Removing a goal, goal history editing, and a goal button when a goal exists.

## Change Log

- 2026-12-06: Created in autonomous mode from #112 and #115. No Open rows.
- 2026-12-06: Refined (autonomous baseline review). Kept the Trends inspector without a button, made saves idempotent so focus loss and disappear can't double-save, and listed the UI tests that change.
