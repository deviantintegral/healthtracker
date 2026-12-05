---
id: 8
group: "tests"
dependencies: [5, 6, 7]
status: "completed"
created: 2026-12-05
skills:
  - xcuitest
complexity_score: 5
---
# UI tests and screenshots

## Objective
UI tests on iOS and macOS for the barcode entry point, a hit saved, the To Review states, the correction view and Food Data Sources, plus camera-denied and Apple Intelligence-off on iOS and a hit-then-correction video, with seeded real Canadian products.

## Skills Required
xcuitest

## Acceptance Criteria
- [ ] The new tests pass on the Mac VM (macOS and iOS) and on CI.
- [ ] Screenshots from the ui-media artifact are embedded in the PR.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
HealthTrackerUITests and UITestSeed.

## Input Dependencies
Tasks 5-7.

## Output Artifacts
UI tests and PR media.

## Implementation Notes
<details>

Use `scroll(to:in:)`, `waitUntilSettled` and the shared waits; never swipeUp or swipeDown.

Test philosophy (copied from task generation): write a few tests, mostly integration. Test custom business logic, critical workflows, data transformations, edge cases in core functionality and integration points. Don't test framework behaviour, trivial getters/setters, static configuration or simple CRUD.
</details>
