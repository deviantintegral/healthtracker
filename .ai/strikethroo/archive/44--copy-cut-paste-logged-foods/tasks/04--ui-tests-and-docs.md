---
id: 4
group: "verification"
dependencies: [3]
status: "completed"
created: 2026-12-06
skills:
  - xcuitest
  - documentation
complexity_score: 5
execution_profile: "standard-implementation"
---
# UI tests, evidence and documentation

## Objective
Update `QuickLoggingTests` for the new menus (no toolbar paste), cover the plan's flows, add evidence screenshots, and update README "Quick logging" and CLAUDE.md.

## Skills Required
XCUITest on iOS and macOS; technical writing.

## Acceptance Criteria
- [ ] Gate tests: copy lunch and paste into dinner (lunch unchanged); copy a food and paste from another food's menu, twice; cut a food and paste it on another day (it leaves the source; the row was dimmed); cut a food from yesterday and paste into today, then Today's total changes; Undo; Mac ⌘C, ⌘X, ⌘V on the selection, ⌘V disabled with nothing selected, and text copy and paste in a field.
- [ ] Evidence test(s) named `testEvidence…` with the food context menu, a dimmed cut row, the meal menu with Paste, an empty meal's menu with Paste and the Mac Edit menu, light and dark via `setAppearance(_:in:)`.
- [ ] README and CLAUDE.md updated as the plan's Documentation section says.
- [ ] The changed tests pass on a Mac VM (`run.sh macos|ios -only-testing:...`) and in CI.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTrackerUITests/QuickLoggingTests.swift`, `README.md`, `CLAUDE.md`.

## Input Dependencies
Task 3.

## Output Artifacts
Passing UI tests and screenshots for the PR.

## Implementation Notes
<details>
Use the shared helpers (`scroll(to:in:)`, `waitUntilSettled`, `waitForExistence`), never `swipeUp()` or predicate expectations. "Write a few tests, mostly integration": test the user flows, not framework behaviour.
</details>
