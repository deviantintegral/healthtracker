---
id: 3
group: "ui-tests"
dependencies: [2]
status: "completed"
created: 2026-12-04
skills:
  - xcuitest
complexity_score: 5
---
# UI tests, screenshots and docs for the inspector

## Objective
Cover the inspector on macOS and iPad, keep iPhone's sheets covered, update tests that expected sheets on Mac or iPad, add the new test class to CI's iPad list, and update the README.

## Skills Required
XCUITest.

## Acceptance Criteria
- [x] `InspectorTests`: select an entry, change its amount, check the row's energy and Today's Food change, undo and check both return; select a meal, change its type, check it moves and stays selected, undo; empty meal, several selected, nothing selected, invalid amount, inspector hidden; numbered screenshots, light and dark.
- [x] iPhone: tapping an entry still opens the Edit Amount sheet, and Edit Meal… its sheet.
- [x] `EmptyMealsTests` and others that opened the Edit Meal or Edit Amount sheets on Mac or iPad use the inspector there.
- [x] `.github/workflows/ci.yml` runs `InspectorTests` on iPad; `actionlint` passes.
- [x] The README gets the one-sentence update.
- [x] Tests pass on the Mac VM (`scripts/mac-vm/run.sh macos -only-testing:HealthTrackerUITests/InspectorTests`, and `ipad`/`ios`) and in CI.

## Technical Requirements
`HealthTrackerUITests/InspectorTests.swift`, shared helpers in `UITestSupport.swift`.

## Input Dependencies
Task 2.

## Output Artifacts
Screenshots in CI's `ui-media` artifact for the PR.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration. Test custom logic, critical workflows, edge cases and integration points; don't test framework behaviour, trivial CRUD or obvious functionality. Combine related scenarios into one test.
Never use swipeUp/swipeDown; use `scroll(to:in:)` and `waitUntilSettled`.
</details>
