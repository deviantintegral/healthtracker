---
id: 4
group: "tests-docs"
dependencies: [3]
status: "completed"
created: 2026-12-05
skills:
  - xcuitest
  - documentation
complexity_score: 4
---
# Seed, UI test, screenshots and docs

## Objective
Seed the soup with a dish photo and 4 stars, add a `RecipeTests` flow for photo and rating with screenshots on iOS and macOS (light and dark), and document the feature.

## Skills Required
XCUITest and documentation.

## Acceptance Criteria
- [ ] `UITestSeed.seedRecipes` saves "Tomato lentil soup" with a drawn (redistributable) dish photo and rating 4 through `RecipeStore.save`.
- [ ] A new `RecipeTests` test: open a recipe without a photo ("Recipes 12 Recipe without a photo"), add a photo (stub camera), rate it ("Recipes 13 Recipe with photo and rating"), save, assert the row shows the photo and rating ("Recipes 14 Foods with a rated recipe"), reopen, clear the rating and remove the photo, save; on macOS one ⌘Z restores them.
- [ ] Dark versions in `testDarkModeScreenshots`.
- [ ] README Recipes bullet, architecture note and iCloud check; `docs/backup-format.md` `rating` and recipe `thumbnail`.
- [ ] Targeted UI tests pass on a Mac VM (macOS and iOS) and in CI.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/App/UITestSeed.swift`, `HealthTrackerUITests/RecipeTests.swift`, `README.md`, `docs/backup-format.md`.

## Input Dependencies
Task 3's editor identifiers.

## Output Artifacts
Screenshots in CI's `ui-media` artifact.

## Implementation Notes
<details>
Use the shared scroll and wait helpers; never `swipeUp()`/`swipeDown()` or `sleep`. Test philosophy: write a few tests, mostly integration; one end-to-end flow covers add, rate, save, reopen, clear and undo.
</details>
