---
id: 6
group: "tests"
dependencies: [4, 5]
status: "completed"
created: 2026-12-03
skills:
  - xcuitest
  - github-actions
complexity_score: 6
complexity_notes: "Seed data, the appearance argument and the iPad CI step only exist to serve TrendsTests, so they stay in one task."
---
# Trends UI tests, seed data and iPad screenshot step

## Objective
Seed realistic chart data for UI tests, screenshot Trends in light and dark mode on iPhone, iPad and Mac, and add the shared iPad screenshot CI step.

## Skills Required
XCUITest, GitHub Actions.

## Acceptance Criteria
- [x] A UI-test-only launch argument (honoured only with `-ui-testing`) seeds about 7 months of weigh-ins drifting 84 → 79 kg with noise and missed days, 3–4 real-looking meals a day, a goal change 2,000 → 1,800 kcal, Active Energy 250–650 kcal, and a few unlogged days.
- [x] A UI-test-only appearance argument applies `preferredColorScheme`.
- [x] `TrendsTests` opens Trends, switches to every range, selects a day to show its value label, and screenshots Month and Year in light and dark mode. On macOS it uses ⌘5 and ⌥⌘3 and hovers a chart. A second test screenshots the empty states.
- [x] `SmokeTests` visits Trends too.
- [x] CI has an iPad simulator step (in the macOS job, so it only runs when app code changes) running `TrendsTests`, with its media exported in `ui-media`; `actionlint` passes.
- [x] CI green apart from the known #34 failure.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
XCTest UI tests; `.github/workflows/ci.yml`.

## Input Dependencies
Tasks 4 and 5 (identifiers, commands).

## Output Artifacts
Screenshots in `ui-media` for the PR.

## Implementation Notes
<details>

- Seed generator uses a fixed pseudo-random sequence so screenshots are stable, writes activity through `DailyActivityStore.upsert` and goals through `CalorieGoal.set`.
- Test philosophy: write a few tests, mostly integration. Cover the critical user workflow; don't test framework behaviour.
</details>
