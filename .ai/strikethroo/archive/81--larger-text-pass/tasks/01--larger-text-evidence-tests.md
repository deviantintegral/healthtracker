---
id: 1
group: "phase-1-evidence"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - xcuitest
complexity_score: 5
complexity_notes: "One skill and one new file following existing evidence tests; the work is navigation at the largest text size, which can need extra scrolling."
execution_profile: "standard-implementation"
---
# Larger-text evidence tests (phase 1)

## Objective
Add iPhone evidence tests at `UICTContentSizeCategoryAccessibilityXXXL` for Log (with the Log Again banner), Add Food, the amount screen, Foods with To Review, a food's detail and form, Check Label, the scan review with a flag, Weight with the Log Weight form, and Trends, and fix My Goals' mid-push capture (C24).

## Skills Required
`xcuitest`: XCUITest evidence tests using the shared helpers in `UITestSupport.swift`.

## Acceptance Criteria
- [x] New `HealthTrackerUITests/LargerTextTests.swift`, all inside `#if os(iOS)`, with a doc comment; every test is named `testEvidence…`, launches once per seed with `-ui-appearance light` and `-UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL`, and asserts nothing beyond reaching its screens.
- [x] Screens covered, one screenshot or more each, named "<Screen> at the largest text size": Log (top and scrolled), Log Again banner, Add Food start list and search results with stars, amount screen (presets, unit picker, scrolled to the bottom), Foods with To Review, a food's detail (if plan 75 added one) and form (scrolled through), Check Label, scan review with its flag (scrolled through), Weight and the Log Weight form, Trends for each range.
- [x] Every screenshot is taken after the screen has settled (`waitUntilSettled` or a post-push element), never during a push or banner animation.
- [x] `SettingsTests.testEvidenceMyGoalsLargerText` waits with `waitUntilSettled(element("settings-form", in: app))` before "My Goals at the largest text size", and adds a screenshot scrolled to the Birth Date row.
- [x] `UITestSupport.swift` and app code are unchanged (`git diff --stat origin/main` lists only the two test files, the class's line in `ui-test-budget.txt` and plan files).
- [x] `scripts/check-ui-test-map.sh` passes.
- [x] `scripts/mac-vm/run.sh ios -only-testing:HealthTrackerUITests/LargerTextTests -only-testing:HealthTrackerUITests/SettingsTests/testEvidenceMyGoalsLargerText` passes (or exits 75: then CI runs them on the ready PR), with no build warnings.

## Technical Requirements
- Seeds (plan Clarifications): `-seed-sample-data YES` for Log, Log Again, Add Food and amount; `-seed-pending-scans YES` with `-stub-label-scanner YES` for Foods, the food form and Check Label; `-stub-label-scanner YES` for the scan review; `-seed-weight-goal full` for Weight; `-seed-trends YES` for Trends. Use the seeds as they stand after plans 67–80 and 83.
- Each test stays within the 5-minute execution allowance; split a test rather than set `executionTimeAllowance`.

## Input Dependencies
Plans 67–80 and 83 merged (the screens as they will ship).

## Output Artifacts
`LargerTextTests.swift`, the C24 fix, and a test run whose `ui-media` holds every screenshot, for task 2.

## Implementation Notes
<details>
<summary>Guidance</summary>

- Model on `TodayTests.testEvidenceLargeTextAndDarkModeScreenshots` and `SettingsTests.testEvidenceMyGoalsLargerText`. Use `launchApp(arguments:)`, `select(section:title:in:)`, `search(_:in:)`, `openScanFoodPhotos(in:)`, `scroll(to:in:maxDrags:)` (raise `maxDrags`, e.g. 16, at this size), `waitUntilSettled(_:)`, `attachScreenshot(named:app:)`.
- Log Again: open an earlier day in the Log (sample data has three weeks), open a meal's Meal Actions (`meal-actions-<Meal>`) and choose Log Meal Again Today (`meal-log-again`), then wait for `log-again-confirmation`. If plans 70 or 72 added an Undo banner on the Log or Add Food, photograph it too while it shows.
- Scan review: follow `ScanFlowTests.stubbedScanPrefillsAFlaggedFoodThatSaves` (Foods → Scan Food → `capture-use-sample` …) to reach the review form; cancel it at the end.
- Check Label: in Foods' To Review, open the peanut butter correction; its form is `correction-form`.
- Don't switch colour schemes or relaunch for one: light only (plan Clarifications).
- Look up identifiers in the app code as they are when this runs; the findings' identifiers may have changed in plans 67–80.
</details>

## Noteworthy Events
- [2026-12-25] Passed on a Mac VM's iPhone 17 simulator with no build warnings: six `LargerTextTests` (25 to 137 s each) and `testEvidenceMyGoalsLargerText` (48 s).
- [2026-12-25] The amount screen has no presets any more (plan 68): the stepper and Unit menu are photographed instead. Run directly by one agent instead of the routed second one.
- [2026-12-25] `LargerTextTests` has a budget line of no launches, because it holds no gate test.
