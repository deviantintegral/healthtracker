---
id: 3
group: "tests"
dependencies: [1, 2]
status: "completed"
created: 2026-12-06
skills:
  - xcuitest
complexity_score: 5
execution_profile: "standard-implementation"
---
# Update and add the goal UI tests

## Objective
Move tests off `goal-save` and the old Set a Goal place, and cover the new save triggers, kJ rounding and undo.

## Skills Required
XCUITest.

## Acceptance Criteria
- [ ] `TodayTests`, `SmokeTests`, `LoggingFlowTests` and `BackupUITests` use the Goal row button and save by leaving the field or closing Settings.
- [ ] A test sets a goal from Today's Goal row (one press opens Settings, including where the row is selectable) and Calories Remaining then shows a number.
- [ ] A test covers saving on Done (iOS) or closing the window and Return (Mac), Undo, and reopening Settings in kJ without growing Goal History.
- [ ] `TodayTests.testEvidenceLargeTextAndDarkModeScreenshots` uses `setAppearance(_:in:)` instead of relaunching, and an evidence test screenshots Today without a goal and the goal section pre-filled and empty.
- [ ] Tests pass on the Mac VM (`scripts/mac-vm/run.sh macos|ios|ipad -only-testing:...`) and in CI.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTrackerUITests/`, shared helpers in `UITestSupport.swift`.

## Input Dependencies
Tasks 1 and 2.

## Output Artifacts
Passing UI tests and screenshots for the PR.

## Implementation Notes
<details>
Write a few tests, mostly integration. Test custom business logic, critical workflows and edge cases; don't test framework behaviour or trivial code. Combine related scenarios into one test. Use `waitToExist`/`wait(for:toEqual:)`, never predicate expectations or swipes.
</details>
