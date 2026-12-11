# Plan 65 results: final measurement

Numbers come from one full run: PR run 48793691958 (d7264c4, 2026-12-11, `ui-evidence` label, every gate and evidence test plus iPad), all jobs green. The second run, 48808049084 (cb9d90e), died of "GitHub Actions has encountered an internal error when running your job" on all four Apple jobs after about 46 minutes (the macOS log stops mid-test at 15:32:44; the jobs were cancelled together at 15:44:28). It is not a test failure and gives no numbers. The success criterion "two full runs in a row pass" is therefore not met yet: the coordinator needs to re-run it. cb9d90e differs from d7264c4 only in QuickLoggingTests (one check moved later) and the budget script's total row.

Baseline: nightly 48470897066 (d48bdfa) plus the four classes it didn't run (see `baseline/RUNS.txt`). Raw tables are in `after/`.

## Targets: both missed

| Platform | Gate s before | Gate s after | Target | Over target by | Launches before | Launches after |
|---|---:|---:|---:|---:|---:|---:|
| macOS | 2331 | 2010 | 1500 | 510 | 105 | 88 |
| iPhone (both shards) | 3523 | 3316 | 2400 | 916 | 92 | 81 |
| iPad (no target) | 2018 | 1653 | - | - | - | - |

Launches are counted by `Launch ca.furrypaws.healthtracker` lines, which is what `ui-test-budget.sh` counts (`after/launches-by-launch-line.txt`). The baseline's measure files count top-level `Open` lines instead (macOS 113, iPhone 92); the after run's `Open` count is inflated (macOS 119, iPhone 80 per `after/measure-*.txt`) because main's Settings helper now calls `app.activate()`, which logs a second `Open` per test on macOS. Use the Launch-line figures.

Nothing was cut to reach the targets. Four things make the real gain smaller or larger than the table:

1. The after figures leave out `DuplicateFoodTests/testMergeTwoYogurtsKeepsTheLogAndUndoes` and `RecipeTests/testBuildNestedRecipesLogAndRecalculate`: main quarantined them (#288) after the baseline, so they ran in the non-blocking step. Their baseline times were 40 s + 159 s on macOS and 39 s + 184 s on iPhone, in the "before" totals. The quarantine step's wall time (macOS 135 s, iPhone 1/2 195 s, both tests plus xcodebuild startup) is an upper bound for them. Counting it, the after totals are about 2145 s (macOS) and 3510 s (iPhone). The quarantine list is now empty on main (#301), so they count again once #292 lands.
2. Main added tests the baseline didn't have: `WeightGoalTests` gained `testMyGoalsOrderAndDailyGoalHeader`, `testTypedGoalsAreSavedOnLeavingThePane` and `testWarningMovesToTheDailyGoal` (+74 s macOS, +318 s iPhone, launches 4 to 8 on both: the only class whose launches rose), and `TodayTests` and `SettingsTests` changed with the Settings panes (#281).
3. Dark-mode passes moved from gate tests to evidence tests, so evidence time rose (macOS 574 to 687 s, iPhone 1072 to 1325 s): the time moved, it wasn't all removed.
4. Runner noise is large on iPhone. `RecipeImportTests` went 299 to 513 s (its three tests took 100, 221 and 191 s against 109, 111 and 79 s), with the same launches and almost no long reads. Two tests were retried once (CI warnings): `WeightGoalTests.testTypedGoalsAreSavedOnLeavingThePane` on iPhone 1/2 and `TodayTests.testGoalSavesOnlyChanges` on iPhone 2/2. Run 2 would have told us the spread.

Long-read runs (15 or more consecutive read activities, gate tests only): macOS 425 s before, 59 s after; iPhone 400 s before, 16 s after. The helper-loop fix did what it was meant to do. What remains is the tests' own work.

## Job wall times (Test step)

| Job | Nightly 48470897066 | Run 48793691958 | Change |
|---|---:|---:|---:|
| macOS Test | 2620 s | 2716 s | +96 s |
| iPhone 1/2 Test | 1853 s | 2828 s | +975 s |
| iPhone 2/2 Test | 2715 s | 2293 s | -422 s |
| iPhone both shards | 4568 s | 5121 s | +553 s |
| iPad Test | 2816 s | 2743 s | -73 s |

Wall time did not fall. The nightly ran fewer classes (no WelcomeTests, SettingsTests, AmountTests or LogDragTests, about 300 s of gate and evidence time on each platform), the iPhone shard split moved (1/2 now carries more), evidence time rose as above, and iPhone 1/2 also ran the retried test. The macOS Test step's full-run limit is 75 minutes (4500 s): 2716 s leaves 1784 s (about 30 minutes) of headroom. Run 2's macOS Test step was cut off by the internal error, so there is no second sample.

## Where the remaining time is

macOS gate seconds, from the full run (before is the combined baseline; launches by Launch line):

| Class | Gate s before | Gate s after | Launches before | Launches after |
|---|---:|---:|---:|---:|
| ScanFlowTests | 353 | 337 | 14 | 10 |
| BarcodeTests | 312 | 218 | 18 | 13 |
| WeightGoalTests | 90 | 164 | 4 | 8 |
| QuickLoggingTests | 143 | 135 | 4 | 3 |
| ReferenceFoodsTests | 98 | 104 | 3 | 2 |
| RecipeImportTests | 125 | 92 | 3 | 3 |
| TodayTests | 80 | 85 | 7 | 6 |
| RecipeTests | 143 | 72 | 3 | 2 |
| BackupUITests | 59 | 70 | 4 | 4 |
| TrendsTests | 67 | 65 | 3 | 3 |
| InspectorTests | 45 | 64 | 3 | 3 |
| FoodsWeightInspectorTests | 63 | 64 | 3 | 3 |
| MealRecipeTests | 68 | 63 | 4 | 4 |
| AmountTests | 124 | 60 | 3 | 3 |
| LogDragTests | 74 | 57 | 3 | 1 |
| SettingsTests | 67 | 54 | 2 | 2 |
| LoggingFlowTests | 57 | 52 | 2 | 1 |
| DuplicateFoodTests | 115 | 52 | 4 | 2 |
| AddFoodTests | 48 | 39 | 2 | 2 |
| WelcomeTests | 37 | 35 | 3 | 3 |
| EmptyMealsTests | 37 | 27 | 3 | 2 |
| RecipeSharingTests | 22 | 25 | 2 | 2 |
| DeveloperSettingsUITests | 36 | 24 | 2 | 1 |
| TodayInspectorTests | 20 | 21 | 1 | 1 |
| SmokeTests | 11 | 10 | 1 | 1 |
| AboutVersionTests | 25 | 10 | 2 | 1 |
| SiriTests | 7 | 6 | 1 | 1 |
| HealthUITests | 5 | 6 | 1 | 1 |
| ScrollingTests | 0 | 0 | 0 | 0 |

The classes that hold the macOS time: `ScanFlowTests` (337 s, 10 launches), `BarcodeTests` (218 s, 13), `WeightGoalTests` (164 s, 8), `QuickLoggingTests` (135 s). Those four are 854 s of 2010 s. The target needs 510 s more out of them and the next group (`ReferenceFoodsTests`, `RecipeImportTests`, `TodayTests`, `RecipeTests`), mostly work the tests do (scans, barcode sheets, long forms), not helper waiting.

iPhone gate seconds, both shards (same columns):

| Class | Gate s before | Gate s after | Launches before | Launches after |
|---|---:|---:|---:|---:|
| RecipeImportTests | 299 | 513 | 3 | 3 |
| WeightGoalTests | 114 | 432 | 4 | 8 |
| BarcodeTests | 524 | 421 | 16 | 11 |
| TodayTests | 165 | 172 | 7 | 6 |
| QuickLoggingTests | 189 | 153 | 4 | 3 |
| ScanFlowTests | 180 | 148 | 6 | 4 |
| BackupUITests | 189 | 142 | 5 | 5 |
| ReminderTests | 164 | 128 | 7 | 7 |
| ReferenceFoodsTests | 136 | 115 | 2 | 2 |
| MealRecipeTests | 119 | 111 | 3 | 3 |
| RecipeTests | 273 | 91 | 3 | 2 |
| LoggingFlowTests | 88 | 91 | 1 | 1 |
| DuplicateFoodTests | 140 | 89 | 4 | 2 |
| AmountTests | 146 | 89 | 2 | 2 |
| DeveloperSettingsUITests | 161 | 87 | 3 | 2 |
| AddFoodTests | 82 | 72 | 2 | 2 |
| WelcomeTests | 75 | 63 | 3 | 3 |
| SettingsTests | 78 | 61 | 2 | 2 |
| RecipeSharingTests | 52 | 56 | 2 | 2 |
| TrendsTests | 57 | 53 | 2 | 2 |
| ScrollingTests | 63 | 50 | 2 | 1 |
| EmptyMealsTests | 75 | 49 | 3 | 2 |
| HealthUITests | 43 | 32 | 1 | 1 |
| SmokeTests | 25 | 27 | 1 | 1 |
| InspectorTests | 19 | 25 | 1 | 1 |
| AboutVersionTests | 30 | 17 | 1 | 1 |
| TodayInspectorTests | 21 | 16 | 1 | 1 |
| SiriTests | 16 | 13 | 1 | 1 |
| FoodsWeightInspectorTests | 0 | 0 | 0 | 0 |

The classes that hold the iPhone time: `RecipeImportTests` (513 s in this run, three launches; 299 s at the baseline, so mostly runner noise), `WeightGoalTests` (432 s, 8 launches; 318 s of the rise is main's three new tests), `BarcodeTests` (421 s, 11 launches). Together 1366 s of 3316 s.

iPad (nightly baseline vs this run, no target): gate 2018 s to 1653 s, evidence 668 s to 847 s.

## Inventory comparison (`after/compare-*-missing.txt`)

Sources half (tree at cb9d90e against the baseline's 59abd71): 14 rows reported, 0 lost.
- 13 are `Dark ...` screenshot names (and `add-entry`) that were in the gate class of `DeveloperSettingsUITests`, `EmptyMealsTests`, `QuickLoggingTests` and `ReferenceFoodsTests` and are now in the same class's `:evidence` rows (the dark passes moved to `testEvidence...` tests in task 4 and the merges). Each is present under `Class:evidence` in the after sources. The `add-entry` row is the navigation press inside the moved dark pass. Parser artifact of the class suffix.

Run half (run 1's four logs against the baseline's nightly logs): 174 rows reported, none a lost check. They fall into:
- Dark screenshots and ids moved from a gate test to an evidence test (`EmptyMealsTests`, `QuickLoggingTests`, `ReferenceFoodsTests`, `DeveloperSettingsUITests`, plus `entry-recent-Natural peanut butter` and `add-entry`): present under `Class:evidence` in the after run. Same artifact as above.
- Quarantined tests (main, #288, after the baseline): `DuplicateFoodTests/testMergeTwoYogurtsKeepsTheLogAndUndoes` (merge ids, `Merge Foods sheet`, `Foods after merge`, `Foods in Edit mode`, `Edit menu with Merge Foods`, entry and food rows) and `RecipeTests/testBuildNestedRecipesLogAndRecalculate` (`Recipes 01` to `09`, recipe ingredient and food ids). They didn't run in the gate step, and their step's output isn't in the job logs. Their sources are unchanged and present in the sources half. They count again with #301.
- Main's drift between the nightly (d48bdfa) and the baseline sources (59abd71), none of it in this branch: the Settings panes (#281) renamed the `Data` tab, `General` and `Settings > Data ...` screenshots to `Backup & Restore` and removed the `General`/`Data` tab lookups; `03 Amount changed to 2 bowls` is now `03 Amount changed to 620 g`; the About version row `0.1.0 (d48bdfa)` is the build hash; `HealthUITests` and `LoggingFlowTests` no longer look up the `Today` and `HealthTracker` tab labels on iOS (they open Settings through `settings-pane-*`); `WeightGoalTests:evidence` ids `goal-value` and `weightGoal.warning` are now looked up in the gate class. None of these names are in the baseline's sources, so the sources half doesn't list them.
- Tab-icon probes (`sun.max`, `list.bullet.rectangle`, `Today`, `Log` on iOS) in `DuplicateFoodTests`, `RecipeTests`, `WelcomeTests`: lookups made by the tab-selection helper while it probed, not assertions. The helper-loop fix (task 2) stops at the first match, so the unneeded probes no longer run. The sources half has no such row either.

No real lost check. The one ledger row: `HealthCore` `BarcodeTests/aLookupSearchesTheRegionsOwnFileFirst` passes by name on Linux (`swift test --filter`).

## `ui-media` (artifact `ui-media`, subfolders ios-1, ios-2, ipad, macos; names from each manifest)

Baseline: nightly 48470897066. After: run 48793691958. The file names are not identical: the differences, per platform, all come from the causes above.
- Missing from after, all platforms: the quarantined tests' screenshots (`Recipes 01` to `09`, `Merge Foods sheet`, `Foods after merge`, `Foods in Edit mode`, iPhone and macOS; macOS also `Edit menu with Merge Foods`; iPad has the same recipe and merge ones). Back with #301.
- Missing and replaced by the Settings rename (#281): `Settings > Data`, `Settings > Data, dark`, `Fresh Start 1/4/5, Settings > Data ...`, `Sample Data 1, Settings > Developer`, `Settings > Developer, dark` are now `Settings > Backup & Restore ...`, `Backup & Restore > Developer ...`. `03 Amount changed to 2 bowls` is now `03 Amount changed to 620 g`.
- Extra in after: screenshots of classes the nightly never ran (Welcome, Settings panes, Amount, LogDrag) and some dev attachments (screen recordings, UI snapshots, debug descriptions from a retried test).
- None of the four moved dark passes lost a screenshot: `Dark Edit Meal for an empty Breakfast`, `Dark Log Again confirmation` and the rest are in both lists.

Not done: the visual before/after comparison of each merged or renamed class's images. The baseline artifact is the nightly at d48bdfa, behind this branch on main, so most pairs would differ for reasons that have nothing to do with this plan. File names only. A reviewer who wants pixel pairs should compare against a run on main after the Settings changes.

## Budget file, durations table and checks

- `.github/scripts/ui-test-budget.txt`: slowest measured run plus 15%, rounded up to 5 s (minimum 5 s), launches exact. One run only, so "slowest of two" is "the one". `DuplicateFoodTests` and `RecipeTests` include their quarantined test (estimated from the quarantine step's wall time, split by baseline times; one launch each): macOS +27 s and +108 s, iPhone +34 s and +161 s. The first full run on main should replace those.
- `.github/scripts/ui-test-durations.txt`: replaced with `ui-test-durations.sh` over run 1's two iPhone logs, same estimate added to the two classes' gate figures, `LogDragTests 0 0` kept.
- `test-ui-test-selection.sh` expected lists changed: the table's smaller times let the 450 s cap admit `AddFoodTests` (lines 210, 211, 218) and `EmptyMealsTests` (line 219) where they were deferred. The behaviour tested (the cap) is unchanged.
- Passing: `test-ui-test-budget.sh`, `test-ui-test-selection.sh`, `scripts/check-ui-test-map.sh`. `ui-test-budget.sh` on run 1's logs with the committed file: macOS and iPhone both exit 0 with no warnings (totals 2011 s of 2545 budgeted and 88 launches of 90; 3316 s of 4110 and 81 of 83).
- #301 (quarantine list now empty on main) also adds `-ui-animations NO` for `RecipeImportTests` and the two quarantined tests. Our runs don't include it, so the next full run on main may move those three classes' times.

## Second full run

PR run 48819503103 on 1956f87 (gate tests, plus evidence tests only for the classes this PR changes; no iPad). Its first macOS attempt hit the runner GPU hang (#78): the watchdog stopped the Test step, and the new `windowserver-hung` marker made the quarantined-tests step finish in under a minute instead of waiting out 20. The re-run macOS job and both iPhone shards passed.

| | Gate s, run 1 | Gate s, run 2 | Baseline | Launches, run 2 |
|---|---:|---:|---:|---:|
| macOS | 2,010 | 2,260 | 2,331 | 90 |
| iPhone (both shards) | 3,316 | 3,492 | 3,523 | 83 |

Test step wall times: macOS 2,874 s, iPhone 1/2 2,752 s, iPhone 2/2 2,413 s.

Against run 1's budget file, run 2 went over on five macOS classes (AddFoodTests, AmountTests, LogDragTests, RecipeImportTests, ReferenceFoodsTests) and SiriTests on iPhone: runner variance between runs is larger than 15%. `ui-test-budget.txt` now takes the slower of the two runs for each class, plus 15%. The gate-time savings are within that variance; the reliable gains are launches (macOS 105 to 88-90, iPhone 92 to 81-83) and long-read time (macOS 425 to 59 s, iPhone 400 to 16 s in run 1).
