---
id: 4
group: "ui-test"
dependencies: [2]
status: "completed"
created: 2026-12-04
skills:
  - xcuitest
complexity_score: 3
---
# Screenshot a search for a previously excluded food

## Objective
The reference foods UI test searches for "pizza" and captures a screenshot of realistic results on iOS and macOS.

## Skills Required
XCUITest.

## Acceptance Criteria
- [ ] `ReferenceFoodsTests` searches Foods for "pizza", waits for a known pizza reference row, and attaches a screenshot.
- [ ] The test passes on a Mac VM for macOS and iOS (`scripts/mac-vm/run.sh` with `-only-testing:HealthTrackerUITests/ReferenceFoodsTests`), or in CI when no VM is free.

## Technical Requirements
`HealthTrackerUITests/ReferenceFoodsTests.swift`, existing helpers in `UITestSupport.swift`.

## Input Dependencies
Task 2's catalogue (the pizza row's ID).

## Output Artifacts
Screenshots for the PR.

## Implementation Notes
<details>
Reuse the existing "apple" search step's pattern (`search(_:in:)`, `element`, `attachScreenshot`). Never use swipeUp/swipeDown or sleep.
</details>
