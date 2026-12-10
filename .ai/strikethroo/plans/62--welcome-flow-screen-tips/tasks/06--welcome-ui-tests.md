---
id: 6
group: "onboarding-tests"
dependencies: [3, 4, 5]
status: "completed"
created: 2026-12-09
skills:
  - xcuitest
complexity_score: 4
execution_profile: "standard-implementation"
---
# WelcomeTests gate and evidence tests

## Objective
Add the `WelcomeTests` UI test class: gate tests for the welcome flow, the Settings rerun and Turn Off Tips, and one evidence test with screenshots, on iOS and macOS (plan 62, "UI Tests and CI").

## Skills Required
XCUITest.

## Acceptance Criteria
- [ ] `HealthTrackerUITests/WelcomeTests.swift` declares `final class WelcomeTests: XCTestCase` with:
  - `testWelcomeFlow`: launch with `-show-welcome YES`; `welcome-sheet` and `welcome-disclaimer` exist; Get Started; if the Apple Health step appears, Not Now; on Units choose Kilojoules in `units-energy`; Continue; on Weight Goal, Done; the sheet is gone and Today shows kJ.
  - `testSettingsShowsWelcomeAgain`: normal launch (no welcome); open Settings as other tests do; `settings-disclaimer` exists; press `settings-show-welcome`; the welcome appears.
  - `testTurnOffTips`: launch with `-show-tips YES`; Today's tip shows a "Turn Off Tips" button; press it; select Log; no "Turn Off Tips" button appears within a few seconds.
  - `testEvidenceWelcomeAndTips`: one launch with `-show-welcome YES -show-tips YES`; screenshots of each welcome page in light and dark using `setAppearance(_:in:)`, then finish and screenshot Today's tip in both.
- [ ] Existing UI tests are unchanged.
- [ ] `.github/scripts/ui-test-selection.sh --check` passes; `.github/scripts/ui-test-selection.sh ios HealthTracker/Onboarding/WelcomeView.swift` selects `WelcomeTests`; the iPad list gains `WelcomeTests/testEvidenceWelcomeAndTips`.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
XCTest UI tests using `HealthTrackerUITests/UITestSupport.swift` helpers (`launchApp`, `element`, `press`, `select(section:title:in:)`, `setAppearance`, screenshot helpers). 5-minute execution allowance per test.

## Input Dependencies
Tasks 3, 4 and 5 (identifiers, launch arguments, tips).

## Output Artifacts
`WelcomeTests.swift` and the iPad list entry.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration. Test critical user workflows and integration points; do not test framework behaviour or trivial configuration. Combine related scenarios in one test.

- Read an existing gate-plus-evidence class first, such as `HealthTrackerUITests/WeightGoalTests.swift` or `ReminderTests.swift`: screenshot helpers, `setAppearance`, opening Settings on macOS, changing pickers on both platforms.
- macOS sheets can be slow to reach accessibility; use `element(...)` (40 s on macOS).
- TipKit sets no identifier on its action button; find it by label: `app.buttons["Turn Off Tips"]`.
- Evidence test names start with `testEvidence` (README "UI test selection").
</details>
