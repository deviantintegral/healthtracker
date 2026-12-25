---
id: 6
group: "tests"
dependencies: [3, 4]
status: "completed"
created: 2026-12-16
skills:
  - xcuitest
complexity_score: 5
execution_profile: "standard-implementation"
---
# Update existing UI tests for detail-first Foods and the new toolbar

## Objective
Keep every existing UI test passing after tasks 3 and 4, by routing row taps that meant "edit" and presses of the old toolbar buttons through two shared helpers.

## Skills Required
XCUITest on iPhone, iPad and macOS.

## Acceptance Criteria
- [ ] `HealthTrackerUITests/UITestSupport.swift` gains `openFoodEditor(_ name: String, in:)` (iPhone/compact: tap `food-row-<name>`, then `food-detail-edit`; where a tap selects (iPad regular): press the row then `inspector-food-edit`; Mac: as callers do today) and `pressFoodsAddItem(_ identifier: String, label:in:)` (iOS: open `foods-add-menu`, press the item; Mac: `pressToolbarButton`).
- [ ] Every caller that tapped a food row expecting an editor, or pressed `add-food`, `add-recipe`, `import-recipe…` or toggled `foods-favorites-filter` as a button, uses the helpers or the filter menu (grep `food-row-`, `"add-food"`, `"add-recipe"`, `import-recipe`, `foods-favorites-filter` across `HealthTrackerUITests/`). Rows tapped for other reasons (Add Food pickers, Log) are left alone.
- [ ] `FoodsWeightInspectorTests.testFoodsInspector` checks the inspector's Log… (`food-detail-log`) opens the Log… sheet and Cancel closes it.
- [ ] `scripts/mac-vm/run.sh ios --changed` and `macos --changed` pass (exit 75: note it, mark the PR ready and let CI run).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
UI test rules from CLAUDE.md and README "UI test selection"; no new evidence tests here.

## Input Dependencies
Tasks 3 and 4 (new identifiers and behaviour).

## Output Artifacts
Helpers used by task 7; a green existing suite.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration. Test critical user workflows and integration points; don't test framework behaviour, trivial getters or static configuration; combine related scenarios; don't add one test per operation.

- The classes that reference `food-row-` are listed by `grep -rln "food-row-" HealthTrackerUITests`; read each use and decide whether it meant edit.
- iPhone vs iPad: use the existing `hasInspector` (see `FoodsWeightInspectorTests`) to branch.
- Keep each helper short with a doc comment saying why it branches.
</details>
