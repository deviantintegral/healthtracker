---
id: 5
group: "ui-tests"
dependencies: [3, 4]
status: "completed"
created: 2026-12-09
skills:
  - xcuitest
  - swift
complexity_score: 5
execution_profile: "standard-implementation"
---
# Update UI tests for the new amount screen and add evidence tests

## Objective
Update every UI test that drives the amount screen for the g/ml layout. Add gate tests for the new default, the presets, the inspector not saving unchanged amounts, and the Package toggle, and add evidence screenshots.

## Skills Required
XCUITest and Swift.

## Acceptance Criteria
- [ ] `HealthTrackerUITests/UITestSupport.swift` has helpers to set an amount (unit and number) and to tap a preset.
- [ ] These classes use the new defaults and units: `AddFoodTests`, `QuickLoggingTests`, `InspectorTests`, `RecipeTests`, `ReferenceFoodsTests`, `BarcodeTests`, `ScanFlowTests`, `DuplicateFoodTests`, `EmptyMealsTests` and `TodayTests`, plus any other class that uses `entry-amount`, the "Unit" picker or serving names (grep for them).
- [ ] New gate tests:
  - Add Food for a seeded food with a 30 g serving and a 500 g package opens at 30 g with Serving and Package presets. Tapping Package shows 500 g, and Save logs "500 g".
  - After logging 45 g, Add Food opens at 45 g.
  - In the macOS and iPad inspector, selecting a seeded entry stored as servings shows it in grams. Moving focus away leaves Edit > Undo unavailable, or its action name unchanged. A preset tap gives "Undo Change Amount".
  - In the food form, turning Package on for one size turns it off for another, and the amount screen then shows "Package · …".
- [ ] Evidence tests named `testEvidence…` capture the amount screen with presets, the no-weight fallback, the inspector and the food form's Package toggle. They launch once per seed and switch the colour scheme in place with `setAppearance(_:in:)`.
- [ ] `HealthTracker/App/UITestSeed.swift` seeds a food with serving and package kinds, a "1 slice" food with no weight, and an entry stored as servings. Change `HealthTracker/Backup/SampleData.swift` too where that helps the screenshots.
- [ ] `scripts/mac-vm/run.sh ios --changed` and `scripts/mac-vm/run.sh macos --changed` pass. If either exits 75, say so, and CI verifies it. Report the results honestly, naming any failing tests.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- README "UI test selection" and CLAUDE.md's UI test rules: evidence tests only take screenshots, and each test runs in 5 minutes or less. `.github/scripts/ui-test-selection.sh` maps files to test classes. This plan adds no feature folder, so the map shouldn't need to change. If the script has a `--check` option, run it to confirm.
- Accessibility identifiers from tasks 3 and 4: `entry-amount`, `inspector-amount`, `amount-preset-serving`, `amount-preset-package`, `amount-preset-<index>` and `food-serving-package-<index>`.

## Input Dependencies
Tasks 3 and 4.

## Output Artifacts
Updated and new UI tests, and screenshots as XCUITest attachments for the PR.

## Implementation Notes
<details>
<summary>Guidance</summary>

- Test philosophy: write a few tests, mostly integration. Test critical user workflows and edge cases. Don't test framework behaviour or trivial UI. Combine related scenarios in one test where natural, for example one test that covers the default, a preset and Save.
- Copy the pattern of the existing evidence tests (`grep -rn "func testEvidence" HealthTrackerUITests`).
- Don't commit: the orchestrator commits each phase.
</details>
