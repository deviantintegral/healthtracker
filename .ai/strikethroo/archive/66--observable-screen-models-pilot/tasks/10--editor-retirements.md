---
id: 10
group: "pr-2-recipe-editor"
dependencies: [9]
status: "pending"
created: 2026-12-10
skills:
  - xcuitest
complexity_score: 4
execution_profile: "standard-implementation"
---
# Retire the editor's redundant UI tests and merge PR 2

## Objective
Retire only the `RecipeTests`, `MealRecipeTests` and editor parts of `RecipeImportTests` that the ledger proves redundant, keep one editor journey, then mark PR 2 ready and merge it when CI is green.

## Skills Required
XCUITest reading.

## Acceptance Criteria
- [ ] Every deleted assertion has a final ledger row with a passing lower-level test run by name and a kept wiring assertion; screenshots moved to evidence tests; focus and selection tests stay.
- [ ] Durations table, quarantine list and map stay consistent; `bash .github/scripts/test-ui-test-selection.sh` and `scripts/check-ui-test-map.sh` pass.
- [ ] PR 2 labelled `ui-evidence`, VM-checked, ready, squash-merged on green CI.

## Technical Requirements
Check plan 65's diff before editing `HealthTrackerUITests/Recipe*`.

## Input Dependencies
Task 9.

## Output Artifacts
Merged PR 2.

## Implementation Notes
<details>
- Plan: "Retiring UI tests". No new XCUITest; no allowance raised.
</details>
