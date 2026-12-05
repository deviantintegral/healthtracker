---
id: 7
group: "app"
dependencies: [6]
status: "completed"
created: 2026-12-05
skills:
  - xcuitest
  - documentation
complexity_score: 5
---
# UI tests, screenshots and README

## Objective
UI tests on iOS and macOS for link and photo import, resolving an unresolved row, saving and reopening, and a hand-made recipe's method and link with the invalid-link footer; screenshots for the PR; README "Recipe import" section.

## Skills Required
XCUITest, documentation.

## Acceptance Criteria
- [ ] UI tests pass on the Mac VM (macOS and iOS) and CI, using `scroll(to:in:)` and the shared wait helpers, no `swipeUp`/`sleep`.
- [ ] Screenshots attached for the sheet states, pre-filled editor, Method and Source, and saved recipe.
- [ ] README "Recipe import" section.

## Technical Requirements
XCTest UI testing.

## Input Dependencies
Task 6.

## Output Artifacts
`HealthTrackerUITests/RecipeImportTests.swift`, README section.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration; cover the critical flows, not one test per control.
</details>
