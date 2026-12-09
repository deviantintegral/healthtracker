---
id: 11
group: "ui-tests"
dependencies: [7, 8, 9, 10]
status: "completed"
created: 2026-12-09
skills:
  - xcuitest
  - swift
complexity_score: 5
execution_profile: "standard-implementation"
---
# UI tests: weight goal gate and evidence tests

## Objective
Add gate tests for the weight goal flows and evidence tests that capture every new or changed screen on iOS and macOS, with a realistic seed and the test-selection map updated.

## Skills Required
XCUITest; Swift UI test seeds.

## Acceptance Criteria
- [ ] A UI test seed (`HealthTracker/App/UITestSeed+…`) with about six weeks of meals and weigh-ins trending 82 → 79 kg, a 75 kg goal and a profile, plus variants: no profile and little data, low Daily Goal, no target date, goal reached.
- [ ] Gate tests: set a goal with a date, Use This Goal changes Today's Goal row, Undo reverts; clear the goal; enter a profile; the floor warning appears for a low Daily Goal.
- [ ] `testEvidence…` tests capture: Weight Goal with recommendation, with floor warning, projection, nothing available, Goal Reached; Profile; Trends weight chart with goal line; Weight header; Today's Weight Goal row. Light/dark via `setAppearance(_:in:)`; one launch per seed.
- [ ] `.github/scripts/ui-test-selection.sh` maps the new test class and seed file; its `--check` reports no warnings.
- [ ] Mac VM: `scripts/mac-vm/run.sh ios --changed` and `macos --changed` pass (or exit 75 noted).

## Technical Requirements
`HealthTrackerUITests/` (new `WeightGoalTests.swift`, `UITestSupport.swift`), `HealthTracker/App/UITestSeed*.swift`, `.github/scripts/ui-test-selection.sh`.

## Input Dependencies
Tasks 7–10.

## Output Artifacts
Screenshots for the PR (POST_EXECUTION).

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases and integration points; not framework behaviour, trivial getters/setters or obvious code. Combine related scenarios into one test where it reads well.

- Read `TodayTests.swift` and `TrendsTests.swift` for seeding, `setAppearance` and screenshots; README "UI test selection" for naming.
- Check existing Settings UI tests (`DeveloperSettingsUITests`, `ReminderTests`) for how they open Settings on each platform.
- Make seed dates relative to today so the learned estimate and projection stay stable.
</details>
