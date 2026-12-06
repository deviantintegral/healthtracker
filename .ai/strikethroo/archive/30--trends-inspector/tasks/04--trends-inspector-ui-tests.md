---
id: 4
group: "ui-tests"
dependencies: [3]
status: "completed"
created: 2026-12-06
skills:
  - xcuitest
complexity_score: 4
execution_profile: "standard-implementation"
---
# UI tests and screenshots for the Trends inspector

## Objective
Cover clicking a chart, Previous/Next and weekly ranges with a macOS and iPad UI test, and attach the screenshots the plan's Self Validation lists.

## Skills Required
XCUITest.

## Acceptance Criteria
- [ ] A `TrendsTests` test (skipped on iPhone) checks: the default latest day; a clicked day on Month changes the inspector title; Next then Previous return to it (numbered screenshots); ⌘[ steps on the Mac; a clicked week on 6 Months shows "Week of".
- [ ] The empty-store test checks the inspector shows a day with nothing logged on Mac and iPad.
- [ ] Uses only the shared wait helpers (no predicate expectations, no swipes, no sleeps).
- [ ] Passes on the Mac VM (macOS and iPad) and in CI.

## Technical Requirements
`HealthTrackerUITests/TrendsTests.swift`. `TrendsTests` is already in the iPad list.

## Input Dependencies
Task 3.

## Output Artifacts
Screenshots in CI's `ui-media` artifact for the PR.

## Implementation Notes
<details>
Test philosophy: "write a few tests, mostly integration"; one flow test rather than one per button. Screenshots in light mode with `-seed-trends YES`.
</details>
