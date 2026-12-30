---
id: 6
group: "testing"
dependencies: [3, 4, 5]
status: "completed"
created: 2026-12-29
skills:
  - xcuitest
complexity_score: 5
execution_profile: "standard-implementation"
---
# Extend the Today, inspector and Settings UI tests

## Objective
Prove the flow on iOS and macOS in existing launches, and take evidence (plan: Self Validation 4 and 5).

## Skills Required
xcuitest

## Acceptance Criteria
- [x] Seeds: `-seed-today-protein-goal`, `-seed-today-sodium-limit`, and a sodium value on one food in the `-seed-empty-meals` and `-seed-today-inspector` data.
- [x] The four gate tests the plan names are extended, with no new launch. `WeightGoalTests` is unchanged.
- [x] Evidence tests cover the states in light, dark and larger text.
- [x] `scripts/check-ui-test-map.sh` passes. The new seeds are in `docs/ui-tests.md`.

## Technical Requirements
AGENTS.md "UI tests". Use the shared helpers, never sleeps or `swipeUp`.

## Input Dependencies
Tasks 4 and 5's identifiers.

## Output Artifacts
UI coverage and screenshots.

## Implementation Notes
<details>
<summary>Details</summary>

- `TodayTests.testSummaryStates`, `testGoalSavesOnlyChanges` and `testEvidenceLargeTextAndDarkModeScreenshots`; `TodayInspectorTests.testSelectRowsAndSeeWhyInTheInspector` and its evidence test; `SettingsTests.testKeyboardDoneClearsTheLastField` and `testEvidenceMyGoalsLargerText`.
- Check that no other test counts nutrient rows or relies on those foods having no sodium.
- The goal's value is in the row's accessibility value on every platform.

Meaningful tests only ("write a few tests, mostly integration"): custom business logic, critical workflows and data transformations, edge cases and error conditions, integration points. No tests of framework behaviour, trivial getters or static configuration. Combine related scenarios.

</details>
