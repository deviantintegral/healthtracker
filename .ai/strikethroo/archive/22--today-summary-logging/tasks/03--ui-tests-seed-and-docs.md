---
id: 3
group: "verification"
dependencies: [2]
status: "completed"
created: 2026-12-04
skills:
  - xcuitest
  - swift
complexity_score: 5
---
# UI tests, screenshots and README for Today

## Objective
Prove Today's summary states and logging from Today with UI tests that attach the plan's screenshots, add the seed needed for goal and activity, and update the README.

## Skills Required
XCUITest and Swift.

## Acceptance Criteria
- [ ] A seed (UI-test launch arguments) sets today's goal and Active Energy, so tests can show under the goal with activity, over the goal, no goal, no activity, and an empty day.
- [ ] A UI test logs a food from Today's Dinner (none logged), checks Today's Dinner row and Calories Remaining update, checks the Log shows a Dinner with the food, and on macOS undoes and checks it's gone. Numbered screenshots record the flow.
- [ ] A UI test cancels Add Food from Today and checks nothing was added.
- [ ] Screenshots: the states above; iPhone at an accessibility text size and in dark mode; Add Food opened from Lunch.
- [ ] Existing tests reading `today-remaining`, `today-food`, `today-set-goal` pass unchanged.
- [ ] README's Daily totals paragraph mentions the summary and logging from Today.
- [ ] Targeted runs pass on a Mac VM (`scripts/mac-vm/run.sh`) for macOS and iOS, then CI.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTrackerUITests/` (new `TodayTests.swift`), `HealthTracker/App/UITestSeed.swift`, `README.md`, and CI's iPad test list if it names classes.

## Input Dependencies
Task 2.

## Output Artifacts
Screenshots in CI's `ui-media` artifact for the PR.

## Implementation Notes
<details>
Test philosophy: "write a few tests, mostly integration". Test critical user workflows and integration points; do not test framework behaviour, trivial getters, or simple CRUD. Combine scenarios into few tests.
Never use `swipeUp()`/`swipeDown()`; use `scroll(to:in:)`. Use `waitUntilSettled` before pressing animated-in elements. No `sleep`.
</details>
