# Plan 66 ledger: UI assertions and the tests that could replace them

The model tests named here are on the tag `pilot/66-screen-models`, not on `main`: the plan stopped at stop 1 on a no-go.

Draft. Nothing is retired yet; a row's status changes only after the replacing test passes by name and the screen keeps a wiring assertion (plan "Retiring UI tests").

Columns: `| UI test | Assertion (line) | Replaced by (target / suite / test) | Wiring assertion kept | Status |`

All model tests are in `HealthScreenModels / RecipeImportSheetModelTests` (abbreviated "model" below). Editor assertions are in the second table below; there "editor model" is `HealthScreenModels / RecipeEditorModelTests`.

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

## Recipe editor (`RecipeTests`, `MealRecipeTests`, `RecipeImportTests`)

Model tests: `saveWaitsForEverythingTheFormNeedsAndHandsOverTheValues` (save), `unsavedChangesCompareTheFormWithTheSavedSnapshot` (unsaved), `ingredientsMoveRemoveAndChangeAmount` (ingredients), `importedLinesGoBackToTheirPlaceAndBlockSaveUntilHandled` (import), `aStalePhotoLoadIsIgnoredAndSaveWaitsForTheCurrentOne` (photo), `aSuggestedNameReplacesOnlyTheMealsDefaultAndIsAskedOnce` (name).

| UI test | Assertion (line) | Replaced by (editor model test) | Wiring assertion kept | Status |
| --- | --- | --- | --- | --- |
| RecipeImportTests.testHandMadeRecipeMethodAndLink | Invalid source link shows the footer and disables Save (167, 168) | save (`canSave` false for "not a link"; the footer text is `RecipeLink.parse`, tested in HealthCore) | The footer element exists (line 167 lookup) | draft: the Save-disabled assertion only |
| RecipeImportTests.testHandMadeRecipeMethodAndLink | A valid link saves and reopens with the normalised link (171 to 176) | save (`saveValues().sourceURL`) for the normalising; the reopen is store wiring | Save then reopen shows method and link | stays: wiring (store round trip) |
| RecipeImportTests.testImportFromALinkResolveAndSave | Save disabled while lines are unmatched (62) | import (`canSave` false with unmatched) | The journey's final Save-enabled assertion (92) | draft |
| RecipeImportTests.testImportFromALinkResolveAndSave | Resolving a line puts the food in the list (75) | import (position, caption line) for the placing; the picker and amount form are view | Journey continues to the saved recipe | stays: wiring (picker, amount form) |
| RecipeImportTests.testImportFromALinkResolveAndSave | Removing every unmatched line leaves none (79 to 83) | import (`removeUnmatched`, Save unblocked) | Remove buttons exist and the journey taps them | draft |
| RecipeImportTests.testImportFromALinkResolveAndSave | Save enabled after resolving every line (92) | import (`canSave` true again) | This is the wiring assertion kept | stays: wiring (the kept journey) |
| RecipeImportTests.testImportFromPhotosAndAPageWithoutARecipe | Name, notice, unmatched line, method and empty link in the editor from a photo import (122 to 127) | none: they check the app's import service and the stub, which model tests can't reach | n/a | stays: wiring |
| RecipeTests.testBuildNestedRecipesLogAndRecalculate | Energy per serving 140, 360, 200 as ingredients are added (64, 76, 92) | ingredients (`calculation.perServing` follows ingredients and amounts) for the sum; the labels come from the store | Final saved Foods row shows "kcal per serving" (65, 77, 93) | draft: model covers the live sum; the nested recalculation and the picker without loops (87, 88) are store and view |
| RecipeTests.testBuildNestedRecipesLogAndRecalculate | Picker offers no looping recipe (87, 88) | none: `RecipeStore.candidates` (HealthStore) | n/a | stays: wiring |
| RecipeTests.testRecipePhotoAndRating | Photo appears after choosing, removed after Remove (163, 195) | photo (`setPhoto`, `removePhoto`); thumbnails come from the app | Photo element appears and disappears | draft: state part only; camera, file panel, Foods thumbnail are view and store |
| RecipeTests.testRecipePhotoAndRating | Star taps rate, tap again clears (166 to 170, 193) | none: `RecipeRating.tapping` is HealthCore's, tested there; the model's `rating` is a plain value | Rating element label | stays: wiring (stars) |
| RecipeTests.testStaleIngredientIsFlaggedUntilFixed | "can't be converted" row text; amount fixed (see RecipeTests.swift, testStaleIngredientIsFlaggedUntilFixed) | none for the live label (`calculation.problems` follows `values`, the adapter's job; app unit test, task 9) | Row text | stays: wiring |
| MealRecipeTests.testSaveMealAsRecipeWithSuggestedName | Suggested name replaces the default (47) | name (`applyNameSuggestion`), with the model's answer stubbed | The name field shows the suggestion | draft: replacement rule only; the stub's delay and the field text are view |
| MealRecipeTests.testDefaultNameWithoutAppleIntelligenceDeletedFoodAndCancel | Default name stays with no suggestion (87, 88) | name (nil or blank answer leaves the default) | Name field value | draft |
| MealRecipeTests.testDefaultNameWithoutAppleIntelligenceDeletedFoodAndCancel | A deleted ingredient doesn't block Save (91, 93) | save (`canSave` has no deleted-food rule: the model never asks) | Save enabled | draft: only with an adapter that reports a deleted food as an ordinary ingredient; the label "(deleted)" is the row's |
| MealRecipeTests.testTypedNameIsKept | A typed name survives a late suggestion (121 to 123) | name (typed name never replaced) | Name field value | draft: the typing race and keyboard focus stay view; HealthCore already tests `replacement` |

Rules with no UI assertion today: moving by drag and by Move Up/Down, including the ends (`ingredientsMoveRemoveAndChangeAmount`); each field that counts as an unsaved change and each that doesn't, such as spacing and a link typed without its scheme (`unsavedChangesCompare...`); a stale Photos load (`aStalePhotoLoad...`, the rule is in the code with no test); the suggestion being asked once when the view's task reruns.

Whole tests retirable by the editor model alone: none. Every test above mixes a model rule with a store write, a picker, a camera or a Foods row. `testHandMadeRecipeMethodAndLink` loses one of two assertions and stays as the wiring test for hand-made recipes' method and link.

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
