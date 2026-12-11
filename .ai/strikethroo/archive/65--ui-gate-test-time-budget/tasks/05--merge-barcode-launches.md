---
id: 5
group: "test-code"
dependencies: [1, 2]
status: "completed"
created: 2026-12-10
skills:
  - xcuitest
complexity_score: 6
complexity_notes: "One file, but BarcodeTests has 18 macOS / 16 iPhone launches and many launch-argument variants; each merge must be checked against the merge rules and the ledger rule."
execution_profile: "standard-implementation"
---
# Merge launches in BarcodeTests (and its ledger candidate)

## Objective
Cut `BarcodeTests`' gate launches by merging gate tests that launch with identical arguments into flows with labelled stages, and delete `testCanadianRegionPrefersOpenFoodFacts`' duplicated assertion only if the ledger rule holds.

## Skills Required
Swift XCUITest.

## Acceptance Criteria
- [ ] Merge rules (all must hold for every merge): same launch arguments and environment; same platforms (or the platform-only part sits inside the flow under its existing `#if`); each stage leaves a known state (sheets closed, known section) and its data doesn't weaken a later check; every screenshot is taken in the same app state as before, names and numbered order unchanged; the parts' iPhone CI times (from `.github/scripts/ui-test-durations.txt`/task 1's baseline per test) add to ≤180 s; no `executionTimeAllowance` raised.
- [ ] Each former test is a stage wrapped in `XCTContext.runActivity(named: "<former test name>") { _ in … }`; the flow keeps one of the former names; `continueAfterFailure` stays false.
- [ ] Ledger: `testCanadianRegionPrefersOpenFoodFacts`'s region-order assertion may be deleted (or the whole test, if every assertion qualifies and its screenshots are taken elsewhere) only when HealthCore's test `aLookupSearchesTheRegionsOwnFileFirst` (find its suite) asserts the same rule, passes when run by name on Linux (`cd Packages/HealthCore && swift test --filter aLookupSearchesTheRegionsOwnFileFirst`), and the US test still asserts the screen shows the result. Add a row to `ledger.md`. If any condition fails, keep the test.
- [ ] Gate launches in the class go down on both platforms; no launch count goes up.
- [ ] Mac VM: `scripts/mac-vm/run.sh macos -only-testing:HealthTrackerUITests/BarcodeTests` and `scripts/mac-vm/run.sh ios -only-testing:HealthTrackerUITests/BarcodeTests` pass (75 = no VM: report and move on). Report each run's class time.

## Technical Requirements
Tests launch via the suite's `launchApp(arguments:)` helper (see `UITestSupport.swift`). Compare the argument arrays exactly, including order-insensitive equivalence only when the app reads them as a set of flags.

## Input Dependencies
Task 1 (before inventory, per-test baseline times), task 2 (loop fix in this file).

## Output Artifacts
Edited `HealthTrackerUITests/BarcodeTests.swift`; ledger row(s).

## Implementation Notes
<details>
- Read the whole file first and build a table: test name, gate/evidence, platform condition, launch args, iPhone time (from task 1's `baseline/` per-test numbers if present, else from a CI log with `ui-test-durations.sh`-style parsing per test). Group by args.
- Don't touch evidence tests. Don't rename the class. Don't edit any other file except `ledger.md`.
- When the last stage of one former test leaves a sheet open, close it in the same way the test would have (Cancel/Done) before the next stage; prefer returning to the section the next stage started from (`select(section:title:in:)`).
- Add stage order so data-adding stages come after screenshots that would show it.
- Do not commit; the coordinator commits. Don't edit `scripts/mac-vm/`.
</details>
