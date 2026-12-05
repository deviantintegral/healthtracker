---
id: 4
group: "ui-tests"
dependencies: [3]
status: "completed"
created: 2026-12-05
skills:
  - xcuitest
complexity_score: 4
---
# UI test and screenshots

## Objective
Prove the developer option on iOS and macOS and attach screenshots of the row and the confirmation, light and dark.

## Skills Required
XCUITest.

## Acceptance Criteria
- [ ] A new `DeveloperSettingsUITests` launches with `-seed-sample-data YES -ui-test-backups YES`, fills sample data, confirms, and checks: a three-week food (Old Cheddar) is gone and a demo food is in Foods, Log shows today's lunch, Trends draws its weight and calorie charts, and Previous Data is enabled.
- [ ] On iOS, a test launched with `-fake-health YES` connects Health, fills, and checks Settings > Apple Health shows Connect Apple Health again.
- [ ] Screenshots of the Developer row and the confirmation, light and dark, on both platforms.
- [ ] Uses `scroll(to:in:)`, `waitUntilSettled` and no sleeps; passes on the Mac VM or CI.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
New `HealthTrackerUITests/DeveloperSettingsUITests.swift`.

## Input Dependencies
Task 3.

## Output Artifacts
UI tests and `ui-media` screenshots.

## Implementation Notes
<details>
Write a few tests, mostly integration: one flow per platform plus the Health check and a dark-mode screenshot pass. Don't test framework behaviour.
</details>
