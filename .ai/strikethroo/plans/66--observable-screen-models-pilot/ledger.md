# Plan 66 ledger: UI assertions and the tests that could replace them

Draft. Nothing is retired yet; a row's status changes only after the replacing test passes by name and the screen keeps a wiring assertion (plan "Retiring UI tests").

Columns: `| UI test | Assertion (line) | Replaced by (target / suite / test) | Wiring assertion kept | Status |`

All model tests are in `HealthScreenModels / RecipeImportSheetModelTests` (abbreviated "model" below). Editor assertions (name, notice, Save enabled, unmatched lines, method, source) are task 3's and are not listed here.

## Import sheet (`RecipeImportTests`)

| UI test | Assertion (line) | Replaced by (target / suite / test) | Wiring assertion kept | Status |
| --- | --- | --- | --- | --- |
| testImportFromALinkResolveAndSave | An `ftp://` link shows the invalid footer (50) | model / `linkRulesFollowTheParsedLink` (`showsInvalidLinkFooter`) | The footer element exists for an invalid link (the line 50 lookup stays in the kept journey) | draft |
| testImportFromALinkResolveAndSave | Import is disabled for an invalid link (51) | model / `linkRulesFollowTheParsedLink` (`canImportLink`, and `importLink` starts nothing) | Import button exists and the journey taps it enabled (line 54) | draft |
| testImportFromALinkResolveAndSave | Valid link then Import opens the pre-filled editor (54, 59) | model / `importingALinkReadsThenHandsOverToTheEditor` for the phase change; the editor's contents are task 3 | The journey itself: stays as the screen's gate test | stays: wiring (the one kept journey) |
| testImportFromPhotosAndAPageWithoutARecipe | Sample photo 2 appears after Use Sample Photos (113) | model / `photosAreAddedRemovedByIdAndFlagUnreadableOnes` (add, order, identity) | Needs one photo row in the view; stays as wiring | stays: view draws the photo row and the stub's sample button |
| testImportFromPhotosAndAPageWithoutARecipe | Read Photos reads the photos and opens the editor (115, 122 to 128) | model / `readingPhotosSendsThemInOrder` for the request and phase; editor contents are task 3 | A photo import reaches the editor | draft (phase part only) |
| testImportFromPhotosAndAPageWithoutARecipe | "Reading" screen appears (118, optional wait) | model / `importingALinkReadsThenHandsOverToTheEditor` (`phase == .reading`) | Screenshot only; the reading view is drawn from `.reading` | stays: screenshot evidence, not an assertion |
| testImportFromPhotosAndAPageWithoutARecipe | A page without a recipe shows "No recipe found" (134) | model / `tryAgainIsOfferedOnlyForAFailureARepeatCanFix` (`.failed`, no retry for `noRecipe`) for the rule; the wording is the app's `RecipeImportError` | Error element shows the app's message | stays: the words come from the app's `RecipeImportError.localizedDescription` |
| testImportFromPhotosAndAPageWithoutARecipe | Start an Empty Recipe opens the empty editor (136, 137) | model / `startingAnEmptyRecipeIsOnlyOfferedAfterAFailure` (`.editing(nil)`) | `recipe-empty` is shown in the editor | draft (transition only; `recipe-empty` is the editor's, task 3) |
| testImportFromPhotosAndAPageWithoutARecipe | Try Again is not offered for "no recipe" (implicit: test never taps it) | model / `tryAgainIsOfferedOnlyForAFailureARepeatCanFix` | View hides the button when `canTryAgain` is false (no UI assertion exists today) | draft (new coverage, no UI assertion to retire) |
| testEvidenceDarkModeScreenshots | Link typed, Import, editor shown (188 to 195) | none | n/a | stays: evidence test, screenshots only |
| helpers | Opening the sheet by menu, shortcut or toolbar (216, 222, 225) | none | n/a | stays: wiring/view behaviour (menus, shortcuts, toolbar) |
| helpers | Sheet closes on Cancel or Escape (289) | model / `cancelOutsideReadingLeavesThePhaseAlone` and `cancellingWhileReadingDropsALateResultAndFailure` cover only the model's part | Dismissal itself | stays: presentation (dismiss) |

## Rules with no UI assertion today (new Linux coverage)

| Rule | Model test |
| --- | --- |
| Cancel while reading returns to the form and drops a late result or failure | `cancellingWhileReadingDropsALateResultAndFailure` |
| A new run drops the result of the one it replaced | `aNewRunDropsTheResultOfTheOneItReplaced` |
| Dropped or pasted link text fills the field, trimmed | `droppedTextFillsTheLinkOnlyWhenItIsALink` |
| "Some files aren't photos" flag from chosen count vs read count | `photosAreAddedRemovedByIdAndFlagUnreadableOnes` |
| Observation fires when the phase changes | `viewsAreToldWhenThePhaseChanges` |

## Reading the ledger

Only two assertions (lines 50 and 51, the invalid-link footer and disabled Import) are fully a model rule, and they sit inside the kept gate journey, so retiring them saves no test and no time. The other two import tests (`testImportFromPhotosAndAPageWithoutARecipe`) mix model rules with the editor and the sample-photo stub, so none can be retired whole by the import sheet's model alone. This is an input to the go/no-go report, not a verdict.
