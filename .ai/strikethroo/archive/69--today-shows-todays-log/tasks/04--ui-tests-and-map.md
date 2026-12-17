---
id: 4
group: "tests"
dependencies: [3]
status: "completed"
created: 2026-12-16
skills:
  - xcuitest
complexity_score: 5
execution_profile: "standard-implementation"
---
# Update Today's UI tests and the test selection map

## Objective
Cover the new Today in `TodayTests`/`TodayInspectorTests`, adjust `WeightGoalTests` and `EmptyMealsTests`, and map `HealthTracker/Today/` to the classes that reach it.

## Skills Required
XCUITest.

## Acceptance Criteria
- [ ] No test references `today-add-…`, `today-meal-…` or `today.weightGoalRow`.
- [ ] `TodayTests` logs from Today through Add Food, edits an amount, deletes a food, and opens My Goals from the goal row; evidence tests take screenshots of the new Today.
- [ ] `TodayInspectorTests` selects a food on Today and sees the Log's amount editor.
- [ ] `.github/scripts/ui-test-selection.sh --check` is clean and `.github/scripts/test-ui-test-selection.sh` passes.
- [ ] `scripts/mac-vm/run.sh ios --changed` and `macos --changed` pass (or exit 75 → CI).

## Technical Requirements
`HealthTrackerUITests/`, `.github/scripts/ui-test-selection.sh`.

## Input Dependencies
Tasks 1–3.

## Output Artifacts
Updated tests and map.

## Implementation Notes
<details>
Write a few tests, mostly integration; test custom logic and critical flows, not framework behaviour; combine scenarios; no per-CRUD tests. Use `scroll(to:in:)`, `waitUntilSettled`, the wait helpers; never `swipeUp`, never `XCTNSPredicateExpectation`. Evidence tests named `testEvidence…`, `setAppearance(_:in:)` to switch scheme.
</details>
