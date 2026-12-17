---
id: 6
group: "tests"
dependencies: [2, 3, 4, 5]
status: "completed"
created: 2026-12-16
skills:
  - xcuitest
complexity_score: 5
execution_profile: "standard-implementation"
---
# UI tests and evidence for the welcome, warnings and date rows

## Objective
Cover the plan's user flows with gate tests and capture evidence screenshots and a video for the PR.

## Skills Required
XCUITest.

## Acceptance Criteria
- [ ] `WelcomeTests` gate test (iPhone and Mac): from the intro, through Units and Profile (type current weight, add birth date via the picker, height), to Weight Goal (goal weight, target date) → recommendation visible → Use This Goal → Done; then Weight shows one new entry and My Goals shows the goal weight and daily goal. Checks "Step N of M" text, Skip before entering anything, Done after, and Skip Setup on the trailing side on iPhone.
- [ ] A gate test with a seeded Health-origin weigh-in: the Current Weight field shows it with "From Apple Health"; leaving it unchanged logs nothing; typing twice leaves exactly one new app entry.
- [ ] `WeightGoalTests`: a seed whose recommendation trips the floor shows one `weightGoal.warning` and `weightGoal.gentlerDate`; tapping it changes the target date and the warning row disappears; Use This Goal stays enabled. Birth date: Add then Cancel writes nothing; Add then Done saves; Remove clears. Existing tests using the removed toggles are updated.
- [ ] The keyboard assertion from task 5 also runs on the welcome's Weight Goal page.
- [ ] Evidence: `testEvidenceWelcomeAndTips` updated for the new pages (empty, filled with a recommendation, no target date with Daily Goal); a `WeightGoalTests` evidence test for the warning and gentler date and the date picker; light, dark (`setAppearance(_:in:)`, no relaunch) and larger text; a screen recording of the full welcome flow.
- [ ] Seeds added in `HealthTracker/App/UITestSeed+WeightGoal.swift`; `.github/scripts/ui-test-selection.sh --check` reports no unmapped paths.
- [ ] `scripts/mac-vm/run.sh ios --changed` and `macos --changed` pass (exit 75: mark the PR ready and rely on CI).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTrackerUITests/WelcomeTests.swift`, `WeightGoalTests.swift`, `UITestSupport.swift`, seeds. Each test within the 5-minute allowance.

## Input Dependencies
Tasks 2–5.

## Output Artifacts
Gate tests, evidence screenshots and a video in CI's `ui-media` artifact for the PR.

## Implementation Notes
<details>
- Test philosophy: write a few tests, mostly integration; test critical user workflows, data transformations and edge cases; don't test framework behaviour, trivial getters or obvious functionality; combine related scenarios into one test where they share setup.
- Seed data realistic (e.g. 84.2 kg current, 76 kg goal, birth date 1988, 172 cm), not zeroes.
- Launch the welcome with `-show-welcome YES`.
</details>
