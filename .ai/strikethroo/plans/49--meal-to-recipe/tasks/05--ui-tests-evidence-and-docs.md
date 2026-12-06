---
id: 5
group: "ui-tests"
dependencies: [4]
status: "in-progress"
created: 2026-12-06
skills:
  - xcuitest
  - technical-writing
complexity_score: 5
execution_profile: "standard-implementation"
---
# UI tests, evidence screenshots and README for Save as Recipe…

## Objective
Prove the feature end to end with a gate UI test (iOS and macOS), capture the evidence screenshots, map the new test class in the UI test selection, and document the feature in the README.

## Skills Required
XCUITest, technical writing.

## Acceptance Criteria
- [ ] New `HealthTrackerUITests/MealRecipeTests.swift` (`final class MealRecipeTests: XCTestCase`), launched with `-seed-quick-logging YES -stub-label-scanner YES` (and a seed for a deleted-food entry, see notes):
  - Gate test: yesterday's Lunch three-dot menu → Save as Recipe… → the editor shows each entry as an ingredient (`recipe-ingredient-<name>`), servings "1", and the stub's suggested name replaces the default; Save; the recipe appears in Foods (`food-row-<name>`); on macOS ⌘Z removes it. The meal's entries are unchanged.
  - Gate test: with `-stub-recipe-name-delay 3`, typing into the name immediately keeps the typed name after the delay; Cancel saves nothing (no new food row).
  - Gate test: a deleted-food entry appears as "<Name> (deleted)" and Save is enabled.
  - macOS gate test: select two entries of one meal, ⌥⇧⌘R opens the editor with only those two ingredients; with entries from two meals selected, Food > Save Meal as Recipe… is disabled.
  - `testEvidence…` test(s): the meal menu with Save as Recipe…, the pre-filled editor in light and dark (`setAppearance(_:in:)`, on iOS before presenting the sheet), on macOS the selection context menu and the Food menu; numbered screenshots meal → editor → Save → recipe in Foods → logged.
- [ ] `.github/scripts/ui-test-selection.sh`: `MealRecipeTests` added to the map's `log`, `foods` and `recipes` class lists (and any `HealthTracker/Scanning/` entry), and to the iPad list (the iPad's selection menu matters). `bash .github/scripts/ui-test-selection.sh --check` passes and `bash .github/scripts/test-ui-test-selection.sh` still passes (update its fixtures only if they enumerate those lists).
- [ ] README "Recipes": a **From a meal** bullet (Save as Recipe… in a meal's menu or for selected foods of one meal, Food > Save Meal as Recipe… ⌥⇧⌘R on the Mac, what's pre-filled, the on-device name suggestion and its fallback, deleted foods kept as "(deleted)", the meal unchanged). README "Label scanning": the on-device model also suggests recipe names, with no network.
- [ ] On the Mac VM: `scripts/mac-vm/run.sh macos -only-testing:HealthTrackerUITests/MealRecipeTests` and `scripts/mac-vm/run.sh ios -only-testing:HealthTrackerUITests/MealRecipeTests` pass (gate tests; add `--evidence` once to check the evidence test). Exit 75 = no VM free: report it.

## Technical Requirements
Use `UITestSupport.swift` helpers (`launchApp`, `press`, `element`, `scroll(to:in:)`, `waitUntilSettled`, `waitForExistence`/`waitForNonExistence`, `setAppearance`, `attachScreenshot`). Never `swipeUp()`/`swipeDown()`, never `sleep`, never `XCTNSPredicateExpectation`/`expectation(for:evaluatedWith:)`. Each test under 5 minutes. Never run `osascript` on a VM guest.

## Input Dependencies
Task 4: the feature and its identifiers (`meal-actions-<Type>`, `meal-save-as-recipe`, `log-save-as-recipe`, `recipe-name`, `recipe-save`, `recipe-ingredient-<name>`, `recipe-servings`), the stub suggester and `-stub-recipe-name-delay`.

## Output Artifacts
UI tests and screenshots for the PR, the selection map entry, README sections.

## Implementation Notes
<details>
<summary>Details</summary>

- Read CLAUDE.md "UI tests" and the brief rules above. Look at `QuickLoggingTests.swift` for the meal menu helpers (`mealMenuItem`, `visibleMenuItem`, `previousDay`) and at `RecipeTests.swift` for the recipe editor's identifiers and scrolling (`recipe-form`).
- Deleted-food entry: add an opt-in seed argument in `HealthTracker/App/UITestSeed.swift`, e.g. `-seed-deleted-food-entry YES`, that (with quick logging) adds to yesterday's Lunch an entry for a food named "Homemade granola" and then deletes that food (so the entry keeps its snapshot). Only this test passes the argument, so other tests are unaffected. Check the seed's lunch contents (`seedQuickLogging`) for the ingredient names to assert.
- The stub name: whatever task 4's stub returns (read `LabelScanService.swift`).
- Default name check in the delayed test: before typing, the name field's value is "Lunch, <date>" (assert it starts with "Lunch, ").
- On iOS the Lunch menu is the meal header's `Menu` (`meal-actions-Lunch`), with items as `app.buttons["Save as Recipe…"]`.
- README: find the "Recipes" and "Label scanning" sections; match the README's existing tone and bullet style (short, user-facing).
- Test philosophy: write a few tests, mostly integration; one gate flow per behaviour, combined where it keeps each test under 5 minutes.
</details>
