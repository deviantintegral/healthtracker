---
id: 2
group: "evidence-tests"
dependencies: [1]
status: "completed"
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
- [x] Every evidence test (it exists to take screenshots of an appearance or a state, and asserts nothing a gate test or a package test doesn't) is named `testEvidence…`. Candidates: `testDarkModeScreenshots` (EmptyMeals, QuickLogging, Recipe, ReferenceFoods), `testDarkAppearanceScreenshots` (Barcode, DuplicateFood), `BackupUITests.testDataScreensInDarkMode`, SiriTests' `testLongNameAndDarkAppearance`, `testLongNameLight`, `testShortNameDark`, TrendsTests' light and dark tests, `ReminderTests.testSettingsStates` and `testSettingsDarkAndLargeText`, ScanFlowTests' `testEachSlotTakesItsOwnPhotoLight`/`Dark` and `testCameraUnavailableStates`, `RecipeTests.testPhotoAndRatingWithLargerText` and `testStaleIngredientDarkModeScreenshots`, `DeveloperSettingsUITests.testSampleDataScreensInDarkMode`.
- [x] A candidate that is the only test of some behaviour stays a gate test (for example `TrendsTests.testTrendsEmptyStates`, `testTrendsWithSampleDataLight` and `ReminderTests.testSettingsStates` assert behaviour). Each decision is recorded.
- [x] Merges where only the colour scheme differs, using `setAppearance`: SiriTests' long-name light and dark (on macOS; on iOS the dark one also uses larger text, so it keeps its relaunch); ScanFlowTests' per-appearance tests into one; the appearance loop in the camera states (one launch per state); ReminderTests' dark launches that share seed and permission. A relaunch stays where the seed, a stubbed permission, the environment or the text size differs. An open sheet that doesn't follow a live change: switch before presenting it, or present it again; failing that, keep the relaunch.
- [x] Attachment names are unchanged. Gate tests are not changed.
- [x] The rename list (old to new, per class) and the decision for every candidate are written under "Output Artifacts" below.
- [x] Verified on a Mac VM: the changed evidence tests pass on macOS, iPhone and iPad with `-only-testing:`, and their screenshots show the right screen and appearance. No build warnings.

## Technical Requirements
`HealthTrackerUITests/*.swift`. `xcodebuild -only-testing`/`-skip-testing` address methods by name, so the prefix is exactly `testEvidence`.

## Input Dependencies
Task 1's `setAppearance(_:in:)`.

## Output Artifacts
Renamed tests and the rename list.

### Decisions (each test read; gate = asserts behaviour no other test does)

| Test | Decision | Reason |
| --- | --- | --- |
| EmptyMealsTests.testDarkModeScreenshots | gate | Only test of Edit Meal… on an empty meal (menu, form, save keeps it empty) |
| QuickLoggingTests.testDarkModeScreenshots | gate | Only test that Dismiss closes the Log Again confirmation and the Log stays on the day |
| RecipeTests.testDarkModeScreenshots | evidence | Navigation and existence checks, all covered by `testBuildNestedRecipesLogAndRecalculate` |
| ReferenceFoodsTests.testDarkModeScreenshots | gate | Only test of the copied UK food's `food-source-excludes-fibre` row |
| BarcodeTests.testDarkAppearanceScreenshots | evidence | Existence checks; correction covered by `testCorrectionAppliesAndUndoes` |
| DuplicateFoodTests.testDarkAppearanceScreenshots | evidence | Same flow as `testScanReviewOffersTheExistingFood` and `testMergeTwo…` |
| BackupUITests.testDataScreensInDarkMode | evidence | Export, restore summary and Fresh Start sheet are covered by the other tests; only Cancel on the summary is unique and it just closes a sheet |
| SiriTests.testLongNameAndDarkAppearance | evidence | Same checks as the short-name gate test (`checkPrefilledForm`). Caveat: the long name's layout assertions now run only in evidence runs |
| SiriTests.testLongNameLight | evidence | As above |
| SiriTests.testShortNameDark | evidence | Same checks as `testNewFoodOpensWithTheSpokenName` |
| TrendsTests.testTrendsWithSampleDataLight | gate | Asserts ranges, charts, selection |
| TrendsTests.testTrendsWithSampleDataDark | evidence | Same assertions as the light test; only the scheme differs |
| TrendsTests.testTrendsEmptyStates | gate | Only test of the empty states and the Log a Meal step |
| ReminderTests.testSettingsStates | gate | Asserts toggles, times and the denied notice |
| ReminderTests.testSettingsDarkAndLargeText | evidence | Existence checks that `testSettingsStates` makes in light |
| ScanFlowTests.testEachSlotTakesItsOwnPhotoLight | gate | Only macOS test of the per-slot Take Photo route and the review it feeds |
| ScanFlowTests.testEachSlotTakesItsOwnPhotoDark | evidence | Same flow as the light test |
| ScanFlowTests.testCameraUnavailableStates | split | Review: it is the only check of the scan camera's none and denied states, so the light half stays a gate test and the dark half is evidence. Launched dark, not switched: on iOS the scan sheet is open when the camera opens, and an open sheet keeps its scheme |
| RecipeTests.testPhotoAndRatingWithLargerText | evidence | Same assertions as `testRecipePhotoAndRating`, at larger text |
| RecipeTests.testStaleIngredientDarkModeScreenshots | evidence | Same flag assertion as `testStaleIngredientIsFlaggedUntilFixed` |
| DeveloperSettingsUITests.testSampleDataScreensInDarkMode | gate | Only test that cancelling the fill takes no safety copy |

### Rename list (old to new)

- BarcodeTests: `testDarkAppearanceScreenshots` to `testEvidenceDarkAppearanceScreenshots`
- DuplicateFoodTests: `testDarkAppearanceScreenshots` to `testEvidenceDarkAppearanceScreenshots`
- BackupUITests: `testDataScreensInDarkMode` to `testEvidenceDataScreensInDarkMode`
- RecipeTests: `testDarkModeScreenshots` to `testEvidenceDarkModeScreenshots`; `testPhotoAndRatingWithLargerText` to `testEvidencePhotoAndRatingWithLargerText`; `testStaleIngredientDarkModeScreenshots` to `testEvidenceStaleIngredientDarkModeScreenshots`
- SiriTests: `testShortNameDark` to `testEvidenceShortNameDark`. iOS: `testLongNameLight` to `testEvidenceLongNameLight`, `testLongNameAndDarkAppearance` to `testEvidenceLongNameAndDarkAppearance` (dark also has larger text, so its own launch). macOS: `testLongNameLight` and `testLongNameAndDarkAppearance` merged into `testEvidenceLongNameLightAndDark` (one launch, `setAppearance("dark")`)
- TrendsTests: `testTrendsWithSampleDataDark` to `testEvidenceTrendsWithSampleDataDark` (not merged: the light twin is a gate test and stays unchanged)
- ReminderTests: `testSettingsDarkAndLargeText` to `testEvidenceSettingsDarkAndLargeText`. No merge: its three launches differ in permission stub or text size.
- ScanFlowTests: `testEachSlotTakesItsOwnPhotoDark` to `testEvidenceEachSlotTakesItsOwnPhotoDark` (no merge: light twin is gate); `testCameraUnavailableStates` split: it stays a gate test for light (2 launches), and the dark screenshots move to new `testEvidenceCameraUnavailableStatesDark` (2 launches)

- InspectorTests (from #140, classified at merge): `testDarkModeScreenshots` to `testEvidenceDarkModeScreenshots`; the gate tests assert every state it shows. AddFoodTests (#147): both tests assert behaviour and stay gate tests.
- TodayTests (from #141, classified at merge): `testLargeTextAndDarkModeScreenshots` to `testEvidenceLargeTextAndDarkModeScreenshots` (it asserts only what `testSummaryStates` asserts; the dark launch keeps its relaunch because the first launch uses larger text). RecipeImportTests already named its screenshot test `testEvidenceDarkModeScreenshots`.

Gate tests, unchanged: EmptyMeals, QuickLogging and ReferenceFoods `testDarkModeScreenshots`, Trends light and empty, `ReminderTests.testSettingsStates`, `ScanFlowTests.testEachSlotTakesItsOwnPhotoLight`, `DeveloperSettingsUITests.testSampleDataScreensInDarkMode`.

## Implementation Notes
<details>
Keep the rest of the old name: `testDarkModeScreenshots` becomes `testEvidenceDarkModeScreenshots`. Names stay unique per class.

Never use `swipeUp()`/`swipeDown()` (use `scroll(to:in:)`), wait for animations (`waitUntilSettled`), no `sleep`. Never run `osascript` on the guests. Keep Mac VM runs targeted with `-only-testing:`.

No new tests: this task renames and restructures existing evidence tests.
</details>
