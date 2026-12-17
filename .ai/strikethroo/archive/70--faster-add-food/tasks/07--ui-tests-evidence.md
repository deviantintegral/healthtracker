---
id: 7
group: "tests"
dependencies: [3, 4, 5, 6]
status: "completed"
created: 2026-12-16
skills:
  - xcuitest
complexity_score: 6
complexity_notes: "Touches about 11 existing UI test classes (a mechanical Done step through one helper) plus new gate and evidence tests in AddFoodTests; mechanical breadth rather than difficulty."
execution_profile: "standard-implementation"
---
# UI tests: keep existing tests passing, gate the new flows, capture evidence

## Objective
Update every UI test that logs through Add Food to close it with Done, add gate tests for the new behaviour, and add the evidence test and screen recording the PR needs. Plan 70, "Tests".

## Skills Required
XCUITest with the project's helpers.

## Acceptance Criteria
- [ ] A shared helper in `HealthTrackerUITests/UITestSupport.swift` closes Add Food with Done; every test that taps `entry-save` in Add Food (AddFoodTests, AmountTests, BarcodeTests, DuplicateFoodTests, EmptyMealsTests, InspectorTests, LoggingFlowTests, QuickLoggingTests, ReferenceFoodsTests, ReminderTests, TodayTests) uses it. Recipe editor tests are unchanged.
- [ ] New gate tests in `AddFoodTests`: two logs in one sheet opened from a meal added with + (amount screen, then a quick-log) give one meal with both foods and the banner, and Cancel became Done; the banner's Undo removes only the last entry, and the banner disappears after another edit; the subtitle text; New Food from no results opens `FoodForm` with the search text as the name and reaches the amount screen; the search scope (prompt "Search All Foods", the footer, "My Foods" then "Reference Foods" headers in a search).
- [ ] A gate test (in `QuickLoggingTests` or `LoggingFlowTests`, iOS only) swipe-deletes a logged food, sees "Deleted <name>", taps Undo, and the food is back.
- [ ] One `testEvidence…` in `AddFoodTests`, launched once per seed, switching light/dark with `setAppearance(_:in:)`, captures: the list with subtitle, detail lines, quick-log buttons and a banner; the no-results view; the Log's delete banner (iOS); plus one launch at an accessibility text size (`-UIPreferredContentSizeCategoryName`) for the banner and rows.
- [ ] `scripts/mac-vm/run.sh ios --changed` and `scripts/mac-vm/run.sh macos --changed` pass (exit 75: push and rely on CI).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Waits: `waitForExistence`, `waitForNonExistence`, `element.wait(for:toEqual:timeout:)`; never `XCTNSPredicateExpectation`, `sleep`, `swipeUp()`/`swipeDown()` (use `scroll(to:in:)`); `waitUntilSettled` before tapping anything that animates in.
- No new test class, so no `.github/scripts/ui-test-selection.sh` change.
- Each test within the 5-minute allowance.

## Input Dependencies
Tasks 3–6.

## Output Artifacts
Passing gate tests and evidence screenshots for the PR; a simulator screen recording of a three-food meal (amount screen, quick-log, Undo, quick-log, Done).

## Implementation Notes
<details>
Find affected tests: `grep -rn "entry-save" HealthTrackerUITests`. In each, after the Save that logs from Add Food, call the new helper before asserting on the Log or Today. Tests asserting the sheet closed after Save now assert the banner instead.

Test philosophy: write a few tests, mostly integration. Test custom logic, critical workflows, edge cases and error conditions; don't test framework behaviour, trivial getters or obvious code. Combine related scenarios into one test (one flow test covers stay-open, quick-log and Done).
</details>
