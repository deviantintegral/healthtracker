---
id: 7
group: "pr-1-import-sheet"
dependencies: [6]
status: "pending"
created: 2026-12-10
skills:
  - xcuitest
  - ci-config
complexity_score: 5
execution_profile: "standard-implementation"
---
# Retire the import sheet's redundant UI tests; map line and docs

## Objective
Finish PR 1: retire only the `RecipeImportTests` assertions the ledger proves redundant, add the map line for the new sources folder, the CLAUDE.md descriptive line and README lines, then mark PR 1 ready and merge it when CI is green.

## Skills Required
XCUITest reading; CI selection scripts and docs.

## Acceptance Criteria
- [ ] Every deleted assertion has a final ledger row naming a passing lower-level test (run by name) and a remaining wiring assertion; the import journey stays a gate test; screenshots of a retired test move to the class's evidence tests.
- [ ] `ui-test-selection.sh` gains one line before `Packages/HealthCore/` for `Packages/HealthCore/Sources/HealthScreenModels/` naming `RecipeImportTests RecipeTests MealRecipeTests RecipeSharingTests FoodsWeightInspectorTests`; `bash .github/scripts/test-ui-test-selection.sh` and `scripts/check-ui-test-map.sh` pass; the durations table and quarantine list stay consistent.
- [ ] CLAUDE.md gains only the descriptive line (plan "Documentation") and the new product in the watch bullet; README mentions the target.
- [ ] PR 1 gets the `ui-evidence` label, is marked ready after VM checks, and is squash-merged when CI is green.

## Technical Requirements
Check `gh pr diff 292` before editing `HealthTrackerUITests/Recipe*`; avoid overlapping plan 65's helper-loop edits.

## Input Dependencies
Task 6.

## Output Artifacts
Merged PR 1.

## Implementation Notes
<details>
- Plan: "Retiring UI tests", "The map line and the tables", "Documentation".
- No new XCUITest; no `executionTimeAllowance` raised; nothing folded into a quarantined test.
</details>
