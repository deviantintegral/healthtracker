---
id: 4
group: "today-ui"
dependencies: [3]
status: "completed"
created: 2026-12-06
skills:
  - xcuitest
complexity_score: 4
execution_profile: "standard-implementation"
---
# UI tests and screenshots for the Today inspector

## Objective
Add XCUITests that select Today rows on macOS and iPad and check the inspector explains them, attaching screenshots of every state for the PR (light and dark), and check iPhone keeps rows untappable.

## Skills Required
XCUITest on macOS and iPadOS, following `HealthTrackerUITests/UITestSupport.swift`.

## Acceptance Criteria
- [ ] New class `TodayInspectorTests` in `HealthTrackerUITests/TodayInspectorTests.swift`, skipping where there's no inspector (copy `hasInspector` usage from `InspectorTests.swift`). Seeds: `-seed-quick-logging YES` for realistic data where it gives today's entries (check `HealthTracker/App/UITestSeed.swift` for which seed logs today with several protein contributors and one food missing a nutrient; add to the seed only if needed, keeping existing tests' expectations intact), plus `-seed-today-goal` and `-seed-today-active` as `TodayTests` uses.
- [ ] A behaviour test (gate test, not `testEvidence…`): select Protein, assert `inspector-title` reads "Protein" and contribution rows exist; select a "≥" nutrient and assert `inspector-not-listed` exists; select Food, Goal (with goal: `inspector-goal-since` exists), Remaining figure (`inspector-remaining-sum` exists), Active Energy figure (`inspector-active-energy-source`). Screenshots of each (`attachScreenshot(named:app:)`).
- [ ] An evidence test `testEvidence…` covering: Active Energy without data, Goal not set, and dark mode for the Protein and "≥" states (switch with `setAppearance(_:in:)`, not relaunch, where possible).
- [ ] An iPhone test (runs where there's no inspector): tapping a nutrient row shows no inspector and doesn't navigate (as `testPhoneKeepsTheSheets` style in `InspectorTests`).
- [ ] Add `TodayInspectorTests` to the iPad list in `.github/scripts/ui-test-selection.sh`.
- [ ] Only shared wait helpers: `waitForExistence`, `waitToExist`, `waitUntilGone`, `waitForText`, `element(_:in:)`; never `XCTNSPredicateExpectation`, `expectation(for:evaluatedWith:)`, `sleep`, `swipeUp`/`swipeDown` (use `scroll(to:in:)`). Wait for things to settle before pressing (`waitUntilSettled`).
- [ ] Tests compile warning-free (verified by the orchestrator on a Mac VM; you can't build on Linux).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Accessibility identifiers from task 3: `today-row-goal`, `today-row-food`, `today-nutrient-<rawValue>` (e.g. `today-nutrient-protein`; check `Nutrient`'s raw values in HealthCore), `today-remaining-figure`, `today-active-energy-figure`, `inspector-title`, `inspector-summary`, `inspector-empty`, `inspector-not-listed`, `inspector-contribution-<name>`, `inspector-goal-since`, `inspector-remaining-sum`, `inspector-active-energy-source`. Read `HealthTracker/Today/TodayView.swift` and `TodayInspector.swift` for the actual ones.

## Input Dependencies
Task 3's UI.

## Output Artifacts
`HealthTrackerUITests/TodayInspectorTests.swift`, the iPad list entry, screenshots in CI's `ui-media` artifact.

## Implementation Notes
<details>
Read `HealthTrackerUITests/InspectorTests.swift`, `TodayTests.swift` and `UITestSupport.swift` first and reuse their helpers (`launchApp`, `select(section:title:in:)`, `press`, `element`, `attachScreenshot`, `scroll(to:in:)`). Nutrient rows are lower in the list on iPad; scroll to them with `scroll(to:in:)`.

Test philosophy (mandatory): write a few tests, mostly integration; one behaviour test covering the critical flow, one evidence test for screenshots, one iPhone check. Don't test framework behaviour.

Screenshots should be named in order ("01 Protein", "02 Not listed by", …) like the other UI tests.

Commit with a Conventional Commit message (for example `test(today): select Today rows and check the inspector`) ending with the trailers:

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01WX2DCVJUt8MCcboQ5vXBwS

Run git commands one at a time.
</details>
