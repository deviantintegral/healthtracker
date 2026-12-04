---
id: 6
group: "verification"
dependencies: [4, 5]
status: "completed"
created: 2026-12-04
skills:
  - xcuitest
  - documentation
complexity_score: 4
---
# Reminder UI tests, CI iPad step and documentation

## Objective
UI tests that capture the Settings states and the tap flow on iPhone and iPad, check a cancelled Add Food leaves no meal, and update README and CLAUDE.md.

## Skills Required
XCUITest; technical writing.

## Acceptance Criteria
- [x] `HealthTrackerUITests/ReminderTests.swift`, iOS only: Settings first run; Breakfast and Weight on; denied; revoked (choices kept, warning shown). Light and dark, plus a larger Dynamic Type size.
- [x] Tap flow with `-seed-quick-logging YES -open-reminder lunch`: Add Food opens, a food is saved into today's Lunch, with step screenshots for the flow video.
- [x] `-open-reminder lunch` then Cancel leaves no Lunch meal; `-open-reminder weight` opens the weight form.
- [x] The CI iPad screenshot step runs `ReminderTests`; `actionlint` passes.
- [x] README "Reminders" subsection and the new launch arguments in the CI section.
- [x] CLAUDE.md convention line: reminder rules live in HealthCore's `ReminderPlanner`; `UserNotifications` code is iOS-only in the app.

Note: the UI tests can't run in the Linux VM; they are verified only by CI (iPhone and iPad simulator jobs). `actionlint` passed locally.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Helpers in `HealthTrackerUITests/UITestSupport.swift`.

## Input Dependencies
Tasks 4 and 5.

## Output Artifacts
Screenshots in CI's `ui-media` artifact; docs.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration; these cover the critical flow and states. The real permission alert is stubbed and checked by hand on a device.
</details>
