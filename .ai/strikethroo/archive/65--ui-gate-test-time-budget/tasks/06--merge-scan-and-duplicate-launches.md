---
id: 6
group: "test-code"
dependencies: [1, 2]
status: "completed"
created: 2026-12-10
skills:
  - xcuitest
complexity_score: 6
complexity_notes: "Two files with many launch variants (camera states, stubs, seeds) and one quarantined test that must stay untouched."
execution_profile: "standard-implementation"
---
# Merge launches in ScanFlowTests and DuplicateFoodTests

## Objective
Cut gate launches in `ScanFlowTests` (14 macOS / 6 iPhone launches at baseline) and `DuplicateFoodTests` (one seed for four tests) by merging gate tests that launch with identical arguments into staged flows.

## Skills Required
Swift XCUITest.

## Acceptance Criteria
- [ ] The merge rules from task 5 hold for every merge (same args/env; same platforms or platform part kept under its `#if`; known state between stages; screenshots unchanged in state, name and order; parts' iPhone CI times ≤180 s; no `executionTimeAllowance` raised). Stages are `XCTContext.runActivity(named: "<former test name>")`; the flow keeps one former name.
- [ ] `DuplicateFoodTests/testMergeTwoYogurtsKeepsTheLogAndUndoes` is quarantined (`.github/scripts/ui-test-quarantine.txt`): it is not renamed, merged into or extended, and nothing is merged into it.
- [ ] Camera-state tests that need their own launch stay separate.
- [ ] Gate launches in each class go down or stay the same on both platforms; none go up.
- [ ] Mac VM: `scripts/mac-vm/run.sh macos -only-testing:HealthTrackerUITests/ScanFlowTests -only-testing:HealthTrackerUITests/DuplicateFoodTests` and the same with `ios` pass (75 = no VM: report and move on). Report class times.

## Technical Requirements
As task 5. `ScanFlowTests` uses stubs like `-stub-label-scanner` and camera arguments; the Vision OCR and Apple Intelligence paths don't run on VMs or CI (stubbed).

## Input Dependencies
Task 1, task 2.

## Output Artifacts
Edited `ScanFlowTests.swift`, `DuplicateFoodTests.swift`.

## Implementation Notes
<details>
- PR #278 (open) changes one line in `ScanFlowTests.testQueuedScanTurnsOffAFavouritesFilterThatHidesToReview` (`press("foods-favorites-filter", in: app)` → `pressToolbarButton("foods-favorites-filter", label: "Favourites", in: app)`). Keep that line textually identical in your result (if you move the test body into a stage, move the line verbatim) so the coordinator can resolve the merge conflict easily.
- Build a table first: test, gate/evidence, platform, args, iPhone time; group by args; check the rules per group.
- Don't touch evidence tests or other files. Do not commit; the coordinator commits.
</details>
