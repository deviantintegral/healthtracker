---
id: 9
group: "verification"
dependencies: [8]
status: "completed"
created: 2026-12-03
skills:
  - xcuitest
complexity_score: 4
---
# Extend the UI smoke test to log food and check remaining calories

## Objective
Extend plan 2's smoke test to create a Food, log it in a Meal, set a goal and confirm Today shows the expected remaining calories, then switch to kJ and lb and screenshot Today and Weight, on the iOS Simulator and macOS.

## Skills Required
xcuitest.

## Acceptance Criteria
- [x] Test sets a 2000 kcal goal in Settings, creates "Test Oats" at 150 kcal per serving, logs one serving in a meal today, and asserts `today-remaining` shows 1,850 kcal.
- [x] It adds a weight of 80 kg, switches units to kJ and lb, and asserts Today shows the kJ value (7,740 kJ ±1) and Weight shows 176.4 lb.
- [x] Screenshots attached (keepAlways) for each section, Foods with the new food, Log with the meal, Today (kcal), Today (kJ) and Weight (lb).
- [x] CI passes on both platforms and `ui-media` contains the screenshots, or the platform limitation is recorded.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTrackerUITests/SmokeTests.swift` (+ a `LoggingFlowTests.swift`). Launch with `-ui-testing` (in-memory store; UserDefaults reset via `-ui-testing` in the app: use an in-memory `UserDefaults` suite for unit prefs when testing).

## Input Dependencies
Task 08.

## Output Artifacts
Screenshots for the PR.

## Implementation Notes
<details>
Test philosophy: one end-to-end flow; no per-view tests. Verify numbers with locale-independent matching (the test launches with `-AppleLocale en_CA -AppleLanguages (en)`).
</details>
