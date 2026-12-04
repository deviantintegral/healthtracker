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
# UI tests for empty meals and the updated logging flows

## Objective
Move the existing UI tests off the old "+ then Save creates a meal" flow and add `EmptyMealsTests` covering the plan's Self Validation step 3, with screenshots in light and dark mode on iOS and macOS.

## Skills Required
XCUITest.

## Acceptance Criteria
- [ ] `LoggingFlowTests` and `QuickLoggingTests` start logging from an empty meal's Add Food and keep their assertions (Lunch header, Favourites/Recent, amounts). Unused helpers removed.
- [ ] A `-seed-empty-meals` UI-test seed puts Greek yogurt (175 g) at Breakfast and Chicken Caesar Salad (1 bowl) at Lunch today, plus a dinner food.
- [ ] `EmptyMealsTests`: an empty store shows four empty meals in type order; the mixed day has no empty Breakfast or Lunch; the previous day shows typical times; numbered screenshots go from an empty Dinner to a saved Dinner, with ⌘Z restoring the empty Dinner on macOS; + adds an unsaved meal with a note that is gone after changing day and back; a dark-mode screenshot test.
- [ ] No UI test relies on the Meal form's Save storing a meal.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTrackerUITests/*.swift`, `HealthTracker/App/UITestSeed.swift`. Runs only in CI (macOS runner).

## Input Dependencies
Task 2's identifiers.

## Output Artifacts
CI `ui-media` screenshots for the PR.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration; cover critical user workflows; don't test framework behaviour; never one test per CRUD operation.

UI tests run at 12:xx local time (`UITestSupport.middayTimeZone`), so + defaults to Lunch. On macOS use File > New Meal rather than the toolbar + (QuickLoggingTests notes issue #34 flakiness). Header text formats differ by platform; assert with `contains("8:00")` and so on.
</details>
