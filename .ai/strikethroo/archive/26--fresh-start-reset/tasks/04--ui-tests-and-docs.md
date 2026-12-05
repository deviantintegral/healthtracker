---
id: 4
group: "evidence"
dependencies: [3]
status: "completed"
created: 2026-12-04
skills:
  - xcuitest
  - technical-writing
complexity_score: 5
---
# UI test, screenshots and README

## Objective
Add a Fresh Start UI test with screenshots on iOS and macOS, and document Fresh Start in the README.

## Skills Required
XCUITest; technical writing.

## Acceptance Criteria
- [ ] A UI test seeds sample data, opens Settings > Data, taps Erase…, screenshots the sheet, confirms, checks Today and the Data rows are empty and Previous Data is enabled, restores previous data and checks the data is back. Without Health it checks there is no toggle.
- [ ] An iOS test with `-fake-health YES` connects Health, checks the toggle starts off, and screenshots it off and on.
- [ ] Screenshots of the Data section before and after and the confirmation, in light and dark.
- [ ] Passes on iOS and macOS (Mac VM or CI).
- [ ] README "Backup and export" and "Health integration" describe Fresh Start and both Health modes.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTrackerUITests/BackupUITests.swift`, `UITestSupport.swift`, README.md.

## Input Dependencies
Task 3.

## Output Artifacts
UI test, screenshots in `ui-media`, README text.

## Implementation Notes
<details>
Use `scroll(to:in:)` (never swipe) and the wait helpers. Wait for alerts to settle before pressing.

Test philosophy: write a few tests, mostly integration. Test custom logic, critical workflows, edge cases and error conditions. Don't test framework functionality, trivial CRUD or obvious behaviour. Combine scenarios.
</details>
