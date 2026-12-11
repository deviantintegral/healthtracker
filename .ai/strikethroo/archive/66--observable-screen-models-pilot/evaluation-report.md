# Evaluation report: plan 66, observable screen models pilot

## Stop 1: go/no-go after candidate testing

*Written on 2026-12-11, before the user's answer, and left as written. Where it places code on PR #295 or on the branch `refactor/66-recipe-editor-model`, read the tag `pilot/66-screen-models` instead. After the no-go, both models and their tests live only there, and the branch was deleted. The tag holds the import sheet's model after the API change. Its tests pass there. See the final report below.*

### Baseline

Produced by `bash .ai/strikethroo/archive/66--observable-screen-models-pilot/measure.sh 48666529541`. The figures below are that script's output; rerun it to reproduce them.

- **Run**: 48666529541, a push to `main` for #290 (`fix(foods): always show the search field on iPhone`).
- **Commit**: `b3d4988d39ba0f7988bcbc9e28e0243a05de5080`. **Date**: 2026-12-10, started 22:50:55Z.
- **Why this run.** The rule is the newest full run on `main` in which every gate test in the Test step passed. Since #286 (697d10e, "run only affected gate tests on pushes to main") pushes to `main` run only affected gate tests, so after plan 63's merge no full run exists yet except the nightly 48712168010 (`59abd71`, 2026-12-11 04:17Z), which was still queued or running when this was recorded. Run 48666529541 is the newest full run (both iPhone shards, macOS and the Linux job) and every job succeeded: no failed test case, no retry, 88 gate tests on iPhone and 98 on macOS besides the quarantined ones. It is newer than nightly 48470897066, the plan's fallback. If the pending nightly passes before the "after" figures are taken, the user may prefer to re-record against it: run `measure.sh` on it and replace this section.
- **Evidence tests**: none ran in this run (a push run on `main` runs gate tests only), so the evidence exclusion is empty on both platforms.
- **Noise.** This runner was slower than the planning nightly (whole gate 4,114.6 s and 2,706.3 s here, against 3,224 s and 2,029 s in the plan's Background). Single tests vary widely: `testImportFromALinkResolveAndSave` took 255.2 s on iPhone here and 111 s in the nightly. The bar's test count is not affected by runner speed; its percentages are, so compare like with like and keep the smaller-figure rule.

### Per-test gate seconds (longest attempt)

| Gate test | iPhone (s) | macOS (s) |
| --- | --- | --- |
| `RecipeImportTests.testImportFromALinkResolveAndSave` | 255.2 | 80.1 |
| `RecipeImportTests.testHandMadeRecipeMethodAndLink` | 110.2 | 68.5 |
| `RecipeImportTests.testImportFromPhotosAndAPageWithoutARecipe` | 212.0 | 69.7 |
| `RecipeTests.testStaleIngredientIsFlaggedUntilFixed` | 106.5 | 36.9 |
| `RecipeTests.testRecipePhotoAndRating` | 45.3 | 66.2 |
| `MealRecipeTests.testSaveMealAsRecipeWithSuggestedName` | 56.2 | 17.3 |
| `MealRecipeTests.testDefaultNameWithoutAppleIntelligenceDeletedFoodAndCancel` | 49.8 | 18.6 |
| `MealRecipeTests.testTypedNameIsKept` | 36.9 | 23.1 |
| `MealRecipeTests.testMacSelectedFoodsAndShortcut` | not run | 16.4 |
| `RecipeTests.testBuildNestedRecipesLogAndRecalculate` | quarantined (184.2, not counted) | quarantined (158.6, not counted) |

### Totals

| | iPhone (both shards) | macOS |
| --- | --- | --- |
| **Pool per platform after quarantine** | **872.2 s, 8 tests** | **397.0 s, 9 tests** |
| **25% of the pool** | **218.1 s** | **99.2 s** |
| Whole gate (no evidence, not quarantined) | 4,114.6 s, 88 tests | 2,706.3 s, 98 tests |
| Pool as a share of the gate | 21.2% | 14.7% |

For reference only: before quarantine the pool would be 1,056.4 s on iPhone and 555.5 s on macOS (25%: 264.1 s and 138.9 s). The bar uses the figures after quarantine, on both sides.

### Quarantined pool tests

`.github/scripts/ui-test-quarantine.txt` lists one test per line as `Class/test #ISSUE`. It has two entries, both tracked in #288:

- `RecipeTests/testBuildNestedRecipesLogAndRecalculate #288`: **in the pool classes.** In neither total; retiring it would count for nothing.
- `DuplicateFoodTests/testMergeTwoYogurtsKeepsTheLogAndUndoes #288`: outside the pool; left out of the gate totals.

`RecipeImportTests/testImportFromALinkResolveAndSave` is not on the list, although plan 63 expected it might qualify. It took 255.2 s on iPhone here, under the 5-minute allowance. If it is quarantined later the pool changes: record that and rerun `measure.sh`.

### The two views

Counted at `4cf3899` (branch `refactor/66-screen-models-pilot`) with `wc -l` and `grep -cE '^\s*@State\b'`.

| File | Lines | `@State` properties |
| --- | --- | --- |
| `HealthTracker/RecipeImport/RecipeImportSheet.swift` | 382 | 12 |
| `HealthTracker/Foods/RecipeEditor.swift` | 800 | 27 |

### Measure script output (baseline)

```
== before: 48666529541
   run: b3d4988 2026-12-10T22:50:55Z fix(foods): always show the search field on iPhone (#290)
 iPhone (all shards):
  Pool tests (gate, not quarantined):
    MealRecipeTests/testDefaultNameWithoutAppleIntelligenceDeletedFoodAndCancel                         49.8 s
    MealRecipeTests/testSaveMealAsRecipeWithSuggestedName                                               56.2 s
    MealRecipeTests/testTypedNameIsKept                                                                 36.9 s
    RecipeImportTests/testHandMadeRecipeMethodAndLink                                                  110.2 s
    RecipeImportTests/testImportFromALinkResolveAndSave                                                255.2 s
    RecipeImportTests/testImportFromPhotosAndAPageWithoutARecipe                                       212.0 s
    RecipeTests/testRecipePhotoAndRating                                                                45.3 s
    RecipeTests/testStaleIngredientIsFlaggedUntilFixed                                                 106.5 s
  Pool total:  872.2 s over 8 tests
  Pool 25%:    218.1 s
  Gate total:  4114.6 s over 88 tests (pool is 21.2% of it)
  Quarantined tests in the log (in neither total):
    DuplicateFoodTests/testMergeTwoYogurtsKeepsTheLogAndUndoes                                          39.2 s
    RecipeTests/testBuildNestedRecipesLogAndRecalculate                                                184.2 s  [pool class]
  Evidence tests in the log (in neither total): 0, 0.0 s
 macOS:
  Pool tests (gate, not quarantined):
    MealRecipeTests/testDefaultNameWithoutAppleIntelligenceDeletedFoodAndCancel                         18.6 s
    MealRecipeTests/testMacSelectedFoodsAndShortcut                                                     16.4 s
    MealRecipeTests/testSaveMealAsRecipeWithSuggestedName                                               17.3 s
    MealRecipeTests/testTypedNameIsKept                                                                 23.1 s
    RecipeImportTests/testHandMadeRecipeMethodAndLink                                                   68.5 s
    RecipeImportTests/testImportFromALinkResolveAndSave                                                 80.1 s
    RecipeImportTests/testImportFromPhotosAndAPageWithoutARecipe                                        69.7 s
    RecipeTests/testRecipePhotoAndRating                                                                66.2 s
    RecipeTests/testStaleIngredientIsFlaggedUntilFixed                                                  36.9 s
  Pool total:  397.0 s over 9 tests
  Pool 25%:    99.2 s
  Gate total:  2706.3 s over 98 tests (pool is 14.7% of it)
  Quarantined tests in the log (in neither total):
    DuplicateFoodTests/testMergeTwoYogurtsKeepsTheLogAndUndoes                                          39.8 s
    RecipeTests/testBuildNestedRecipesLogAndRecalculate                                                158.6 s  [pool class]
  Evidence tests in the log (in neither total): 0, 0.0 s
```

### How to measure again

- One run: `bash measure.sh RUN_ID`, or a directory of downloaded logs whose names contain `iphone` (any number of shards) or `macos`.
- Two runs: `bash measure.sh BASELINE_RUN_ID AFTER_RUN_ID` adds, per platform, the tests retired and added in the three pool classes, the net count against the bar of 2, the pool seconds saved as a percentage against the bar of 25%, and the baseline seconds of the retired tests alone (for the smaller-figure rule).
- It reads the quarantine list from the checkout; set `QUARANTINE=` to use another file. Downloaded logs go to a new directory under /tmp (`MEASURE_CACHE` overrides it). Evidence tests and quarantined tests are excluded from every total and listed separately.

### Recommendation (read this first)

**No-go**, on the evidence. Candidate testing found no gate UI test that either model lets the plan retire whole, so the projection is 0 tests and 0% on both platforms against a bar of 2 tests and 25%. The models work: 18 Linux tests run in about 0.02 s, the import sheet rewired onto its model builds warning-free on iOS and macOS, and its 4 iPhone `RecipeImportTests` pass on the Mac VM. But every pool test mixes a model rule with wiring a model test can't replace: the store round trip, the ingredient picker, the camera, the stubbed import pipeline, or a Foods row. The plan's own rule keeps those.

If you value the pattern for future features rather than for retiring today's tests, "go for the import sheet only" is the alternative. It lands a small, tested model and a 349-line view (from 382), but expect stop 2 to show a miss. Planning's best case (4 tests, about 46% on both platforms) depended on readings the ledger doesn't support.

### The models

**Import sheet** (`RecipeImportSheetModel<Photo, Result, Failure>`, 181 lines, on PR #295):
- **Absorbed:** link text and status (`RecipeLink`), Import and Read Photos enablement, the invalid-link footer rule, photos (add, remove by id), the unreadable-photos flag, the phase machine (input, reading, failed, editing), the last request, Try Again's rule, Start an Empty Recipe, cancel, dropping a late result (a generation counter), and dropped or pasted link text.
- **Stayed in the view:** the camera, Photos picker, file importer, drop and paste item loading, camera availability, the stub's sample buttons, and every word. The view passes in the import work on each run, because that work needs the environment's `modelContext`, which a model held in `@State` can't see at init.
- **Class or struct:** the phase machine needs a class: it owns the running task and drops late results. The link and photo rules would have worked as a struct.

**Recipe editor** (`RecipeEditorModel<Ingredient, Unmatched>`, 325 lines, on branch `refactor/66-recipe-editor-model`, no PR):
- **Absorbed:** name, servings, cooked weight, ingredients, method, source link, rating, photo and its load token, the import review's bookkeeping, Save enablement, unsaved changes against a plain saved snapshot, ingredient moves and removals, resolving or removing an imported line, the stale photo-load guard, the meal-name suggestion rule, and the live nutrition summary through `RecipeCalculator`.
- **Stayed in the view:** the navigation path, `IngredientPicker`, `AmountForm`, photo presenters and thumbnails, focus and selection, the store's loop check, the save alert, the import notice, and the write through `RecipeStore.save` inside `ModelContext.edit`.
- **Live label:** it can be kept. The ingredient protocol's `values` maps to `RecipeIngredientDraft.values`, which already reads the live food. The model reads it on every access. `RecipeStore`'s interface doesn't change. Only an app-hosted unit test can prove this; it would come in implementation, not now.
- **Class or struct:** only the photo-load token and the ask-once name suggestion gain from a class. The bookkeeping, moves and the unsaved-changes comparison are pure value logic that would have worked as structs.

### Linux tests

18 tests in 2 suites in `HealthScreenModelsTests`: 11 for the import sheet and 7 for the editor. They run in about 0.02 s. `swift test -Xswiftc -warnings-as-errors` in `Packages/HealthCore` passes on both branches. Model code plus tests: 413 lines for the import sheet and 595 for the editor.

They cover rules no UI test checks today: cancel dropping a late import, a new run replacing an old one, pasted links trimmed, the unreadable-photos flag, ingredient moves at the ends, which fields count as unsaved changes, the stale photo load, and the name suggestion being asked once. This is the pilot's clearest gain.

### Draft ledger and projection

See `ledger.md`. Only these UI assertions are wholly a model rule:
- the invalid-link footer and disabled Import;
- Save disabled for an invalid source link, and while imported lines are unmatched;
- the meal-name suggestion rules.

Each sits inside a test that also checks wiring the plan says must stay. So no whole test retires.

`python3 project-stop1.py` (baseline run 48666529541):

| Scenario | iPhone | macOS | Bar |
| --- | --- | --- | --- |
| Ledger (firm): none | 0 tests, 0.0% | 0 tests, 0.0% | missed |
| Generous: `testHandMadeRecipeMethodAndLink` (drops the only check that a typed method and link survive save and reopen) | 1 test, 12.6% | 1 test, 17.3% | missed |
| Planning's best case: 4 tests | 4 tests, 46.9% | 4 tests, 45.3% | met, but the ledger doesn't support it |

The bar is not reachable on either platform under the plan's retirement rules.

### The Mac VM check of the view side

It ran on throwaway branch `throwaway/66-view-check` (`d159936`, never pushed or merged), with the sheet rewired onto the model and the product added to the iOS and macOS app in `project.yml`.
- **`run.sh build`:** passed with "no warnings" on macOS and iPhone, after fixing two compile errors that are now findings:
  - The app already has a `struct RecipeImportFailure`, which shadowed the model's protocol of the same name. The protocol is now `RecipeImportRetryable`.
  - Instantiating the model with `Result = RecipeImport?` made a double optional. Use `RecipeImport`, because the phase already carries the optional.
- **No Swift 6 sendability or isolation diagnostics.** That covers the `@MainActor` typed-throws importer and the task inside the model.
- **iPhone, `RecipeImportTests`:** all 4 passed (48 to 97 s each). That covered `@Bindable` link text, model-enabled buttons, the model held in `@State` across renders, the photos path, the no-recipe failure without Try Again, and Start an Empty Recipe.
- **macOS, `RecipeImportTests`:** 2 passed (link import, 52 s; hand-made recipe, 46 s). 2 failed at File > Import Recipe… with "timed out while waiting for menu open notification". The same test fails identically on the unmodified commit, and `LoggingFlowTests.testFileMenuOpensNewItemForms` fails the same way on that VM. This is a VM menu-bar problem, not the rewire.
- **Unverified:** on macOS, the photos path and the failure UI. The camera, Photos and file presenters (issue #34) are untested on macOS: no test opens them, and the `.observes` lines and presentation state were unchanged.
- **After the check:** the model's API changed to pass the import work per run (`importLink(using:)`), as the check suggested, to drop a context-holder class. Linux tests pass on the new API. The VM compiled the earlier API.

### What candidate testing changed

Nothing user-visible, and no view on PR #295. That PR holds only the target, the import sheet model, its tests and this plan's files. The editor model waits on its branch, as the plan requires.

**User's answer (date):** No-go (2026-12-11), as recommended: the projection retires 0 UI tests against a bar of 2 and 25%. Relayed by the coordinator session.

## Final report: no-go after stop 1

**Verdict:** the pilot stopped at stop 1 on the user's no-go. No view was rewired, no UI test was retired, and no screen model reached `main`. Against the bar (projected, since nothing was implemented):

| Part of the bar | iPhone | macOS |
| --- | --- | --- |
| Gate UI tests retired (at least 2) | 0: miss | 0: miss |
| Pool seconds saved (at least 25%) | 0.0%: miss | 0.0%: miss |
| No conversion bug reaching `main` | Nothing merged, so none | Nothing merged, so none |

**What happened to the work:**
- Pull request #295 merges only this plan's record: the plan, its tasks, `measure.sh`, `project-stop1.py`, the ledger and this report. The `HealthScreenModels` target was dropped from it, so no unused code lands. `Package.swift` and CLAUDE.md are unchanged.
- Both models and their 18 Linux tests are kept for reference on the tag `pilot/66-screen-models`. It is the import sheet's model (after the API change) merged with the editor's model; `swift test -Xswiftc -warnings-as-errors` passes there. The branch `refactor/66-recipe-editor-model` was deleted after tagging, and the throwaway view-check branch was never pushed.
- Tasks 6 to 10 (implementation, stop 2) did not run.

**What the pilot showed, and didn't:**
- It didn't show any saving in UI test time for these screens. The long recipe UI tests mostly prove the screens are wired to the store, picker, camera and import pipeline, which a model test can't replace.
- It did show that `@Observable` models generic over Apple-only types build warning-free on Linux in Swift 6 and on Xcode. A model test runs in about a millisecond, and rules that no UI test checks today can be covered.
- It couldn't measure whether future features would need fewer UI tests.

**Drafted rule (not supported by the verdict; not added to CLAUDE.md):** "A screen whose state rules are worth testing on Linux keeps that state in an `@Observable` model in `HealthScreenModels`, generic over Apple-only types. The model returns values and enums. Views word them, present sheets and perform writes through the HealthStore helpers." The data suggests a narrower lesson instead: before converting a screen to cut UI test time, ledger its UI tests first. A test retires only when every assertion in it is a rule rather than wiring.
