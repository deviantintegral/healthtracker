---
id: 5
group: "verification"
dependencies: [4]
status: "completed"
created: 2026-12-03
skills:
  - xcuitest
  - github-actions
complexity_score: 4
---
# Backup UI test with screenshots, and the iPad screenshot CI step

## Objective
Drive export, CSV export, restore and Restore Previous Data in a UI test on iOS and macOS, attaching screenshots in light and dark mode, and run it on an iPad simulator in CI.

## Skills Required
XCUITest; GitHub Actions.

## Acceptance Criteria
- [ ] `BackupUITests` launches with sample data and the test backup folder, exports a backup and the CSVs, restores, then restores the previous data, checking each result message.
- [ ] Screenshots of the Data section, the restore summary (with the replace warning) and the result, in light and dark mode, on iOS and macOS.
- [ ] A CI step runs `BackupUITests` on an iPad simulator only when the macOS job runs (app changes), and `actionlint` is clean.
- [ ] CI passes (apart from the known issue #34 failure) and `ui-media` holds the screenshots.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Reuse `UITestSupport.swift`. Dark mode: `XCUIDevice.shared.appearance` on iOS, `-AppleInterfaceStyle Dark` on macOS.

## Input Dependencies
Task 4.

## Output Artifacts
`HealthTrackerUITests/BackupUITests.swift`, CI step, screenshots for the PR.

## Implementation Notes
<details>

- Test philosophy: write a few tests, mostly integration. Test critical user workflows; don't test framework behaviour. One scenario test plus a dark-mode screenshot pass.
- The iPad step picks the first available iPad on the newest iOS runtime, like the iPhone step.
</details>
