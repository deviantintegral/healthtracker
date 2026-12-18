---
id: 6
group: "ui-tests"
dependencies: [4, 5]
status: "completed"
created: 2026-12-16
skills:
  - xcuitest
complexity_score: 4
execution_profile: "standard-implementation"
---
# UI tests and evidence for the Trends changes

## Objective
Keep the Trends and Weight Goal gate tests passing with the new layout, assert the legend and Clear behaviour, and capture screenshots of every changed state on iOS and macOS.

## Skills Required
XCUITest with the project's gate and evidence test rules.

## Acceptance Criteria
- [x] `TrendsTests.checkSampleData`: after choosing a day, asserts the card's legend is still present and (iOS) that the Clear button removes the readout. Screenshots of Month and Year (the seed's Year view shows the clamp) stay.
- [x] `WeightGoalTests.testEvidenceWeightGoalScreens`: on Month expects `trends.weightGoalEdge` (not the line); chooses 6 Months and expects `trends.weightGoalLine`; scrolls to `trends.weightGoalSummary` below the chart; screenshots of both.
- [x] New screenshot-only states (e.g. no calorie goal without the footnote, Macros with a week chosen) go in a `testEvidence…` test that launches once per seed and uses `setAppearance(_:in:)`.
- [x] `.github/scripts/ui-test-selection.sh --check` reports no unmapped path.
- [x] `scripts/mac-vm/run.sh ios --changed` and `macos --changed` pass (exit 75: mark the PR ready and let CI run them).

## Technical Requirements
`HealthTrackerUITests/TrendsTests.swift`, `HealthTrackerUITests/WeightGoalTests.swift`, helpers in `HealthTrackerUITests/UITestSupport.swift`. No new seed.

## Input Dependencies
Tasks 4 and 5 (identifiers and behaviour).

## Output Artifacts
Passing gate tests and screenshots for the PR (plan 79 "UI evidence"), plus a short iPhone recording of choose, choose again, Clear.

## Implementation Notes
<details>
<summary>Details</summary>

- Test philosophy: write a few tests, mostly integration. Test critical user workflows; don't test framework behaviour or trivial getters. Extend existing flows rather than adding new launches.
- Legend presence: use the identifiers task 4 adds (`trends-weight-legend`, `trends-calories-legend`, `trends-macros-legend`).
- Each test has a 5-minute allowance; don't add relaunches only to change the colour scheme.
- After the code is final, add the `ui-evidence` label and re-run for iPad screenshots, then remove it (POST_EXECUTION.md).
</details>
