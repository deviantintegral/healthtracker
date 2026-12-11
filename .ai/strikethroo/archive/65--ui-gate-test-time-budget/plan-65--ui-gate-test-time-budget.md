---
id: 65
summary: "Report a per-class time and launch budget for the UI gate tests in each CI job, and cut gate time in test code only: fixed helper loops, fewer launches, four screenshot tests moved to evidence, with an inventory that proves no coverage was lost"
created: 2026-12-10
---

# Plan: UI Gate Test Time Budget

## Original Work Order

> Give the UI gate suite a time budget (target about 10 minutes per platform) that CI enforces or reports, and get under it by cutting app launches: combine single-assertion tests into flows and move assertions that don't need the real UI down to package or unit tests. There are 137 XCUITests (37 evidence), roughly one app launch each, taking 20-30 s per test on the Mac VM and 30-100 s on CI; the gate Test step is 34-38 minutes per CI job.
>
> Boundaries with the sibling plans (don't plan their work): plan 63 owns .github/workflows/ci.yml's job structure and .github/scripts/ui-test-selection.sh (which tests a PR runs, a core tier, quarantine of flaky tests); if plan 65 needs a budget check step in CI or changes to ui-test-durations.txt/ui-test-durations.sh, say exactly what it needs so the two don't collide. Plan 64 owns scripts/mac-vm/*. Plan 66 is an @Observable pilot that moves one screen's logic into Linux-testable models (so "move assertions down a layer" in plan 65 is limited to logic that ALREADY lives in HealthCore/HealthStore or is trivially testable there today; don't plan app-code refactors).

## Plan Clarifications

The user answered on 2026-12-10, after seeing the measurements in Background. Every row says where its answer came from.

| Question | Answer |
| --- | --- |
| The gate tests take about 34 minutes on macOS and 54 on iPhone in CI. App launches are only 15% and 29% of that, so cutting launches can't reach 10 minutes. What should the budget be? | User (2026-12-10): "About 25 and 40 min". macOS about 25 minutes and iPhone about 40, set from measured results after merging launches and fixing slow helper code. No UI coverage is removed. "About half of today" and "hold 10 minutes" were not chosen. |
| What should happen when the gate tests go over budget? | User (2026-12-10): report only. A table in each job's summary and a warning. Timing noise never turns a run red. |
| Measurements found time outside app launches. Which may the plan use? | User (2026-12-10): "Fix helper loops". Test code only. The animations-off trial and an in-app reset hook were not chosen, so neither is in scope and the plan makes no app changes. |
| What is the scope? | User (2026-12-10) approved: "Test code and scripts only, no app changes: a budget script and per-class budget file that report gate seconds and launches in each CI job's summary (report only); merge gate tests that share launch settings into flows; fix the helper loops; rename four screenshot-only gate tests to testEvidence…; delete a UI assertion only where a named package test already holds the rule; a before/after inventory of assertions, element identifiers and screenshot names to prove no coverage was lost; refresh the stale durations table. Target about 25 min macOS and 40 min iPhone (from 34 and 54). iPad gets no budget." |
| Is backwards compatibility required? | Resolved in planning, none required: test names are internal. Class names, the methods the iPad list names and screenshot names are kept. |
| How do plans 63 and 65 share `ci.yml` and the durations table? | Resolved with the coordinator and plan 63's file: plan 63 merges first. It restructures `ci.yml`, refreshes `ui-test-durations.txt` once and adds nothing that names this plan's script. Plan 65's pull requests merge after it. Plan 65 adds its own steps to `ci.yml` and from then on owns the table's data lines, which it refreshes each time its changes make classes shorter. The table's format and `ui-test-durations.sh` don't change. |
| How do plans 65 and 66 avoid editing the same test classes? | Resolved in planning: plan 65 leaves the structure of `RecipeImportTests`, `RecipeTests`, `MealRecipeTests` and `RecipeSharingTests` to plan 66. It only fixes the helper loops in those files. |
| What if the measured result misses the target? | Resolved in planning: the budget file records the measured numbers, the pull request says by how much, and no coverage is removed to close the gap. |

## Executive Summary

The UI gate tests are the slowest part of every Apple CI job: 33.8 minutes of test time on macOS and 53.7 on iPhone in the last green nightly. Nothing reports where that time goes, so it grows with every feature. The work order assumed the cost was app launches. The logs say otherwise: launches are 14.5% of gate time on macOS and 29.4% on iPhone, and the slowest classes are already long flows. With no launch cost at all, the gate would still take 28.9 and 38.0 minutes.

This plan does two things, in test code and scripts only. First, it adds a budget: a script and a per-class budget file that put a table of gate seconds and launches, against the budget, in every Apple job's summary, with a warning when a class is over. It never fails a run. Second, it cuts the time that can be cut without losing coverage: it fixes twelve helper loops that keep reading the screen after they have finished, merges gate tests that share launch settings into flows, moves four screenshot-only gate tests to evidence, and deletes a UI assertion only where a named package test already holds the same rule. A before/after inventory of assertions, element identifiers and screenshot names shows nothing was lost. It also keeps the durations table current as classes get shorter, because the iPhone shards and plan 63's time cap read it.

The user's target is about 25 minutes on macOS and 40 on iPhone. That comes from a model, not a measurement, and the model is at its edge on iPhone (see Background). This plan does not by itself make pull requests fast: plan 63 decides which tests a pull request runs. Plan 65 makes each class it picks shorter and keeps the numbers plan 63's cap reads honest.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Nothing reports UI test time per class. The only record, `ui-test-durations.txt`, is refreshed by hand. | Every Apple job's summary has a table of gate seconds and launches per class against a budget file, and a warning for each class over it. | Growth is seen in the pull request that causes it. |
| No budget. The gate is 33.8 minutes on macOS and 53.7 on iPhone (both shards added). | A budget file set from measured results, aiming at about 25 and 40 minutes. Report only. | The user's chosen target, without turning timing noise into red runs. |
| Twelve helper loops written as "repeat while not done" keep evaluating "done" after it is true: up to 335 s of the macOS gate and 357 s of the iPhone gate. | Each loop stops as soon as it is done. | The largest saving found, with no coverage change. |
| 94 gate launches on macOS and 85 on iPhone. Several tests in a class launch with identical settings. | Gate tests that share launch settings in a class are one flow with labelled stages, where the rules in "Merge launches" allow it. | Each launch costs 3.1 s on macOS and 11.1 s on iPhone, plus the navigation every test repeats. |
| Four gate tests exist only to take dark-mode screenshots (74 s on macOS, 146 s on iPhone). | They are evidence tests named `testEvidence…`. Any assertion only they made is in a gate test first. | CLAUDE.md's rule: a test that only takes screenshots is an evidence test. |
| Some UI assertions repeat a rule a package test already checks. | Such an assertion is deleted only with a ledger row naming the package test, and the screen keeps one assertion that it shows the rule's result. | Coverage moves down a layer only where it already exists there. |
| `ui-test-durations.txt` lacks six classes and lists `RecipeImportTests` at 770 s (299 s measured). Plan 63 refreshes it once, before this plan's changes. | It is refreshed again after the helper-loop fix and at the end, so it always shows the classes' current times. | The iPhone shard split and plan 63's time cap read it. Numbers that are too high make the cap defer classes it has room for. |
| Nothing shows whether a test rewrite dropped a check. | A before/after inventory from the sources and from full-run logs, compared by script. | Merging tests is where coverage is lost by accident. |

### Background

**Where the figures come from.** The logs of the green nightly run 48470897066 (commit `d48bdfa`): the sum of each test case's duration, and XCTest's activity lines inside each test. They are CI runner seconds. The planning scripts and the per-class table are in `/home/andrew/.claude/jobs/b1eca188/tmp/plan65/` on the planning VM, which may not exist when this plan runs. The plan doesn't depend on them: its first stage measures again.

| Platform | Gate tests run | Gate time | Launches | Launch time | Evidence time |
| --- | --- | --- | --- | --- | --- |
| macOS | 89 (3 skipped) | 2,029 s (33.8 min) | 94 | 295 s (14.5%) | 572 s |
| iPhone, both shards | 79 (8 skipped) | 3,224 s (53.7 min) | 85 | 947 s (29.4%) | 1,071 s |
| iPad (nightly only) | 43 | 2,052 s | not measured | not measured | 668 s |

- At `697d10e` there are 144 UI tests in 27 classes: 106 gate and 38 evidence. `WelcomeTests` is newer than that nightly and unmeasured.
- A launch takes 3.1 s on macOS and 10.3 to 11.0 s on iPhone (median). On iPhone, 6.4 to 6.8 s of it is XCTest setting up its automation session, which the app can't shorten.
- The rest of iPhone time is mostly waiting for the app to settle after each tap (27 to 33%) and finding elements. On macOS it is finding elements (29%) and sending events (26%).
- The slow classes are already flows. `RecipeTests` and `RecipeImportTests` have three gate tests each, averaging 91 and 100 s on iPhone. The suite makes 512 assertion calls in 144 tests.
- The 40-second macOS element timeout costs nothing in a passing run: `waitToExist` returns at once when the element is there (`UITestSupport.swift` line 463).

**The helper loops.** Twelve loops have the form "for up to N tries, where not done, scroll or retry". In Swift, that form keeps evaluating "done" for every remaining try after it turns true. Each evaluation reads element frames, so one press on the Mac can cost two to three seconds of reads with nothing happening. The two shared ones are `reveal` (every macOS press inside a sheet) and `scroll(to:in:)` in `UITestSupport.swift` (lines 112 and 240). The others are in `DeveloperSettingsUITests`, `BarcodeTests`, `RecipeImportTests`, `RecipeTests` (three), `TrendsTests`, `ReminderTests`, `WeightGoalTests` and `MealRecipeTests`. Runs of 15 or more consecutive element reads with no event between them add up to 335 s of the macOS gate (16.5%) and 357 s of the iPhone gate (11.1%). Some of those runs are honest waits, so the saving is less than that.

**The estimate is a model.** The user chose the target from an estimate of 22 to 25 minutes on macOS and 38 to 42 on iPhone. The sibling plans' constraints arrived afterwards (plan 66's four recipe classes, the iPad list's methods, plan 63's core tier and quarantine list all keep their structure). With them the model gives 23.9 to 26.3 minutes on macOS and 40.2 to 42.9 on iPhone, with about 66 to 68 launches on macOS and 63 to 65 on iPhone. Its inputs are the measured launch cost, a guessed 5 s of repeated navigation per merged launch, and half to 70% of the read-loop time. So macOS should land near its target and iPhone may land a few minutes over. Runner speed also varies by up to about two times between runs.

**What can't share a launch.** The app reads 37 launch-argument constants in 15 files at launch: seeds, stubs, the barcode region, the reminder permission, files to open. `ReminderTests`, `TodayTests.testSummaryStates`, `BackupUITests`' opened files, `WeightGoalTests`' seed variants and the camera states each need their own launch. Sharing those would take an in-app reset hook, which the user did not choose.

**A stated constraint.** `RecipeImportTests`' three gate tests take about 100 s each on iPhone in CI. Merged, they would pass the 5-minute execution allowance that `testImportFromALinkResolveAndSave` has already hit twice. They are not merged.

**Sibling plans.**

- Plan 63 (pull request CI, `.ai/strikethroo/plans/63--shorter-pr-ci/`) restructures `ci.yml`: two Apple jobs on a ready pull request, a core set (`SmokeTests`, `LoggingFlowTests`, `AddFoodTests`, `TodayTests`), mapped classes under a cap of 450 durations-table seconds, the full gate on `main` every 4 hours and nightly, and the iPad job only with the `ui-evidence` label. A change to `UITestSupport.swift` still runs every gate test. A test that fails on unchanged `main` goes on a quarantine list: it is skipped in the gate Test step and run in a separate step that can't fail the job. Plan 63 merges first and says this plan depends on it.
- Plan 64 (Mac VM lanes) owns `scripts/mac-vm/`. This plan doesn't touch it.
- Plan 66 (an `@Observable` pilot) will convert the recipe import sheet, and perhaps the recipe editor, and slim the UI tests for those screens.

## Architectural Approach

```mermaid
flowchart TD
    A[Baseline: a full run's logs and the source inventory] --> C[Fix the helper loops]
    C --> B[Refresh ui-test-durations.txt]
    C --> D[Merge launches, move four tests to evidence, delete duplicated assertions]
    D --> E[After: a full run's logs and the source inventory]
    A --> F[Inventory comparison]
    E --> F
    E --> G[Budget file set from measured results]
    G --> H[Budget script reads each job's test log]
    H --> I[Table and warnings in the job summary, never a failure]
    E --> J[Refresh ui-test-durations.txt again]
```

### Baseline and inventory

**Objective**: Fix what "before" means, so every later claim about time and coverage compares against something recorded.

The baseline is the newest full run on `main` when work starts (a nightly, or a manual run) in which every gate test in the Test step passed. It includes `WelcomeTests`. From its four Apple job logs the plan records gate seconds, evidence seconds and launches per class and platform, and the time spent in long read runs.

The inventory has two halves. The source half lists, for each class and each platform condition, every assertion (its message, or the text of the call when it has none), every element identifier the test looks up or presses, and every screenshot name. The run half lists, from the full-run logs, every screenshot name attached and every element identifier queried, per class and platform. The source half catches a check deleted from the code. The run half catches a check that is still written but no longer reached.

The comparison is by class and platform, because tests merge and names change. The rule: everything in "before" is in "after", except rows in the ledger (see "Delete assertions a package test already holds"). Something that was checked on the Mac must still be checked on the Mac.

The inventory script, its two outputs, the ledger and the small script that measures launches and long read runs from a log live in this plan's folder and are archived with it. They are a one-time proof for this plan, not a CI check.

### Keep the durations table current

**Objective**: Give the iPhone shard split and plan 63's time cap the classes' real times as this plan shortens them.

Plan 63 refreshes `.github/scripts/ui-test-durations.txt` once, before it sets its cap: that adds the six missing classes and corrects `RecipeImportTests`. If that refresh hasn't landed when this plan starts, this plan does it first, on its own.

After that the table is this plan's to keep. Plan 63's cap admits mapped classes until 450 table seconds are used, so a table that overstates makes the cap defer classes it has room for. The helper-loop fix shortens nearly every class, so the table is refreshed as soon as that fix has merged, without waiting for the rest, and once more at the end. A refresh replaces the data lines with the output of `ui-test-durations.sh` over a full run's iPhone logs and updates the header's run numbers. The file's format and `ui-test-durations.sh` don't change. Under plan 63 a change to the table alone runs `SmokeTests` only, so a refresh is cheap.

### Fix the helper loops

**Objective**: Remove the time helpers spend reading the screen after they have finished.

Each of the twelve loops stops at the first try on which it is done. Nothing else about them changes: the same number of tries, the same scroll steps, the same final wait for the element to settle. Afterwards no loop in `HealthTrackerUITests/` has the "for … where" form.

This lands on its own, before any test is merged, so a problem it causes is not confused with a merge. The extra reads have been acting as an accidental pause after each scroll or click, and a test may have come to rely on it. Where a test fails once the pause is gone, the fix is a wait for the state the test needs (the helpers in `UITestSupport.swift` already wait on element state), never a fixed sleep and never putting the loop back.

`UITestSupport.swift` forces every gate test, so this change is checked by full runs on the Mac VMs and in CI.

### Merge launches

**Objective**: Launch the app once for gate tests that need the same starting state.

Gate tests in one class merge into one flow when all of these hold:

- They launch with the same arguments and environment.
- They run on the same platforms, or the platform-only part can sit inside the flow under its existing platform condition.
- Each stage can start from what the stage before leaves: it closes its sheets, returns to a known section, and the data it adds doesn't weaken a later check (a count, a total, an empty state).
- Every screenshot is taken in the same app state as before. A stage that adds visible data comes after the screenshots that would show it. If that can't be arranged, the tests stay apart.
- The parts' baseline times on CI's iPhone add up to 180 s or less. The allowance is 5 minutes and a slow runner takes about twice as long. No test's `executionTimeAllowance` is raised to make a merge fit.

Each former test becomes a labelled stage (an XCTest activity) named after it, so the log and the result bundle say which stage failed. `continueAfterFailure` stays off, so a failure stops the flow there. The flow keeps the name of one of the tests it replaces. Screenshot names and their numbered order don't change.

Left as they are:

- Every class name. No class is renamed, split, merged with another or emptied. `gate_map`, the iPad list, the durations table and plan 63's core tier name classes.
- The methods the iPad list names: `BackupUITests/testExportRestoreAndRestorePreviousData`, `TodayTests/testSummaryStates` and `TodayTests/testSetGoalFromTheGoalRow`. They are not renamed, merged or extended. Extending one would also lengthen the iPad job.
- Any test on plan 63's quarantine list when its class is edited: the list names tests, and folding another test into a quarantined one would take it out of the gate. The same goes for the three tests the investigation found failing repeatedly, listed or not: `QuickLoggingTests.testAmountFieldTypesOverThePrefilledNumber`, `ReferenceFoodsTests.testSearchAddLogAndCredits` and `RecipeImportTests.testImportFromALinkResolveAndSave`. A flaky test inside a longer flow costs more on every retry.
- `SmokeTests`.
- The structure of `RecipeImportTests`, `RecipeTests`, `MealRecipeTests` and `RecipeSharingTests` (plan 66's).
- Evidence tests, apart from the four that join them below.

By the baseline, the classes with the most to gain are `BarcodeTests` (18 launches on macOS, 16 on iPhone; seven of its tests launch with exactly the same stub arguments), `ScanFlowTests` (14 and 6), `DuplicateFoodTests` (one seed for four tests), `ScrollingTests` (the same launch twice), `DeveloperSettingsUITests`, the inspector classes, and the Mac-only menu tests that launch with the same settings as their class's main flow. `TodayTests` is in the core tier, so its two Add Food tests, which share a launch, are worth merging although its iPad-listed methods stay as they are.

### Move four screenshot tests to evidence

**Objective**: Stop running screenshot-only tests in the gate.

`EmptyMealsTests.testDarkModeScreenshots`, `QuickLoggingTests.testDarkModeScreenshots`, `ReferenceFoodsTests.testDarkModeScreenshots` and `DeveloperSettingsUITests.testSampleDataScreensInDarkMode` are renamed to start with `testEvidence`. Some make an assertion on the way to their screenshots. An assertion that no gate test in the class already makes is added to one first (for example, that cancelling the sample-data confirmation takes no safety copy). If an assertion can only be made in that test's own launch, the test stays a gate test and the ledger says why.

The renamed tests keep their screenshot names and their single launch. The selection script finds evidence tests by the prefix, so nothing in plan 63's files changes. They then run where evidence tests run: nightly, with the `ui-evidence` label, and when their class's file changes.

### Delete assertions a package test already holds

**Objective**: Drop UI checks that only repeat a rule already tested below the UI.

A UI assertion is deleted only when all of these hold:

- A package or app unit test that exists today asserts the same rule on the code the screen calls. The ledger names it: package, suite and test.
- That test passes when run by name.
- The screen keeps at least one assertion showing that it displays the rule's result, so the wiring is still checked.

A whole test is deleted only when every assertion in it qualifies and its screenshots are taken elsewhere. No package test is added or changed, and no app code moves: where a rule has no package test, the UI assertion stays, and the ledger lists it as a candidate for plan 66's follow-up.

The ledger is a table in this plan's folder: the UI assertion (class, test, message), the package test that holds the rule, and the UI assertion that still proves the wiring. The clearest candidates from planning are `BarcodeTests.testCanadianRegionPrefersOpenFoodFacts` (HealthCore's `aLookupSearchesTheRegionsOwnFileFirst`; the US test keeps the wiring) and two of the three seeded states in `TodayTests.testSummaryStates` (HealthCore's `remainingOrOverTheGoal`), each of which is its own launch. Each is decided against the three conditions when the work is done, not here. This stage is expected to save one to two minutes a platform at most.

### Budget script, budget file and CI step

**Objective**: Put gate time and launches per class, against a budget, where every pull request shows them.

**The script**, `.github/scripts/ui-test-budget.sh`, takes a platform (macOS, iPhone or iPad) and one or more test logs, the files the Test steps already write (`build/macos-test.log`, `build/<platform>-test.log`). It gets seconds per class from `ui-test-durations.sh`, so its numbers always agree with the durations table, and counts launches from XCTest's launch activity lines inside gate tests. It prints a table: class, gate seconds, budget, launches, launch budget, evidence seconds, and a total row for the classes that ran against the sum of their budgets. For each class over either budget, and for the total, it prints a GitHub warning annotation.

It is report only. Whatever the log holds, it exits successfully: over budget, a class with no budget line (shown as "no budget"), an empty or cut-off log (it says no tests were found). Only wrong arguments are an error. For iPad it prints the table with no budgets.

**The budget file**, `.github/scripts/ui-test-budget.txt`, has one line per class: gate seconds and launches for macOS, then for iPhone, with a marker where a class doesn't run on a platform. A platform's budget is the sum of its classes' lines. Every class runs in exactly one shard, so each job compares the classes it ran with their own lines, and nothing has to be passed between jobs. The same holds for a narrow pull request run.

**Setting the numbers.** After the test changes, at least two full CI runs are measured. A class's seconds budget is its slowest measured time plus 15%, rounded up to 5 s. Its launch budget is its measured launch count exactly, which doesn't vary with runner speed. So a new test that adds a launch shows as a warning in its own pull request. The file's header records the runs and the rule, as the durations table's does.

**The self-test**, `.github/scripts/test-ui-test-budget.sh`, runs on Linux against small committed log excerpts: under budget, over budget, a class with no budget line, a retried test, an empty log. It checks the table, the warnings and the exit status.

**The CI steps.** After plan 63 has merged, this plan adds to `ci.yml`:

- One step after each Apple Test step, with `if: !cancelled()`, that runs the script on that job's test log and appends its output to the job summary. It reads the gate Test step's log, not the log of plan 63's separate step for quarantined tests.
- One step in the `changes` job, beside the selection script's self-test, that runs the budget self-test.

Plan 63's file expects both the dependency and the first step, and leaves the Test steps' log paths as they are. The change is linted with `actionlint`.

A quarantined test doesn't run in the gate Test step, so its class's measured time and budget leave it out. The pull request that takes a test off the quarantine list raises that class's budget line.

The script reads any `xcodebuild` test log, so it also works on a Mac VM run's log by hand. Wiring it into the VM scripts is not part of this plan, and the budget numbers are CI's: session logs suggest the VMs run iPhone tests roughly twice as fast.

### Final measurement

**Objective**: Replace the model with measured numbers and say plainly whether the target was met.

A manual full run on the branch (everything, including evidence and iPad) gives the "after" logs. From them the plan records gate seconds and launches per platform next to the baseline, sets the budget file, refreshes the durations table, and runs the inventory comparison. The pull request reports the measured totals against 25 and 40 minutes. If a platform is over, it says by how much and which classes hold the time. Nothing more is cut to reach the number.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **A test relied on the loops' accidental pause**: with the extra reads gone, a press can land while a view is still moving, which shows up as a new flaky test.
    - **Mitigation**: The loop fix lands alone, checked by full runs on both platforms more than once before it merges. A failing test gets a wait on the state it needs. Any test retried in those runs is looked into before merging, not written off.
- **State from one stage breaks a later one**: a merged flow carries data, an open sheet or a selection forward.
    - **Mitigation**: The merge rules (each stage returns to a known screen, data mustn't weaken later checks) and the run half of the inventory, which shows every identifier and screenshot is still reached.
- **A merged flow passes the execution allowance on a slow runner**.
    - **Mitigation**: The 180-second cap on the parts' baseline iPhone time, and no merge in `RecipeImportTests`.
- **A flaky stage now costs more**: CI retries a failed test once, and a longer test means a longer retry and more checks hidden behind the first failure.
    - **Mitigation**: Stage labels show where it failed. The 180-second cap bounds the retry. Quarantined tests are never merged.
- **The budget script misreads the log after an Xcode update**: it parses `xcodebuild`'s text, as `ui-test-durations.sh` does.
    - **Mitigation**: It is report only and says "no tests found" instead of showing a wrong table, and the self-test's excerpts are refreshed from a real log when the format changes.
</details>

<details>
<summary>Implementation Risks</summary>

- **The iPhone target may be missed**: the model's range with the sibling plans' constraints is 40.2 to 42.9 minutes.
    - **Mitigation**: The plan says so here, reports measured numbers, and sets the budget from them. Plan 66 slimming the four recipe classes (743 s of the iPhone gate today) is what would take it lower.
- **UI test code can't be built on the Linux VM**: every change here is only proven on a Mac VM or in CI.
    - **Mitigation**: Draft pull requests, the Mac VMs' `ios` and `macos` presets for iteration, and CI before merging. The scripts, their self-test and the inventory run on Linux.
- **Each change to `UITestSupport.swift` runs every gate test, also under plan 63**: a full pull request run was a median 145 runner-minutes, on a limit of five macOS jobs at once.
    - **Mitigation**: Few pull requests, pushes batched, drafts until VM-tested. The work lands as a short series (helper loops; test changes; budget and docs; table refreshes on their own) so each full run checks one kind of change.
- **A pull request that changes only test classes no longer runs everything under plan 63**: it runs those classes, the core set and what fits the cap.
    - **Mitigation**: That is enough for a merge inside one class. The final measurement and the inventory's run half use manual full runs, which still run everything.
- **Collisions with plans 63 and 66**: both edit files this plan reads or touches.
    - **Mitigation**: The rules in Integration Strategy: class names and listed methods kept, `ci.yml` edited only after plan 63 merges, four recipe classes left to plan 66.
</details>

<details>
<summary>Quality Risks</summary>

- **The inventory misses a weakened check**: an assertion can keep its message and check less, and a flow can skip a stage.
    - **Mitigation**: The run half is taken from what a full run really queried and attached. Review reads each merged class's diff with its inventory rows beside it.
- **A deleted assertion's package test doesn't really cover it**: similar names, different rule.
    - **Mitigation**: The three conditions, the ledger naming the exact test, and the rule that the screen keeps one wiring assertion.
- **A renamed test's only assertion is lost from the gate**.
    - **Mitigation**: Unique assertions move to a gate test first, and the inventory treats gate and evidence separately for those four tests.
</details>

## Success Criteria

### Primary Success Criteria

1. Every macOS, iPhone and iPad job that runs UI tests shows the budget table in its summary. A class over its seconds or launch budget produces a warning. No run fails because of the budget.
2. On a full CI run after the changes, the gate tests' total is reported against the targets of 1,500 s on macOS and 2,400 s on iPhone (both shards added), beside the baseline. Meeting the targets is the aim. A miss is reported with its size and is not closed by removing coverage.
3. No class launches the app more often in its gate tests than at the baseline, and the launch total is lower on both platforms.
4. The inventory comparison passes: every assertion, element identifier and screenshot name from before is present after, by class and platform, except ledger rows. Every ledger row names an existing, passing package test and a remaining wiring assertion.
5. Nothing under `HealthTracker/` or `Packages/` changes.
6. `ui-test-durations.txt` lists every UI test class, and `ui-test-selection.sh --check` and `test-ui-test-selection.sh` pass.
7. Two full CI runs in a row pass on the final branch, and any test that needed a retry in them is explained in the pull request.
8. UI evidence: none, because nothing visible in the app changes. The existing screenshots are shown to be unchanged: the `ui-media` artifact of the final full run has the same file names per platform as the baseline run's, and for every class whose tests were merged or renamed the pull request states that each before and after pair was compared and lists any difference.

## Self Validation

App and UI test code can't be built on the Linux VM, so steps 4 to 8 use CI (and a Mac VM where one is free). Exit status 75 from `run.sh` means no VM ran: use CI.

1. On Linux, run `.github/scripts/test-ui-test-budget.sh` and confirm it passes. Then run `ui-test-budget.sh` on the baseline macOS log with the committed budget file and confirm it prints one row per class and exits successfully. Run it again with a copy of the budget file whose `BarcodeTests` line is lowered, and confirm a warning line names `BarcodeTests` and the exit status is still success.
2. On Linux, run `.github/scripts/ui-test-selection.sh --check` and `.github/scripts/test-ui-test-selection.sh`, and confirm both pass. Confirm that every class in `HealthTrackerUITests/` has a line in `ui-test-durations.txt` and in `ui-test-budget.txt`.
3. On Linux, search `HealthTrackerUITests/` for loops of the "for … where" form and confirm there are none. Run `git diff --stat` against `main` for `HealthTracker/` and `Packages/` and confirm it is empty. Run `swift test` in `Packages/HealthCore`. Run `actionlint` on `ci.yml` if it changed.
4. Start a manual full run on the branch (`gh workflow run ci.yml --ref <branch>`), wait for it, and download the Apple jobs' logs with `gh api`. Confirm in each job's log that the budget step printed its table.
5. Run the budget script over the downloaded logs and record gate seconds and launches per platform beside the baseline. Confirm launches fell on both platforms, and compare the totals with 1,500 s and 2,400 s.
6. Run the inventory script on the final sources and on the final run's logs, then the comparison against the "before" outputs. Confirm it reports nothing missing outside the ledger. For each ledger row, find the named test in its package and run it by name (HealthCore on Linux; the other packages through the Mac VM `packages` preset or CI's log) and confirm it passed.
7. Measure the long read runs in the final macOS and iPhone logs the way the baseline was measured, and confirm the time in them fell.
8. Download the `ui-media` artifacts of the baseline run and the final run. Confirm the file-name lists match per platform. Open each before and after pair for the classes whose tests were merged or renamed, and note any difference in the pull request.
9. Start a second full run on the same commit and confirm it passes. List any test either run retried (CI prints a warning for each).

## Documentation

Does this plan need to update the documentation or CLAUDE.md? Yes, both.

- **README.md**: a new "UI test time budget" subsection under CI: what the table shows, that it is report only, how a class's budget is set (slowest of the measured full runs plus 15%; launches exact), and how to refresh the budget file and the durations table from a full run's logs. "UI test selection" needs no change for the four tests that became evidence tests: its prefix rule already covers them. Plan 63 edits the neighbouring subsections, so whichever plan lands second rebases.
- **CLAUDE.md**, in the UI tests bullet: a new gate check goes into the existing flow with the same launch settings instead of a new test with its own launch; a merged flow labels its stages and its parts stay within the time cap; helper loops stop when they are done (never the "for … where" form); `ui-test-budget.txt` gets a line for a new class, and a launch-budget warning is answered by extending a flow or raising the line on purpose.
- **Comments**: the headers of `ui-test-durations.txt` and `ui-test-budget.txt` record the runs they came from.
- `docs/mac-vm.md` is plan 64's and doesn't change.

## Resource Requirements

### Development Skills

- XCUITest on macOS and the iOS Simulator: how launches, idle waits and element queries cost time, and how this suite's helpers work.
- Shell with `sed` and `awk`, in the style of the existing CI scripts, portable between Linux and macOS.
- GitHub Actions: job summaries, warning annotations, step conditions.
- Enough knowledge of HealthCore's and HealthStore's tests to judge whether a package test holds the same rule as a UI assertion.

### Technical Infrastructure

- GitHub Actions on the `xcode-27` image for full runs, started by hand on the branch.
- The Mac VMs (`scripts/mac-vm/run.sh ios`, `macos`, `packages`) for iteration, when one is free.
- The `gh` CLI to download job logs and artifacts.
- `actionlint`.
- No new dependency.

## Integration Strategy

**With plan 63.** Plan 63 merges first, and every pull request of this plan merges after it. Plan 65 doesn't edit `ui-test-selection.sh` or the quarantine list. It keeps every class name, the iPad list's method names and the quarantined tests, so `gate_map`, the iPad list, the core set and the quarantine list stay valid. It edits `ci.yml` only to add the two steps described above. It owns the data lines of `ui-test-durations.txt` from the moment plan 63 has merged, and refreshes them early (straight after the helper-loop fix) because plan 63's cap reads them. Under plan 63 the iPad job runs on a pull request only with the `ui-evidence` label, so this plan's test-changing pull requests carry that label, or use a manual run, to get the iPad job and every evidence test.

**With plan 66.** One rule: the structure of `RecipeImportTests`, `RecipeTests`, `MealRecipeTests` and `RecipeSharingTests` belongs to plan 66. Plan 65 changes only the helper loops in those files (five small edits) and includes the classes in its inventory and budget file. If plan 66 lands first, plan 65 fixes whatever loops remain and takes those classes' budgets from the final measurement. If it lands second, it rebases over the loop fix and refreshes those classes' budget and durations lines.

**With plan 64.** None needed. The VM presets pick up test changes as they are.

**Commits and pull requests.** Conventional commits (`test(ui): …`, `ci: …`), draft pull requests until VM-tested, CI green before merging. Each pull request's body gives the measured before and after for what it changed and says "None" under Screenshots, with the screenshot comparison where tests were merged.

## Notes

- This plan doesn't make pull requests fast by itself. Plan 63 decides what a pull request runs. This plan shortens the classes it picks, most of all those in the core tier, and makes growth visible.
- The remaining time is in the steps themselves: about 30% of iPhone test time is waiting for the app to settle after each action. The user did not choose the animations-off trial. It is the next lever if the measured result is not enough, and it needs an app change.
- An in-app reset hook was also not chosen. Its ceiling is the launch time itself (295 s on macOS, 947 s on iPhone) for a large change to the app's start-up.
- iPad has no budget. It runs the same test code, so it gets faster with the rest, and its table is printed for information.
- The budget is CI's. On the Mac VMs iPhone tests run roughly twice as fast (from session logs, not re-measured), so the numbers don't transfer.

## Task Dependency Diagram

```mermaid
graph TD
    001[Task 001: Baseline and inventory] --> 004[Task 004: Screenshot tests to evidence]
    002[Task 002: Fix helper loops] --> 004
    001 --> 005[Task 005: Merge BarcodeTests launches]
    002 --> 005
    001 --> 006[Task 006: Merge ScanFlow and DuplicateFood launches]
    002 --> 006
    004 --> 007[Task 007: Merge remaining launches]
    001 --> 007
    002 --> 007
    003[Task 003: Budget script and CI steps] --> 009[Task 009: Docs]
    003 --> 008[Task 008: Final measurement]
    005 --> 008
    006 --> 008
    007 --> 008
```

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### ✅ Phase 1: Baseline, loop fix and budget tooling
**Parallel Tasks:**
- ✔️ Task 001: Baseline measurement and coverage inventory
- ✔️ Task 002: Fix the helper loops
- ✔️ Task 003: Budget script, self-test, budget file and CI steps

### ✅ Phase 2: Evidence moves, merges and docs
**Parallel Tasks:**
- ✔️ Task 004: Move four screenshot-only gate tests to evidence (depends on: 001, 002)
- ✔️ Task 005: Merge launches in BarcodeTests (depends on: 001, 002)
- ✔️ Task 006: Merge launches in ScanFlowTests and DuplicateFoodTests (depends on: 001, 002)
- ✔️ Task 009: README and CLAUDE.md (depends on: 003)

### ✅ Phase 3: Remaining merges
**Parallel Tasks:**
- ✔️ Task 007: Merge launches in the remaining classes (depends on: 001, 002, 004)

### ✅ Phase 4: Final measurement
**Parallel Tasks:**
- ✔️ Task 008: Final measurement, budget file, durations table, inventory comparison (depends on: 001–007)

### Post-phase Actions

### Execution Summary
- Total Phases: 4
- Total Tasks: 9
- Status: completed 2026-12-11; plan archived.
- Pull request: #292 (split out first: #293, macOS full-run timeout).
- Code review gate (verbatim result):

```json
{"kind": "skipped", "reason": "no-reviewer-candidate", "detail": "No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I couldn't create `strikethroo-readiness.txt`. Claude Code stopped the command because it writes a file in the workspace, and that needs your approval before it can run. Nothing was written.\n\nThis is the command:\n\n```bash\nprintf 'strikethroo-readiness:a92cf4b2-6fb9-45c6-aab3-bd5a3252a99f\\n' > strikethroo-readiness.txt\n```\n\nTo go ahead, approve the write when Claude Code prompts for it, or allow shell writes in this workspace through the permission settings. Then tell me to retry. I'll rerun it and check the file's bytes to confirm it holds exactly that content with one trailing newline. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.", "action": "continue", "codeReview": "Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I couldn't create `strikethroo-readiness.txt`. Claude Code stopped the command because it writes a file in the workspace, and that needs your approval before it can run. Nothing was written. This is the command: ```bash printf 'strikethroo-readiness:a92cf4b2-6fb9-45c6-aab3-bd5a3252a99f\\n' > strikethroo-readiness.txt ``` To go ahead, approve the write when Claude Code prompts for it, or allow shell writes in this workspace through the permission settings. Then tell me to retry. I'll rerun it and check the file's bytes to confirm it holds exactly that content with one trailing newline. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}
```

- codeReview: Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I couldn't create `strikethroo-readiness.txt`. Claude Code stopped the command because it writes a file in the workspace, and that needs your approval before it can run. Nothing was written. This is the command: ```bash printf 'strikethroo-readiness:a92cf4b2-6fb9-45c6-aab3-bd5a3252a99f\n' > strikethroo-readiness.txt ``` To go ahead, approve the write when Claude Code prompts for it, or allow shell writes in this workspace through the permission settings. Then tell me to retry. I'll rerun it and check the file's bytes to confirm it holds exactly that content with one trailing newline. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.
- Instead, a separate subagent reviewed the cumulative diff. Acted on: QuickLoggingTests' Log Again check moved after screenshots 05 and 06 so they keep their state; the total row warns on launches too; budgets have a 5 s minimum. Not acted on (noted only): the ScanFlowTests camera stage runs after a same-name save; EmptyMealsTests leaves the inspector open before ⌘Z.
- Measurements: see `results.md`. Two full runs (48793691958, 48819503103): gate seconds macOS 2,331 to 2,010/2,260, iPhone 3,523 to 3,316/3,492, iPad 2,018 to 1,653 (run 1 only); launches macOS 105 to 88-90, iPhone 92 to 81-83. Runner variance between the runs is about as large as the saving.
- Added during execution: the quarantined-tests step is skipped after a WindowServer/GPU hang (#78), confirmed once on CI.
