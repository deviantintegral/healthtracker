---
id: 4
group: "test-code"
dependencies: [1, 2]
status: "completed"
created: 2026-12-10
skills:
  - xcuitest
complexity_score: 4
execution_profile: "standard-implementation"
---
# Move four screenshot-only gate tests to evidence

## Objective
Rename `EmptyMealsTests.testDarkModeScreenshots`, `QuickLoggingTests.testDarkModeScreenshots`, `ReferenceFoodsTests.testDarkModeScreenshots` and `DeveloperSettingsUITests.testSampleDataScreensInDarkMode` to names starting with `testEvidence`, after moving any assertion they alone make in their class into a gate test of that class.

## Skills Required
Swift XCUITest.

## Acceptance Criteria
- [ ] The four tests are named `testEvidence…` (e.g. `testEvidenceDarkModeScreenshots`, `testEvidenceSampleDataScreensInDarkMode`), keep their single launch and their screenshot names.
- [ ] For each assertion (or meaningful element check such as `_ = element("id")` used as a check) in those tests that no gate test of the same class makes on the same platform, the check is added to an existing gate test of the class at a point with the same app state (e.g. "cancelling the sample-data confirmation takes no safety copy"). If that is impossible without its own launch, the test stays a gate test and a row in the plan folder's `ledger.md` (section "Kept as gate") says why.
- [ ] The comment at each moved/renamed test says it is an evidence test.
- [ ] `scripts/check-ui-test-map.sh` and `bash .github/scripts/test-ui-test-selection.sh` pass.
- [ ] Mac VM: `scripts/mac-vm/run.sh macos -only-testing:HealthTrackerUITests/EmptyMealsTests -only-testing:HealthTrackerUITests/QuickLoggingTests -only-testing:HealthTrackerUITests/ReferenceFoodsTests -only-testing:HealthTrackerUITests/DeveloperSettingsUITests` and the same with `ios`, both pass (75 = no VM: report and move on). Note: plain gate runs skip evidence tests; add `--evidence` once to see the renamed ones run.

## Technical Requirements
CLAUDE.md "UI tests": evidence tests are those named `testEvidence…`; the selection script finds them by prefix, so no script changes. An evidence test switches colour scheme in place with `setAppearance(_:in:)`; don't add relaunches.

## Input Dependencies
Task 1's before inventory must exist (it was taken from `origin/main`, so ordering is only for clarity). Task 2's loop fix in `DeveloperSettingsUITests.swift` (avoid overlapping edits).

## Output Artifacts
Edited `EmptyMealsTests.swift`, `QuickLoggingTests.swift`, `ReferenceFoodsTests.swift`, `DeveloperSettingsUITests.swift`; possibly ledger rows.

## Implementation Notes
<details>
- PR #278 (open, near merging) edits `QuickLoggingTests.swift` (`press("foods-favorites-filter")` → `pressToolbarButton(...)` in three places, one inside `testDarkModeScreenshots`). Keep your edit to the function name and moved assertions so a merge conflict is trivial; do not apply #278's change yourself.
- Read each test fully. List its assertions; for each, search the class's gate tests for the same check on the same platform condition. Only move what's missing.
- Do not merge tests here (task 7 does merges) and don't touch other classes.
- Do not commit; the coordinator commits.
</details>
