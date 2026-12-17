---
id: 7
group: "ui-tests"
dependencies: [5, 6]
status: "completed"
created: 2026-12-16
skills:
  - xcuitest
complexity_score: 5
execution_profile: "standard-implementation"
---
# Add QuickCaloriesTests gate and evidence tests, and map them

## Objective
Prove the flows end to end on iOS and macOS and capture screenshots and a video for the PR (plan: Self Validation 4–6).

## Skills Required
XCUITest.

## Acceptance Criteria
- [x] New `HealthTrackerUITests/QuickCaloriesTests.swift` gate tests: log Pizza (260 kcal × 2) from Add Food's toolbar and assert the meal header shows 520 kcal; log from a meal's ⋯ menu into an empty meal; on macOS, Food > Log Quick Calories… (⌥⌘E) then edit the entry in the inspector and Undo (Edit > Undo restores the old energy).
- [x] Evidence test `testEvidenceQuickCalories` (launches once per seed, switches colour scheme in place with `setAppearance(_:in:)`): empty form, filled form with total, edit mode, Add Food no-results with its Quick Calories action, the meal menu; iOS and macOS. A larger-text run uses `-UIPreferredContentSizeCategoryName`.
- [x] Helpers stay in the class; `UITestSupport.swift` is not changed unless a helper is truly shared.
- [x] `.github/scripts/ui-test-selection.sh`: `QuickCaloriesTests` added to the `log` group; `.github/scripts/ui-test-selection.sh --check` reports nothing unmapped.
- [ ] `scripts/mac-vm/run.sh ios --changed` and `macos --changed` pass (exit 75: mark the PR ready and let CI run). Record a video of Add Food → Quick Calories → logged for the PR. (macOS --changed passed; iOS --changed failed only the known pre-existing AddFoodTests VM failure; no video — screenshots from CI ui-media instead.)

## Technical Requirements
README "UI test selection" rules; 5-minute execution allowance per test.

## Input Dependencies
Tasks 5 and 6.

## Output Artifacts
Gate and evidence tests, screenshots and video for the PR.

## Implementation Notes
<details>
- Use the identifiers from task 5. Existing patterns: `AddFoodTests`, `EmptyMealsTests`, `InspectorTests`.
- Meaningful tests only ("write a few tests, mostly integration"): test custom business logic, critical workflows and data transformations, edge cases and error conditions, and integration points. Do not test framework behaviour, trivial getters or static configuration. Combine related scenarios.
</details>
