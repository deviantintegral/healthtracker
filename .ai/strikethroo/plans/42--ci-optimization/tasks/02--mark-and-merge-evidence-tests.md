---
id: 2
group: "evidence-tests"
dependencies: [1]
status: "pending"
created: 2026-12-05
skills:
  - xcuitest
complexity_score: 6
complexity_notes: "Many files, but each change is a mechanical rename or a local merge of two appearance launches using task 1's helper; splitting by file would only add coordination."
execution_profile: "standard-implementation"
---
# Mark evidence tests and merge colour-scheme relaunches

## Objective
Rename every screenshot-only UI test to the `testEvidence` prefix, classified by reading each test, and merge evidence tests that differ only by colour scheme so they launch once and switch appearance in place.

## Skills Required
XCUITest.

## Acceptance Criteria
- [ ] Every evidence test (it exists to take screenshots of an appearance or a state, and asserts nothing a gate test or a package test doesn't) is named `testEvidence…`. Candidates: `testDarkModeScreenshots` (EmptyMeals, QuickLogging, Recipe, ReferenceFoods), `testDarkAppearanceScreenshots` (Barcode, DuplicateFood), `BackupUITests.testDataScreensInDarkMode`, SiriTests' `testLongNameAndDarkAppearance`, `testLongNameLight`, `testShortNameDark`, TrendsTests' light and dark tests, `ReminderTests.testSettingsStates` and `testSettingsDarkAndLargeText`, ScanFlowTests' `testEachSlotTakesItsOwnPhotoLight`/`Dark` and `testCameraUnavailableStates`, `RecipeTests.testPhotoAndRatingWithLargerText` and `testStaleIngredientDarkModeScreenshots`, `DeveloperSettingsUITests.testSampleDataScreensInDarkMode`.
- [ ] A candidate that is the only test of some behaviour stays a gate test (for example `TrendsTests.testTrendsEmptyStates`, `testTrendsWithSampleDataLight` and `ReminderTests.testSettingsStates` assert behaviour). Each decision is recorded.
- [ ] Merges where only the colour scheme differs, using `setAppearance`: SiriTests' long-name light and dark (on macOS; on iOS the dark one also uses larger text, so it keeps its relaunch); ScanFlowTests' per-appearance tests into one; the appearance loop in the camera states (one launch per state); ReminderTests' dark launches that share seed and permission. A relaunch stays where the seed, a stubbed permission, the environment or the text size differs. An open sheet that doesn't follow a live change: switch before presenting it, or present it again; failing that, keep the relaunch.
- [ ] Attachment names are unchanged. Gate tests are not changed.
- [ ] The rename list (old to new, per class) and the decision for every candidate are written under "Output Artifacts" below.
- [ ] Verified on a Mac VM: the changed evidence tests pass on macOS, iPhone and iPad with `-only-testing:`, and their screenshots show the right screen and appearance. No build warnings.

## Technical Requirements
`HealthTrackerUITests/*.swift`. `xcodebuild -only-testing`/`-skip-testing` address methods by name, so the prefix is exactly `testEvidence`.

## Input Dependencies
Task 1's `setAppearance(_:in:)`.

## Output Artifacts
Renamed tests and the rename list.

## Implementation Notes
<details>
Keep the rest of the old name: `testDarkModeScreenshots` becomes `testEvidenceDarkModeScreenshots`. Names stay unique per class.

Never use `swipeUp()`/`swipeDown()` (use `scroll(to:in:)`), wait for animations (`waitUntilSettled`), no `sleep`. Never run `osascript` on the guests. Keep Mac VM runs targeted with `-only-testing:`.

No new tests: this task renames and restructures existing evidence tests.
</details>
