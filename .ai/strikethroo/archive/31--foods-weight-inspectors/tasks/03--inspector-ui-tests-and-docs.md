---
id: 3
group: "verification"
dependencies: [1, 2]
status: "completed"
created: 2026-12-06
skills:
  - xcuitest
complexity_score: 5
execution_profile: "standard-implementation"
---
# Foods and Weight inspector UI tests and README

## Objective
UI tests on macOS and iPad that check the Foods and Weight inspectors and take the plan's screenshots, existing tests moved off the Edit Weight sheet where the inspector replaces it, and one README sentence each for Foods and Weight.

## Skills Required
XCUITest on macOS and iPadOS.

## Acceptance Criteria
- [ ] New `HealthTrackerUITests/FoodsWeightInspectorTests.swift` (class `FoodsWeightInspectorTests`), skipped on iPhone, added to the iPad list in `.github/scripts/ui-test-selection.sh`.
- [ ] Weight test (launch `-seed-trends YES -seed-health-weight YES -ui-appearance light`): select an app weight → inspector shows `inspector-weight-value`; change the value and press Return → the row's value changes; on Mac ⌘Z restores it; numbered screenshots for select → change → undo. Select the Health weight (`weight-row-health`) → `inspector-weight-readonly` exists and `inspector-weight-value` doesn't. Several selected (⌘-click on Mac; skip on iPad if selection of several needs edit mode) → `inspector-multiple`. Double-click (Mac) / Edit… (iPad context menu) opens the inspector, not the sheet (`weight-save` absent).
- [ ] Foods test (launch `-seed-recipes YES`): nothing selected → `inspector-empty`; the recipe "Tomato lentil soup" → title, `inspector-food-photo` and an ingredient row; a plain food ("Lentils, cooked") → `inspector-food-logged`; `inspector-food-edit` opens the recipe editor/food form sheet; search "apple" → select a reference row → `inspector-reference-add`; several selected on Mac → `inspector-multiple`. Screenshots of each state.
- [ ] Existing tests that expect the Edit Weight sheet on Mac/iPad from double-click or Edit… are updated; iPhone keeps the sheet. `HealthUITests` stays valid on iPad.
- [ ] README Foods and Weight: one sentence each.
- [ ] `bash .github/scripts/ui-test-selection.sh ipad FoodsWeightInspectorTests` prints `-only-testing:HealthTrackerUITests/FoodsWeightInspectorTests`.
- [ ] Waits use `waitForExistence`/`waitToExist`/`waitToDisappear`/`wait(for:toEqual:)` helpers; no `sleep`, no `XCTNSPredicateExpectation`, no `swipeUp`/`swipeDown`.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTrackerUITests/UITestSupport.swift` helpers (`launchApp`, `select(section:)`, `element`, `press`, `attachScreenshot`, `scroll(to:in:)`, `pressToolbarButton`), and `HealthTrackerUITests/InspectorTests.swift` for the pattern (its private helpers `waitForText`, `replaceText`, `exists`, `waitUntilGone` may be copied or moved to `UITestSupport.swift`).

## Input Dependencies
Tasks 1 and 2: identifiers listed in their Output Artifacts.

## Output Artifacts
The test class, the iPad list entry, README edits.

## Implementation Notes
<details>
<summary>Detailed guidance</summary>

Test philosophy: write a few tests, mostly integration. Test critical user workflows (editing a weight in place, read-only Health weight, Edit… opening the editor) and the states the plan screenshots; don't test framework behaviour. Combine scenarios into a few test methods.

- Screenshots-only checks go into a `testEvidence…` method (dark mode not required by the plan; light mode only). Behaviour assertions go in normal tests.
- On iPad a tap on a row selects it where the inspector is available. Context menu: `element.press(forDuration: 1)` then the "Edit…" button, as `InspectorTests.testSelectionStatesAndShowHide` does.
- Weight rows: app weights have identifier `weight-row-value` on their value text; the Health row `weight-row-health`. With `-seed-trends`, the newest weight is first; press the first `weight-row-value`.
- Replacing the value: copy `replaceText(in:with:)` from InspectorTests (⌘A then type + Return on Mac; double tap then type on iPad). Read the new value from the first row's `weight-row-value` label.
- Foods rows: `food-row-<name>`; reference rows `reference-row-<id>` (query by identifier prefix `BEGINSWITH 'reference-row-'` and take firstMatch). The search field: `app.searchFields.firstMatch`.
- Recipe editor sheet identifier: check `RecipeEditor.swift` for a save/cancel identifier (e.g. `recipe-save`) and close it with Cancel.
- README: in the Recipes or Logging area find where Foods and Weight are described (search for "Foods" / "Weight" in the feature sections near the top) and add: "On the Mac and iPad, the inspector shows the selected food's details, with Edit… for its editor." and "On the Mac and iPad, the inspector edits the selected weight in place; a weight from Apple Health is shown read-only." If there's no Foods/Weight paragraph, add the sentences where the Log inspector is described.
- Search the UI tests for flows that double-click a weight or press Edit… on a weight on Mac/iPad (`grep -rn "weight-save\|Edit Weight" HealthTrackerUITests`) and move them to the inspector when not on iPhone.
</details>
