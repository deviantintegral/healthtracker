---
id: 52
summary: "Move Today's Set a Goal button from Calories Remaining to the Goal row, and save the daily goal without a Save Goal button: when the field is left or Settings closes (and on Return on the Mac)"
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

The plan was first written in autonomous mode. The user then answered the open decisions on 2026-12-06 (interactive refinement). Each row says where its answer came from: "User (2026-12-06)", "Auto-resolved" (confirmed in the code, CLAUDE.md or README), or the issue.

| Question | Answer |
| --- | --- |
| Where does Set a Goal go? | From #112: into Today's Goal row (`DaySummarySections`, "Goal · No goal set"), as a trailing button in place of "No goal set", only on Today. The Trends inspector shows the same sections read-only and gets no button. It opens Settings as it does now (a sheet on iOS, the Settings window via `SettingsLink` on the Mac). |
| What does Calories Remaining show without a goal? | User (2026-12-06): "No goal" in secondary text where the number goes, with no button. Today's inspector keeps its own Set a Goal / Change Goal button. |
| Does the Goal row get a button when a goal exists? | User (2026-12-06): no. The row shows the goal as now. Changing it stays in Settings (and the inspector's Change Goal). |
| When is the goal saved without Save Goal? | User (2026-12-06): when the field loses focus and when Settings closes (iOS: Done or swiping the sheet down; Mac: closing the window or switching Settings tab). On the Mac, Return also saves. Auto-resolved: the iOS field uses a number pad (`NumberField`, `.keyboardType(.decimalPad)`), which has no Return key, so on iPhone and iPad Return applies only with a hardware keyboard. No keyboard toolbar button is added. |
| What does the field show? | User (2026-12-06): today's goal, pre-filled in the user's energy unit (today it's empty after each save). |
| When is a value "unchanged"? | Auto-resolved (kJ rounding): the field shows whole numbers, so 2100 kcal shows as 8786 kJ and converts back to about 2099.9 kcal. The section remembers the value it pre-filled and saves only when the typed value differs from it, never by comparing against the stored kcal. |
| What if the stored goal changes while Settings is open? | Auto-resolved: an Undo, an iCloud sync or another Mac window can change today's goal. When it changes and the field isn't focused, the field and the remembered pre-filled value refresh from it, so closing Settings can't write the old number back. |
| What about an empty, zero or invalid value? | User (2026-12-06): nothing is saved and the field returns to the current goal (empty when there's none). Removing a goal isn't possible today and isn't added. |
| Is each save undoable? | Auto-resolved from CLAUDE.md: yes, through `ModelContext.edit(undoManager:_:)` and `CalorieGoal.set` (which updates today's goal instead of adding one), named "Set Goal". Saving on focus loss and close, not per keystroke, keeps one undo step per change. |
| Is backwards compatibility needed? | Auto-resolved: no stored data change. |
| Which UI tests change? | Auto-resolved: tests using `today-set-goal` or `goal-save` in `TodayTests`, `SmokeTests`, `LoggingFlowTests` and `BackupUITests` move to the Goal row button and save by leaving the field or closing Settings. Changing those classes runs their evidence tests in CI without the `ui-evidence` label. |
| Does the Goal row's button keep a test identifier on the Mac? | Auto-resolved: `DaySummarySections` puts `<prefix>-row-goal` on the Goal row's `LabeledContent`. A comment on its Food row says a row identifier hides the value's identifier on macOS, so `today-set-goal` could be unreachable. When the button is shown, the row identifier moves off the row, and the macOS test checks that `today-set-goal` is found. |
| Does pressing the button just select the Goal row? | Auto-resolved: on the Mac and on iPad in regular width, the Goal row is selectable (`TodayRow.goal`) and selecting it shows the inspector. The button must open Settings on the first click or tap, as Set a Goal does in the Calories Remaining figure today (borderless on iOS). |
| Does `TodayTests` dark-mode evidence follow CLAUDE.md? | Auto-resolved: no. `testEvidenceLargeTextAndDarkModeScreenshots` relaunches with `-ui-appearance dark`. Since this plan changes `TodayTests`, it switches to `setAppearance(_:in:)`; larger text keeps its launch argument. |

## Executive Summary

Two small goal fixes. On Today, the Set a Goal button sits in the Calories Remaining figure. #112 moves it to the Goal row, where a missing goal is shown, and Calories Remaining just says "No goal". In Settings, the goal has its own Save Goal button even though the iOS Settings sheet has Done. #115 removes it. The goal field shows today's goal and saves when it loses focus or Settings closes (and on Return on the Mac), through `CalorieGoal.set` as one undoable change. It saves only a real change: never a rounding of the pre-filled value, and never a stale value after an Undo or sync.

Both are SwiftUI changes in the app, verified with UI tests in CI and on a Mac VM. There's no HealthCore or schema change.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Without a goal, Calories Remaining shows a Set a Goal button. | The Goal row shows Set a Goal; Calories Remaining shows "No goal". | #112. |
| Settings' goal field is empty, with a Save Goal button. | The field shows today's goal and saves on focus loss and when Settings closes, plus Return on the Mac. | #115. |
| `TodayTests` relaunches the app to take a dark-mode screenshot. | It switches appearance in place with `setAppearance(_:in:)`. | CLAUDE.md UI test rule; this plan changes the class. |

### Background

- `TodayView.remainingFigure` and `setGoalButton` (`HealthTracker/Today/TodayView.swift`). `SummaryFigure` puts `today-remaining` only on a shown value, which `TodayTests` and `BackupUITests` rely on ("no goal" means no `today-remaining`).
- The Goal row is in `DaySummarySections` (`HealthTracker/Today/DaySummarySections.swift`), shared with `TrendsInspector`. Its rows carry `TodayRow` tags for Today's selectable list.
- `TodayInspector.setGoalLink` (Set a Goal / Change Goal) stays as it is.
- `GoalSettingsSection` (`HealthTracker/Settings/GoalSettingsSection.swift`) saves with `CalorieGoal.set`. It's shown through `GeneralSettingsSection`. `SettingsView` has Done (`.confirmationAction`) on iOS.
- `NumberField` (`HealthTracker/Shared/NumberField.swift`) uses a decimal pad on iOS and reflects outside changes to its bound value.
- README: line 76 (Today summary) and line 188 ("With no goal, Today asks you to set one in Settings").

## Architectural Approach

```mermaid
flowchart LR
    T[Today Goal row: No goal set → Set a Goal] --> S[Settings]
    S --> F[Goal field, pre-filled with today's goal]
    F -->|focus lost / Settings closes / Return on Mac| D{Differs from pre-filled value and > 0?}
    D -->|yes| C[CalorieGoal.set in ModelContext.edit, Set Goal]
    D -->|no| R[Restore field to current goal]
    G[Stored goal changes: Undo, sync, other window] -->|field not focused| F
```

### Today (#112)

**Objective**: put the button where the missing goal is shown.

- `DaySummarySections` takes an optional "set goal" action. When it's given and there's no goal, the Goal row's value is the Set a Goal button (gear icon, identifier `today-set-goal`): `SettingsLink` on the Mac, and a borderless button on iOS that presents Today's Settings sheet. Today passes it; Trends doesn't.
- When the button is shown, the row identifier (`today-row-goal`) isn't put on the `LabeledContent`, so it can't hide `today-set-goal` on macOS (see the Food row's comment). Rows with a value keep it as now.
- The button opens Settings on the first click or tap, including where the Goal row is selectable (Mac, iPad regular width).
- `remainingFigure` shows "No goal" in secondary text for `.noGoal`. The text doesn't carry `today-remaining`, so existing "no goal" assertions keep working.

### Settings (#115)

**Objective**: save without a Save button.

- `GoalSettingsSection` drops Save Goal and `goal-save`. On appear it pre-fills the field with today's goal in the current energy unit, rounded as shown (0 fraction digits), and remembers that pre-filled value.
- It saves on focus loss (`@FocusState`), on disappear (Done, swiping the sheet down, closing the Mac window or changing Settings tab) and, on the Mac, on `onSubmit` (Return). It saves only when the value is positive and differs from the remembered pre-filled value. After a save, the remembered value becomes the new one, so a second trigger (focus loss then disappear) is a no-op.
- Empty, zero or unparseable values save nothing, and the field returns to the remembered value.
- When today's goal changes from outside (the `@Query` of goals changes) and the field isn't focused, the field and the remembered value refresh from it.
- The footer stays ("A new goal applies from today…"), and so does Goal History.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Saving twice or not at all**: focus loss and disappear can both fire.
    - **Mitigation**: compare against the remembered value, updated on each save. UI tests cover Done and moving to another field on iOS, and Return and closing the window on the Mac.
- **Spurious saves from rounding**: kJ display rounds the stored kcal.
    - **Mitigation**: compare the typed value with the pre-filled displayed value, never with the stored kcal. A test opens Settings in kJ with a goal that doesn't convert to a whole number, closes it, and checks that Goal History didn't grow.
- **Stale field after Undo or sync**: closing Settings could write an old value back.
    - **Mitigation**: refresh from the stored goal when it changes and the field isn't focused.
- **No Return key on the iOS number pad**: `onSubmit` never fires from the on-screen keyboard.
    - **Mitigation**: iOS relies on focus loss and disappear. iOS tests never press Return.
- **Undo names on the Mac**: a save on window close lands in the Settings window's undo manager.
    - **Mitigation**: the UI test checks Edit > Undo Set Goal after closing and reopening Settings. If the undo manager is gone, the plan accepts that and says so in the PR.
- **Button hidden or swallowed on the Mac**: a row identifier or row selection could hide the button or take its click.
    - **Mitigation**: no row identifier while the button is shown. macOS and iPad tests press `today-set-goal` and check that Settings opens.
</details>

## Success Criteria

### Primary Success Criteria

1. With no goal, Today's Goal row shows Set a Goal and Calories Remaining shows "No goal". The Trends inspector shows "No goal set" without a button.
2. On the Mac and on iPad in regular width, one click or tap on the Goal row's Set a Goal opens Settings.
3. Settings has no Save Goal button. Typing a goal and then pressing Done (iOS), swiping the sheet down (iOS), moving to another field, pressing Return (Mac) or closing the Settings window (Mac) saves it. Today then shows Calories Remaining.
4. The field shows today's goal. Leaving it unchanged (including in kJ), empty or zero saves nothing and restores the field. After Undo, the field shows the restored goal.
5. Each change is one undoable "Set Goal".
6. UI tests pass in CI. The PR includes screenshots, meeting Demo Readiness, of:
    - Today without a goal (iPhone, iPad, macOS; light and dark), with a fresh-install seed.
    - Today with a goal, with `-seed-today-goal` and `-seed-today-active`.
    - The goal settings section, pre-filled and empty.

## Self Validation

1. Run `cd Packages/HealthCore && swift test` (no HealthCore change expected; confirms nothing broke).
2. Run `scripts/mac-vm/run.sh build` and confirm no warnings (exit 75: push and rely on CI).
3. Run the updated tests with `-only-testing:` on iOS and macOS (`TodayTests`, `SmokeTests`, `LoggingFlowTests`, `BackupUITests` cases that set a goal):
    - Set a goal from Today's Goal row and confirm Calories Remaining shows a number.
    - Change the goal by moving to another field (iOS) or pressing Return (Mac), then Undo.
    - Close with Done (iOS) or by closing the window (Mac).
    - Reopen Settings in kJ and close it, and confirm Goal History has no new row.
4. Run `scripts/mac-vm/run.sh ipad` for the Goal row button where the row is selectable.
5. Attach screenshots as XCUITest attachments. Evidence tests are named `testEvidence…`, launch once per seed and use `setAppearance(_:in:)`. Convert `TodayTests.testEvidenceLargeTextAndDarkModeScreenshots` so that dark mode is switched in place, not relaunched; larger text keeps `-UIPreferredContentSizeCategoryName`. Use a fresh-install seed (no goal) and a seeded day.
6. Check Demo Readiness: the Goal row's button fits beside "Goal" at the largest text size, and "No goal" reads clearly in both appearances.
7. `HealthTracker/` UI code can't be built on Linux. Say in the PR what the Mac VM and CI verified and what wasn't verified.

## Documentation

- README.md:
    - Line 76 (Today summary): say Set a Goal is on the Goal row when no goal is set.
    - Line 188: replace "With no goal, Today asks you to set one in Settings" with Set a Goal on the Goal row, Calories Remaining showing "No goal", and the goal saving when you finish editing it (no Save button).
- CLAUDE.md / AGENTS.md: no change.

## Resource Requirements

### Development Skills

SwiftUI forms, focus state, `SettingsLink`, XCUITest.

### Technical Infrastructure

Xcode with the iOS and macOS 27 SDKs (CI or a Mac VM). No new dependencies.

## Integration Strategy

- `DaySummarySections` stays shared: the action is optional, so `TrendsInspector` is unchanged.
- Today's inspector Set a Goal / Change Goal (`inspector-set-goal`) is untouched.
- Writes still go through `CalorieGoal.set` inside `ModelContext.edit(undoManager:_:)`. There's no schema, backup or HealthCore change, so the backup and Health rules aren't affected.
- One PR for both issues (`Closes: #112`, `Closes: #115`).

## Notes

### Out of Scope

Removing a goal, goal history editing, a goal button when a goal exists, and a keyboard toolbar button on iOS.

## Change Log

- 2026-12-06: Created in autonomous mode from #112 and #115. No Open rows.
- 2026-12-06: Refined (autonomous baseline review). Kept the Trends inspector without a button, made saves idempotent so focus loss and disappear can't double-save, and listed the UI tests that change.
- 2026-12-06: Refined with the user's answers (interactive). Confirmed saving on focus loss and close (Return on the Mac only, as the iOS number pad has none), the pre-filled field, "No goal" in Calories Remaining, no button once a goal exists, and ignoring empty or zero values. Added:
    - comparing against the pre-filled displayed value (kJ rounding);
    - refreshing the field after an outside goal change;
    - dropping the Goal row identifier while the button shows (macOS);
    - first-click opening on selectable rows;
    - converting `TodayTests`' dark-mode relaunch to `setAppearance(_:in:)`;
    - README lines 76 and 188;
    - an iPad check and an Integration Strategy section.

## Task Dependency Diagram

```mermaid
graph TD
    001[Task 001: Set a Goal on Today's Goal row] --> 003[Task 003: Update and add goal UI tests]
    002[Task 002: Save the goal without Save Goal] --> 003
    001 --> 004[Task 004: Update the README]
    002 --> 004
```

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### ✅ Phase 1: App changes
**Parallel Tasks:**
- ✔️ Task 001: Move Set a Goal to Today's Goal row
- ✔️ Task 002: Save the goal without Save Goal

### ✅ Phase 2: Tests and documentation
**Parallel Tasks:**
- ✔️ Task 003: Update and add the goal UI tests (depends on: 001, 002)
- ✔️ Task 004: Update the README (depends on: 001, 002)

### Post-phase Actions

### Execution Summary
- Total Phases: 2
- Total Tasks: 4

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-06

### Results
- Today: with no goal, the Goal row shows Set a Goal (`today-set-goal`; `SettingsLink` on the Mac, a borderless button presenting Settings on iOS) and Calories Remaining shows "No goal" (`today-remaining-no-goal`). With no goal and the button shown, `today-row-goal` sits on the row's "Goal" label instead of the row. Trends' inspector is unchanged.
- Settings: Save Goal is gone. The goal field shows today's goal (rounded, in the energy unit) and saves a changed, positive value on focus loss, Return (focus then leaves the field on the Mac) and disappear, through `CalorieGoal.set` in `ModelContext.edit`, named "Set Goal". Empty or zero values restore the field. Outside changes refresh it unless the user is typing a different number; the section's own save doesn't refresh it.
- `NumberField` (shared): typing now sets `value` in the text binding's setter, and its outside-change check compares with the live `value`. Before, fast typing could lose the last keystroke ("2000" became "200"); the new goal tests caught it on iOS.
- Tests: `TodayTests` gains `testSetGoalFromTheGoalRow`, `testGoalSavesOnlyChanges` (kJ rounding, empty, Return and Undo on the Mac, close) and `testEvidenceNoGoalScreenshots`; its dark-mode evidence switches in place. `SmokeTests`, `LoggingFlowTests` and `BackupUITests` follow. New seed `-seed-earlier-goal`. Two TodayTests cases join the iPad list.
- README: the Today bullet and the remaining-calories paragraph.

### Noteworthy Events
- Tasks were small, so they were implemented directly rather than through per-task sub-agents.
- Review gate JSON line:

  ```json
  {"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. The shell command was stopped before it ran because writing a file in the workspace needs your approval.\n\nThis is the command I tried:\n\n```\nprintf 'strikethroo-readiness:a8492fb4-7946-4037-a9c3-bf255073423e\\n' > strikethroo-readiness.txt\n```\n\nIf you approve shell writes to this workspace when the prompt comes up, or add an allow rule for it, I'll run it again. I'll then check that the file holds exactly that content with a single trailing newline. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. The shell command was stopped before it ran because writing a file in the workspace needs your approval. This is the command I tried: ``` printf 'strikethroo-readiness:a8492fb4-7946-4037-a9c3-bf255073423e\\n' > strikethroo-readiness.txt ``` If you approve shell writes to this workspace when the prompt comes up, or add an allow rule for it, I'll run it again. I'll then check that the file holds exactly that content with a single trailing newline. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}
  ```

  This is expected here; the reviewer can't write its readiness file. The gate was run a second time by mistake; it skipped the same way.
- Independent review (fresh sub-agent, `git diff origin/main...HEAD`). Fixed:
  - Tab doesn't leave the field on a Mac without full keyboard access: Return now ends editing on the Mac, and the test checks Undo by its result (XCTest reads the item as plain "Undo").
  - Return then ⌘Z while still focused left the field stale: it now refreshes while focused when the field still holds the shown value.
  - The save triggers were on the Section, so they also ran for its header and footer: moved to the field's row.
  - A unit change while focused left the typed number in the old unit: a unit change now always refreshes the field.
  - Reading Today's figure before the save landed: the test waits for the new value.
  Ignored: on iPhone, scrolling the goal row out of view saves the typed value (harmless: it's a valid save, and the row refills on return).
- macOS runs on utm-mac-1 once failed across unrelated tests: a Finder window covered the app ("not hittable"). Reruns on utm-mac-2 passed.

### Necessary follow-ups
None.
