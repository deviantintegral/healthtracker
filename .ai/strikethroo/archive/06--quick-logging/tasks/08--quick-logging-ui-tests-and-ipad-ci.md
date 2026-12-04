---
id: 8
group: "tests"
dependencies: [4, 5, 6, 7]
status: "completed"
created: 2026-12-03
skills:
  - xcuitest
  - github-actions
complexity_score: 6
complexity_notes: "Seed data, the appearance argument and the iPad step exist only to serve QuickLoggingTests, so they stay in one task."
---
# QuickLoggingTests, seed data and the iPad screenshot step

## Objective
Drive the quick-logging flows on iOS and macOS with realistic seeded data, attach light and dark screenshots, and add the shared iPad screenshot CI step.

## Skills Required
XCUITest; GitHub Actions.

## Acceptance Criteria
- [x] UI-test-only launch arguments (honoured only with `-ui-testing`) seed realistic foods, yesterday's breakfast and lunch and one favourite, and force light or dark appearance.
- [x] `QuickLoggingTests` covers: picker sections and a prefilled recent amount; Log Meal Again Today with its confirmation and Show Today; Log Again on today's entry; no Log Meal Again on today's meal; Copy/Paste onto an earlier day and Undo; favourite/unfavourite in Foods with the filter and its empty state.
- [x] On macOS it drives ⌘C/⌘V, ⌘D, ⇧⌘D and ⇧⌘L through the keyboard and menu bar, checks Undo, and checks text copy and paste in the Foods search field.
- [x] Screenshots in light and dark mode on iPhone, iPad and Mac.
- [x] CI runs QuickLoggingTests on an iPad simulator in the macOS job and exports its media into `ui-media`; `actionlint` passes.
- [x] CI is green apart from the known #34 flake.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
XCTest UI tests; `.github/workflows/ci.yml`.

## Input Dependencies
Tasks 4–7 (identifiers and commands).

## Output Artifacts
Screenshots in the `ui-media` artifact for the PR.

## Implementation Notes
<details>

- Test philosophy: write a few tests, mostly integration. Cover critical user workflows; don't test framework behaviour.
- XCTest can't record video under `xcodebuild test`; build the PR's flow video from the test's ordered screenshots and say so.
</details>
