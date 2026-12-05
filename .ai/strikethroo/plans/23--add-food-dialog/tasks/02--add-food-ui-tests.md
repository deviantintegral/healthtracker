---
id: 2
group: "add-food-dialog"
dependencies: [1]
status: "completed"
created: 2026-12-05
skills:
  - xcuitest
complexity_score: 3
---
# UI tests and screenshots for the Add Food actions

## Objective
Add `HealthTrackerUITests/AddFoodTests.swift` covering the new paths and taking the PR's screenshots on iOS and macOS.

## Skills Required
XCUITest with the project's `UITestSupport` helpers.

## Acceptance Criteria
- [x] With `-seed-quick-logging YES`, open Add Food and attach screenshots (light and dark).
- [x] With `-stub-label-scanner YES`, search for a food that matches nothing, check `entry-no-results-scan-label`, press it, use the sample, save the food, save the amount, and check the entry is in the meal.
- [x] With an empty store, "No Foods" shows `entry-empty-scan-label` and it opens the scan sheet.
- [x] macOS: type a search and press Return; the scan sheet (`capture-use-sample`) doesn't open.
- [x] Existing `ScanFlowTests` and `DuplicateFoodTests` still pass.
- [x] Verification: `scripts/mac-vm/run.sh macos -only-testing:HealthTrackerUITests/AddFoodTests` and the `ios` equivalent pass.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
XCTest; no new dependency.

## Input Dependencies
Task 1's identifiers.

## Output Artifacts
The new test file and its screenshots in CI's `ui-media` artifact.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration. Test critical user workflows and integration points; don't test framework functionality, trivial code or obvious behaviour. Combine related scenarios into one test.

Use `press`, `element`, `waitToDisappear`, `attachScreenshot`; never `swipeUp()`/`sleep`. Search the way `ReferenceFoodsTests.search` does.
</details>
