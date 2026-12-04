---
id: 5
group: "ui"
dependencies: [4]
status: "completed"
created: 2026-12-04
skills:
  - xcuitest
  - github-actions
complexity_score: 4
---
# Recipe UI test, screenshots and iPad CI registration

## Objective
Drive the build-and-log flow in a UI test on iOS and macOS, take light and dark screenshots of every recipe screen, and register the test with the existing iPad screenshot CI step.

## Skills Required
XCUITest; GitHub Actions.

## Acceptance Criteria
- [x] `-seed-recipes` seeds realistic foods and a recipe with a deleted ingredient.
- [x] The test builds a recipe from two Foods, builds a second recipe containing the first, logs a serving of the outer recipe and checks Today's food energy, then edits an ingredient and checks the recipe's per-serving energy changes while Today doesn't.
- [x] Screenshots: Foods list with recipes, recipe editor (filled, empty state, "(deleted)" ingredient), Log, in light and dark; on macOS File > New Recipe (⇧⌘N) and undo are exercised.
- [x] The iPad step runs `RecipeTests`; `actionlint .github/workflows/ci.yml` reports nothing.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
XCTest; existing `UITestSupport.swift` helpers and `ui-media` export.

## Input Dependencies
Task 4.

## Output Artifacts
`HealthTrackerUITests/RecipeTests.swift`; CI media for the PR.

## Implementation Notes
<details>

- Test philosophy: write a few tests, mostly integration. One flow test plus a dark-mode screenshot test.
</details>
