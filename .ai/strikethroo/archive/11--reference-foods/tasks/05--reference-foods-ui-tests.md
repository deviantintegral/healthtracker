---
id: 5
group: "app"
dependencies: [4]
status: "completed"
created: 2026-12-04
skills:
  - xcuitest
  - github-actions
complexity_score: 4
---
# ReferenceFoodsTests UI tests and iPad screenshots

## Objective
Drive the reference-food flows on iOS and macOS with screenshots in light and dark mode, and add the test to the existing iPad screenshot step.

## Skills Required
XCUITest; GitHub Actions.

## Acceptance Criteria
- [ ] `ReferenceFoodsTests` searches "apple" (en_CA), opens a detail, adds it to My Foods and sees its Source row; logs a reference flour by "1 cup" from Add Food and undoes it; opens Food Data Sources; on macOS uses Food > Add to My Foods and Help > Food Data Sources.
- [ ] Screenshots are kept as attachments (light and dark) and the iPad step runs the test; `actionlint` is clean.
- [ ] CI passes on iOS and macOS.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Existing `UITestSupport.swift` helpers and seed arguments.

## Input Dependencies
Task 4.

## Output Artifacts
`ui-media` screenshots for the PR.

## Implementation Notes
<details>

- Test philosophy: write a few tests, mostly integration. One test class covering the critical flows.
</details>
