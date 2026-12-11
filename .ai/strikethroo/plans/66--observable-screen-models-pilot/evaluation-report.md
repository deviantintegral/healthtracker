# Evaluation report: plan 66, observable screen models pilot

## Stop 1: go/no-go after candidate testing

### Baseline

Produced by `bash .ai/strikethroo/plans/66--observable-screen-models-pilot/measure.sh 48666529541`. The figures below are that script's output; rerun it to reproduce them.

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
