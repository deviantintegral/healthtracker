---
id: 5
group: "number-field"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - xcuitest
  - swiftui
complexity_score: 4
execution_profile: "standard-implementation"
---
# Keyboard Done never covers the field

## Objective
Prove with a gate assertion that the keypad's Done button doesn't cover the focused number field in My Goals (C6, D13), and fix it in one shared place if it does.

## Skills Required
XCUITest; SwiftUI if a fix is needed.

## Acceptance Criteria
- [ ] A gate test in `SettingsTests` focuses the last `NumberField` in My Goals on iPhone and asserts the field's frame doesn't intersect the `keyboard-done` button's frame (after waiting for the keyboard to settle), with a screenshot attached.
- [ ] If it fails before the fix: one shared change (preferred: forms hosting number fields get a bottom content margin while a field is focused so the row scrolls clear; fallback: Done in the navigation bar while a field is focused) makes it pass, and `AmountTests`, `RecipeTests` and `WeightGoalTests` still pass (`scripts/mac-vm/run.sh ios --changed`).
- [ ] If it passes without a fix: no app change; the PR records C6/D13 as not reproduced on the simulator.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTrackerUITests/SettingsTests.swift`, possibly `HealthTracker/Shared/NumberField.swift`.

## Input Dependencies
None (the welcome's assertion is in task 6).

## Output Artifacts
A regression assertion and, if needed, the fix.

## Implementation Notes
<details>
- Use `app.buttons["keyboard-done"].frame` and the field's `frame`; check `!a.intersects(b)`.
- Test philosophy: write a few tests, mostly integration; test critical workflows and edge cases; don't test framework behaviour or obvious code; combine related scenarios.
- Don't add a second keyboard button; `NumberField`'s Done stays the only one.
</details>
