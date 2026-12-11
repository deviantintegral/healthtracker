---
id: 7
group: "test-code"
dependencies: [1, 2, 4]
status: "completed"
created: 2026-12-10
skills:
  - xcuitest
complexity_score: 6
complexity_notes: "Several small classes, each a short independent merge decision; kept in one task because each class is a few lines and they share the same rules."
execution_profile: "standard-implementation"
---
# Merge launches in the remaining classes, and TodayTests' ledger candidate

## Objective
Merge gate tests sharing launch settings in the classes the plan names besides Barcode/Scan/Duplicate: `ScrollingTests` (same launch twice), `DeveloperSettingsUITests`, the inspector classes (`TodayInspectorTests`, `FoodsWeightInspectorTests`, `InspectorTests`), `TodayTests`' two Add Food tests, and Mac-only menu tests that launch with their class's main flow's settings (survey every other class for these). Decide TodayTests' summary-state ledger candidate.

## Skills Required
Swift XCUITest.

## Acceptance Criteria
- [ ] Merge rules from task 5 hold for every merge; stages are `XCTContext.runActivity(named: "<former test name>")`.
- [ ] Left untouched in structure: `SmokeTests`; `RecipeImportTests`, `RecipeTests`, `MealRecipeTests`, `RecipeSharingTests` (plan 66's); the iPad-listed methods `BackupUITests/testExportRestoreAndRestorePreviousData`, `TodayTests/testSummaryStates`, `TodayTests/testSetGoalFromTheGoalRow` (not renamed, merged or extended); quarantined tests in `.github/scripts/ui-test-quarantine.txt`; `QuickLoggingTests.testAmountFieldTypesOverThePrefilledNumber`, `ReferenceFoodsTests.testSearchAddLogAndCredits`; evidence tests; every class name.
- [ ] Ledger: in `TodayTests.testSummaryStates`, a seeded state's launch (with its assertions) may be removed only when HealthCore's `remainingOrOverTheGoal` test (find its suite) asserts the same rule, passes by name on Linux (`swift test --filter remainingOrOverTheGoal` in `Packages/HealthCore`), the remaining state still asserts that the screen shows the rule's result, and that state's screenshots are taken elsewhere or aren't lost (if a screenshot would be lost, keep the state). Add a `ledger.md` row per removed state.
- [ ] `InspectorTests.swift` is edited only if PR #278 has merged into `origin/main` (check `gh pr view 278 --json state`); otherwise leave it and say so.
- [ ] Gate launches per class never go up; the total goes down.
- [ ] Mac VM: run each edited class with `scripts/mac-vm/run.sh macos -only-testing:HealthTrackerUITests/<Class> …` and `ios` likewise (75 = no VM: report and move on). Report class times.

## Technical Requirements
As task 5. Survey all classes for Mac-only (`#if os(macOS)`) gate tests whose launch args equal another gate test's in the same class; merge them as a platform-conditioned stage inside that flow.

## Input Dependencies
Task 1, task 2, task 4 (it edits `DeveloperSettingsUITests.swift`).

## Output Artifacts
Edited test files; ledger rows.

## Implementation Notes
<details>
- Start with a table across all classes not excluded above: test, gate/evidence, platform, args, iPhone time. Only merge where the rules hold; if in doubt, leave tests apart and note why in your report.
- Don't edit `BarcodeTests.swift`, `ScanFlowTests.swift`, `DuplicateFoodTests.swift` (tasks 5 and 6 are editing them in parallel), or `UITestSupport.swift`.
- Do not commit; the coordinator commits. Don't edit `scripts/mac-vm/`.
</details>
