---
id: 3
group: "app"
dependencies: [2]
status: "completed"
created: 2026-12-05
skills:
  - swiftui
  - xcuitest
complexity_score: 4
---
# Foods row warning, seed data, UI test and README

## Objective
Show the warning on a flagged recipe's Foods row, seed a stale recipe, cover the flow with a UI test on iOS and macOS, and document it.

## Skills Required
SwiftUI and XCUITest.

## Acceptance Criteria
- [x] A reusable view (`StaleIngredientsWarning`) shows the orange `exclamationmark.triangle.fill` icon plus text, identifier `food-attention-<recipe name>`, wrapping rather than truncating; `FoodRow` adds it with one line.
- [x] A new `-seed-stale-recipe` seed (separate from `seedRecipes`, so the other recipe tests' Foods list still fits an iPhone screen) adds "Overnight oats" with 80 g of "Rolled oats" whose label then becomes "1 packet" without a weight, via `RecipeStore.foodDidChange`.
- [x] A `RecipeTests` UI test asserts the warning, attaches "Recipes 10 Foods with a stale ingredient" and "Recipes 11 Stale ingredient in the editor", fixes the amount to 1 packet, saves, asserts the warning is gone; removes a convertible ingredient's serving weight through Edit Food and asserts the warning appears without relaunch; on macOS ⌘Z clears it. A dark-mode test screenshots the flagged row and editor.
- [x] README Recipes "Recalculate" documents the flag.
- [x] Builds without warnings on the Mac VM; the new UI tests pass on macOS and iOS.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/Foods/FoodsView.swift`, a new file under `HealthTracker/Foods/`, `HealthTracker/App/UITestSeed.swift`, `HealthTrackerUITests/RecipeTests.swift`, `README.md`.

## Input Dependencies
Task 2.

## Output Artifacts
UI and screenshots for the PR.

## Implementation Notes
<details>
Keep the `FoodRow` change to one line (plans 18 and 31 also touch it). Expose the warning as its own view so plan 31's Foods inspector can reuse it.
UI tests: never swipe; use the shared helpers and waits.
</details>
