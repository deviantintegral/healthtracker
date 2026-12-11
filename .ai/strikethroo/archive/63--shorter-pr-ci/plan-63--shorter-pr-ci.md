---
id: 63
summary: "Shorter pull request CI: a core test set and a time cap replace run-everything on pull requests, the full gate suite runs on main every 4 hours and nightly, flaky tests are quarantined, and docs-only commits, needless merges of main and unrunnable local checks stop costing runs"
created: 2026-12-10
---

# Plan: Shorter Pull Request CI

## Original Work Order

> Shrink pull request CI to about 10-15 minutes and stop avoidable runs. (1) A ready PR runs build + warnings check, package tests, app unit tests, SmokeTests and only the gate classes its changed files map to, in one or two Apple jobs instead of three or four; replace the 'every gate test when a changed path is shared or unmapped' fallback with a small core tier; run the full gate suite on main in batches and nightly, reporting to the existing 'Full CI run failed' issue; record the accepted trade-off that a cross-screen regression can reach main and be caught by the batch run. (2) Quarantine flaky gate tests so they run but don't block, starting with the three repeat offenders, and add a CLAUDE.md rule that a failure may be called a flake and merged past only when the same test fails on main without the change. (5) Skip the Apple jobs for docs/plan-only commits pushed to an already-tested ready PR; a CLAUDE.md rule not to merge main into a ready PR unless it conflicts; make the UI test map self-test runnable locally before pushing; a rule that a coordinating agent sets a wake-up timer for every delegated stream.

Boundaries given with the work order: plan 64 owns `scripts/mac-vm/*`, plan 65 owns the gate suite's time budget and rewriting UI tests, and plan 66 is an `@Observable` pilot in app code.

## Plan Clarifications

Rows marked **User** were answered by the user on 2026-12-10, through the coordinating agent. Rows marked **Planner** were settled while writing the plan, from the code and the measurements, and the user has not seen them. They are listed so they can be challenged.

| Question | Answer |
| --- | --- |
| **User.** A PR that touches the Log or Foods screens selects 13 to 18 test classes, about 45 minutes of iPhone tests, even with a core set in place of run-everything (13 of the last 31 code PRs). How are those handled? | **A time cap.** The PR runs its changed test classes, the core set, then mapped classes up to about 10 minutes of tests. The rest wait for the full run on `main`. The user accepted that more regressions can reach `main`. |
| **User.** How often does the full gate suite run on `main`? | **Every 4 hours when `main` has changed, plus the nightly run.** |
| **User.** When does the iPad screenshot job run on a PR? | **Only with the `ui-evidence` label**, and nightly. A changed iPad-list class no longer starts it. |
| **User.** Where do quarantined tests run? | **Non-blocking in the 4-hourly and nightly runs on `main`, and on PRs that change that test's own file.** Not on every PR. |
| **User.** Do changes to `Packages/HealthStore/` still run every gate test? (This reverses the plan 43 answer of 2026-12-06.) | **No: core set plus package tests.** A HealthStore PR runs HealthStore's package tests (as every run does), the core UI set, and the classes its other files map to, under the time cap. The user did not choose "full only for schema changes". |
| **User.** Which tests go on the quarantine list first? | **Only a test that fails on unchanged `main`.** The three tests the work order names are not added by name. |
| **User.** Scope check. | Approved: ready PRs run two Apple jobs (macOS and one unsharded iPhone). The honest estimate is about 12 minutes for the macOS job and 16 to 20 for the iPhone job, plus any queue. This replaces the work order's "10-15 minutes", which the plan does not promise. The core set is `SmokeTests`, `LoggingFlowTests`, `AddFoodTests` and `TodayTests`. Also approved: skipping the Apple jobs for docs-only commits after a green run, a wrapper script for the map check, and the CLAUDE.md rules (flake claims, not merging `main` into ready PRs, wake-up timers for delegated agents, pushing the plan-archive commit with the last code push). The user did not choose to keep iPhone shards on PRs. |
| **User.** Backwards compatibility? | The required check names stay as they are. The `ui-evidence` label keeps meaning "everything" and now also gates the iPad job on PRs. No other compatibility work. |
| **Planner.** Does a change to `HealthTrackerUITests/UITestSupport.swift` drop to the core set too? | **No. It keeps running every gate test, as today.** Plan 65's research asked that the core set not narrow it, and the user was not asked, so the plan keeps today's behaviour as the conservative default. It is the one path that still runs everything on a PR. |
| **Planner.** In what order does the cap fill with mapped classes? | **Map order.** Each map line lists its classes most relevant first (a folder's own classes lead), and the fill takes them in that order. A class that doesn't fit the remaining budget is deferred and the fill goes on to later, smaller ones. "Shortest first" was rejected: it would fill a Log change's budget with small inspector classes before the logging tests. |
| **Planner.** What is the cap, exactly? | One constant in the selection script, in durations-table seconds, starting at 450. A Test step takes 1.2 to 1.5 times its table seconds (measured below), so 450 is about 9 to 11 minutes. Changed classes and the core set always run, even when they alone exceed it. |
| **Planner.** Which runs still use two iPhone shards? | Only runs that execute every gate test: the 4-hourly and nightly runs, a PR with the `ui-evidence` label, and a PR that changes `UITestSupport.swift`. One runner would need 50 minutes or more for those. Every other PR run has one iPhone job, whatever its estimate. |
| **Planner.** Do the map, its self-test, the durations table and the quarantine list still force a wide run when they change? | **No: `SmokeTests` only.** The `changes` job already tests them on every event. `pr-title.yml` and `release-please.yml` can't affect the app, so they join the docs-only paths. Other CI files (`ci.yml`, `.github/actions/`, the remaining scripts) run the core set. |
| **Planner.** What does "when `main` has changed" compare? | The head of `main` with the commit of the newest completed scheduled run (4-hourly or nightly), whatever its result. Same commit: the run skips its test jobs. If the comparison can't be made, it runs. |
| **Planner.** Do pushes to `main` change? | No. They keep PR #286's behaviour (the gate classes the changed files reach, no evidence, no iPad), which now means the core set and the cap too. |
| **Planner.** When does a test leave the quarantine list? | When a PR removes its line and links the non-blocking runs where it passed. Its tracking issue closes with that PR. No pass count is set. |
| **Planner.** How do plans 63 and 65 avoid colliding in `ci.yml` and the durations table? | **Plan 63 merges first.** It adds no reference to plan 65's `ui-test-budget.sh`, which doesn't exist yet. Plan 65 adds its own step after each Test step, in its own PR, and depends on plan 63. Plan 63 refreshes the durations table once (below); after that plan 65 edits its data lines. |

## Executive Summary

A ready pull request takes hours to get through CI: a median of 2.2 hours from open to merge for code PRs on 2026-12-09 and 10. Most of that is queueing for GitHub's five macOS runners, and the queue is long because each PR run spends a median of 145 runner-minutes on three or four Apple jobs. The file-based test selection from plan 43 rarely narrows anything: of the last 31 merged code PRs, 26 ran every gate test, most often because they edited the test map itself.

This plan makes a normal PR run small and fixed in shape. Run-everything is replaced by a core set of four classes, mapped classes are capped at about 10 minutes of tests, the iPad job needs the `ui-evidence` label, and PR runs stop sharding, so a ready PR runs two Apple jobs. The full gate suite moves to `main`: every 4 hours when `main` has changed, and nightly, with failures reported to the existing "Full CI run failed" issue together with the commits since the last passing full run. Tests that fail on unchanged `main` go on a quarantine list: they still run in the full runs, but can't fail them.

The plan also closes four leaks: a docs-only commit pushed to an already-green PR no longer re-runs the Apple jobs, the map check gets a wrapper that agents can run locally, and CLAUDE.md gains rules for flake claims, merging `main` into ready PRs, wake-up timers for delegated agents and when to push the plan-archive commit.

**The accepted trade-off:** a PR no longer proves that every screen still works. A regression in a class the PR's run deferred or never selected can merge, and is found by the next full run on `main`, up to about 5 hours later (up to a day for evidence tests and iPad). The user accepted this for shorter PR runs. The estimate for a capped PR run is about 12 minutes for the macOS job and 16 to 20 for the iPhone job, plus queueing. It is an estimate from one measured narrow run, not a promise, and the plan measures the real figure after merge.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| A changed path that is shared or unmapped runs every gate test. 26 of the last 31 code PRs did. | Those paths run the core set (`SmokeTests`, `LoggingFlowTests`, `AddFoodTests`, `TodayTests`). Only `UITestSupport.swift` and the `ui-evidence` label still run everything. | The fallback, not the map, decides what almost every PR runs. |
| Editing the map, its self-test or the durations table forces every gate test (12 of the 31 PRs touched `.github/scripts/`). | Those files select `SmokeTests` only. | The `changes` job already tests them; adding a test class shouldn't cost a full run. |
| A Log or Foods change maps to 13 to 18 classes with no limit. | Mapped classes fill a budget of about 10 minutes, in map order. The rest are deferred to the full run and named in the log. | Without a cap, 13 of the 31 PRs would still run 30 to 45 minutes of iPhone tests. |
| `Packages/HealthStore/` runs every gate test. | It runs the core set, with HealthStore's package tests as always. | User decision, 2026-12-10. |
| A PR run has three or four Apple jobs: macOS, one or two iPhone shards, and iPad when an iPad-list class changes. | A PR run has two: macOS and one iPhone job. iPad runs only with the `ui-evidence` label. | Each job waits in the queue separately (median 39 minutes) and pays its own setup, build and boot. |
| The only full gate run is the nightly one (since PR #286). Pushes to `main` run a narrowed selection. | A full gate run every 4 hours when `main` has changed, plus the nightly run. Pushes to `main` stay narrowed. | With small PR runs, `main` is where a cross-screen regression is found. A day is too long. |
| A failed full run comments on the issue with the failed jobs. | The comment also says which kind of run it was and links the commits since the last passing full run. | A batch covers several merges; the cause has to be findable. |
| A flaky test fails the required check. Agents re-run, or write a red run off as a flake (PR #274 merged a real regression that way). | A test that fails on unchanged `main` goes on a quarantine list: skipped in blocking runs, run non-blocking in full runs and on PRs that change its file. CLAUDE.md says when a failure may be called a flake. | Flaky tests cost re-runs; unproven flake claims cost more. |
| A docs-only commit pushed to a green ready PR re-runs every Apple job (50.6 and 43.8 minutes for plans 57 and 58). | The Apple jobs are skipped when the only changes since the PR's last green Apple run are docs, plans or repository config. | The code was already tested. |
| Agents can't run the map check: the session guard refuses the usual command forms. Two CI runs failed in a minute on "Check the UI test map" for that reason. | `scripts/check-ui-test-map.sh` runs the check and the fixture test from any agent session, and counts files not yet staged. | A one-minute local check should not need a push. |
| Agents merge `main` into ready PRs (about 6 cancelled runs on #278 alone) and leave delegated streams unwatched (one sat idle for nearly 8 hours). | CLAUDE.md rules: merge `main` only on a conflict; set a wake-up timer for every delegated stream. | Both cost hours and need no code. |
| `ui-test-durations.txt` lists 21 of 27 classes, with `RecipeImportTests` at 770 s against 299 s measured. | Refreshed from a full run before the cap is set; `--check` warns about a class it doesn't list. | The cap and the shard split are only as good as the table. |

### Background

**Measurements** (GitHub API and logs, 2026-12-09 15:00 UTC to 2026-12-10):

- Queue time per Apple job: median 39 minutes, p90 106. GitHub runs five macOS jobs at once for this account.
- Run time per Apple job: macOS median 46 minutes, iPhone shards 43 and 49, iPad 26. Runner-minutes per PR run: median 145.
- A narrow run (48527861015, `SmokeTests` plus `RecipeTests` with its evidence tests): macOS 11.9 minutes (package tests 2.5, build 1.8, tests 4.7); iPhone 21.1 (setup 1, build 2, boot 4.3, settle 1.1, tests 12.1); iPad 28.6 (boot 11.4, tests 12.4). Fixed cost before any UI test: about 9 minutes on iPhone and 7 on macOS. That floor is why 10 to 15 minutes isn't promised.
- Table seconds against real time: that narrow run's 472 table seconds took 12.1 minutes (1.5 times); a full run's 3,372 took 68 minutes over two shards (1.2 times).
- A full gate run on `main` costs 127 to 154 runner-minutes (runs 48357416611, 48459096237, 48522423437).
- 13 of 25 completed runs with Apple jobs failed, all in Test steps.

**Replay of the last 60 merged PRs** through the current selection script: 29 were docs-only and 31 changed code. Of the 31, 26 ran every gate test and 5 ran a subset. PRs touching each forcing path: `.github/scripts/` 12, `.github/workflows/` 9, `HealthTracker/App/` 9, `Packages/HealthStore/` 7, `HealthTracker/Shared/` 5, `Settings/` 4, `Today/` 4, `project.yml` 3, unmapped files 3, and `UITestSupport.swift`, `Config/`, `Inspector/` and `.github/actions/` 1 each. Four were forced only by map files or the two non-CI workflows. With a core set alone, 13 of the 31 would still estimate at 900 table seconds or more, because the `log` and `foods` groups each name 13 or 14 classes.

**What exists** (plans 42 and 43, PR #286): one selection script for CI and the Mac VMs, with a hand-kept map, `--check` and a fixture test; evidence tests named `testEvidence…`; draft PRs skip the Apple jobs; the required check `HealthTracker (iOS Simulator + macOS)` is an aggregating job that passes when the Apple jobs passed or were skipped; a nightly run of everything; a `report` job that opens or comments on "Full CI run failed" (issue #241, open, 12 comments); pushes to `main` narrowed by the files changed since the newest passing `main` run. Plan 43's own replay predicted that file selection would save little (27 of 30 commits ran everything); this plan acts on that.

**The state of `main`.** `main` is red: the last four completed push runs failed (48471955860, 48487308463, 48522423437, 48549976493). `RecipeImportTests.testImportFromALinkResolveAndSave` exceeded its 5-minute allowance in the last three. `QuickLoggingTests.testAmountFieldTypesOverThePrefilledNumber` failed in the first two, both before PR #282 fixed lost keystrokes, and not in the two runs since: it was probably a real regression, now fixed, which is why the work order's three tests are not quarantined by name. The nightly run of 2026-12-10 passed (48470897066). Issue #283 tracks a remaining lost-digit case.

**Why agents couldn't run the map check.** The session guard for worktree-isolated agents reads the command line, not the script. It refuses a command that contains the letters "git" (here from the `.github/` path) together with a construct it can't analyse, such as a trailing exit-status echo. Verified on 2026-12-10: the check and the fixture test both run as plain single commands; the same command with the echo added is refused; the same echo after a path without "git" runs. Separately, `--check` reads only the index, so a new folder or file fails it until staged, and agents' attempts to stage and check in one command were refused too.

**Constraints.** No new or self-hosted runners, no paid runners, no secrets. CI fails on any build warning. No watch CI job. Workflow changes are linted with `actionlint`. Required checks in the `main` ruleset: `HealthCore (Linux)`, `HealthTracker (iOS Simulator + macOS)`, `Conventional commit title`; branches need not be up to date.

**Out of scope.** `scripts/mac-vm/*` and `docs/mac-vm.md` (plan 64). Rewriting UI tests, the suite's time budget and `ui-test-budget.sh` (plan 65). App code (plan 66). Changing which tests are gate or evidence tests, the nightly's contents, retries, time limits, or the narrowing of pushes to `main`.

## Architectural Approach

```mermaid
flowchart TD
    PR[Ready pull request] --> C[changes job]
    C --> D{Only docs changed since the PR's last green Apple run?}
    D -->|yes| SK[Test jobs skipped and required checks pass]
    D -->|no| L{ui-evidence label, or UITestSupport.swift changed?}
    L -->|yes| FULLPR[Every gate test in two iPhone shards, and with the label every evidence test and iPad too]
    L -->|no| SEL[Selection script: changed classes, core set, then mapped classes up to the cap]
    SEL --> TWO[macOS job and one iPhone job, with deferred classes named in the log]
    SCH[Schedule: every 4 hours] --> CH{main changed since the last scheduled run?}
    CH -->|no| NOOP[Test jobs skipped]
    CH -->|yes| BATCH[Every gate test, then quarantined tests non-blocking]
    NIGHT[Schedule: nightly] --> ALL[Everything, iPad, then quarantined tests non-blocking]
    BATCH --> R{Gate failed?}
    ALL --> R
    R -->|yes| ISSUE[Full CI run failed issue: kind of run, failed jobs, commits since the last passing full run]
```

### Selection tiers and the time cap

**Objective**: a PR's run is decided by a small fixed set plus a bounded share of what its files reach, so its length doesn't depend on whether it touched shared code.

All of this lives in `.github/scripts/ui-test-selection.sh`, which stays the only copy of the rules for CI and the Mac VMs.

- **A `core` value in the map.** A map line resolves to `smoke`, `core`, `all` or a list of classes. `core` means the core set: `SmokeTests`, `LoggingFlowTests`, `AddFoodTests` and `TodayTests` (app launch and every section, logging a food end to end, adding a food from the Log including the scan path, and Today, which is every test's landing screen). The set is named once in the script. A line that lists specific classes works as it does now, which is all plan 66 needs for its new folder.
- **What maps where.** Every line that is `all` today becomes `core`, and so does a path no line matches: `Packages/HealthStore/`, the app shell (`HealthTracker/App/` apart from its file entries, `Shared/`, `Sections/`, `Inspector/`, `Settings/`, `Today/`), `project.yml`, `Config/`, `ci.yml`, `.github/actions/` and the CI scripts that run around tests. Three exceptions: `HealthTrackerUITests/UITestSupport.swift` stays `all`; the map's own files (the selection script, its fixture test, the durations table and its generator, the quarantine list, the new wrapper script) become `smoke`; `pr-title.yml` and `release-please.yml` become docs-only paths, in the map and in the `changes` job's skip list alike.
- **The cap.** A narrow run is built in three steps. First, what always runs: the unit tests, `SmokeTests`, the classes whose test files the PR changes (with their evidence tests, as now), and the core set when any path resolves to `core`. Second, the mapped classes of every changed path, in map order, each added if its table seconds fit what is left of the budget, and deferred if not. Third, the deferred classes are printed on stderr with the reason. The budget is one constant, in table seconds, beside the shard threshold. Class names given as words, `none` and `all` are not capped.
- **Map order.** The class groups (`log`, `foods`, `scan`, `recipes`, `health`) and the map lines are reordered so the classes that test a folder directly come first, and the ones that merely pass through it last. The fixture test pins the order for the Log and Foods folders.
- **Both platforms run the same classes.** The cap is computed from the iPhone table and applied to macOS and iPhone alike, as the selection is today.
- **Shards.** `--shard-count` answers 2 only for a run of every gate test, and 1 otherwise. A capped run is usually below the old 900-second threshold anyway. The rule makes "one iPhone job per PR" hold even when a PR changes several large test classes, whose always-run tests can exceed the budget.
- **Outputs stay the same shape**: `-only-testing:` and `-skip-testing:` lines on stdout, the rule on stderr starting "narrow:" or "every gate test:". The workflow's `full` output and its longer time limits keep keying off that line, and `guest-run.sh --changed` (plan 64) gets the capped selection with no change on its side.
- **`--check` and the fixture test** gain cases for all of the above: `core` resolution, the HealthStore and unmapped-path change, `UITestSupport.swift` still running everything, the cap with its deferral list and order, always-run classes exceeding the budget, the shard count, and a warning for a declared class the durations table doesn't list.

### Pull request jobs

**Objective**: a ready PR starts two Apple jobs and no more.

- The macOS job is unchanged in content: package tests for HealthStore, HealthSync, LabelScanning and HealthIntents, the macOS build, the warnings check, the bundle check, then the unit tests and the selected UI tests.
- The iPhone job is unchanged in content and no longer splits on a PR, except for a run of every gate test.
- The iPad entry is added to the simulator matrix only when the selection is `all`: the `ui-evidence` label on a PR, the nightly run and manual runs. A changed iPad-list class no longer adds it.
- The `changes` job writes the deferred classes to the run's step summary, so the PR's author sees what the run did not cover.
- `HealthCore (Linux)` and the aggregating `HealthTracker (iOS Simulator + macOS)` job keep their names and logic. The artifact names for a one-job iPhone run (`ios`) are the ones already in use, and the test logs stay at `build/<platform>-test.log`, which is where plan 65 will read them.

### Full gate runs on `main`

**Objective**: every gate test runs against `main` within about 4 hours of a merge, and a failure names the commits that could have caused it.

- **Schedule.** A second cron entry runs every 4 hours, leaving out the 04:00 UTC slot the nightly run already has. The workflow tells the two apart by which schedule fired. The 4-hourly run selects every gate test (no evidence tests, no iPad); the nightly run stays "everything".
- **Only when `main` has changed.** The `changes` job compares the head of `main` with the commit of the newest completed scheduled run. If they match, the test jobs are skipped, as for a docs-only change. If the lookup fails, the run goes ahead.
- **Concurrency.** The 4-hourly run gets a concurrency group of its own, without cancelling in progress, so a queued nightly run can't be displaced by a batch run or the other way round.
- **Reporting.** The existing `report` job handles it: it already runs for scheduled runs. Its comment gains the kind of run (4-hourly or nightly) and a compare link from the newest passing full run to the failing commit. Quarantined tests never reach it.
- **Pushes to `main`** keep PR #286's selection and reporting. The workflow comment that says how to go back to full push runs is updated to describe the 4-hourly run.

### Quarantine

**Objective**: a test known to fail on unchanged `main` can't block a PR or turn a full run red, yet keeps running where its result is useful.

- **The list** is a text file beside the selection script. Each line names one test (`Class/test`) and the number of its tracking issue. `--check` fails on a line whose test no file declares or which has no issue number.
- **Blocking runs** skip every listed test: the selection script adds a skip for each, in every mode, so CI and the VMs agree.
- **Non-blocking runs.** After the Test step, the macOS and iPhone jobs run a second, separate test step for the quarantined tests the run should exercise: all of them in a 4-hourly or nightly run, and on a PR those in classes whose test file the PR changes. The step is skipped when there are none. It has its own time limit, doesn't retry, and never fails the job: each failure becomes a warning annotation and a line in the step summary.
- **Entry rule** (user-approved): a test enters the list only when it has failed on unchanged `main`, in a push, 4-hourly or nightly run. The PR that adds the line links that run and the tracking issue.
- **Exit**: a PR removes the line and links non-blocking runs where the test passed.
- **Why a list and not `XCTSkip` or `XCTExpectFailure`**: `main`'s current failure is a test killed for exceeding its time allowance, which an in-test marker can't catch, and a list is one place both CI and the VMs read. No test file is edited, which keeps this plan clear of plan 65.
- **First entries** are chosen during execution by re-reading `main`'s runs at that time (see "A red `main`" below), not copied from this plan.

### Docs-only commits on a tested PR

**Objective**: pushing a plan-archive or README commit to a green ready PR costs no macOS runner.

- In the `changes` job, for a pull request that is not a draft and has no `ui-evidence` label, find the PR's newest successful CI run in which the macOS job actually ran (not skipped). List the files that differ between that run's commit and the current head. If every one is a docs-only path (the existing skip list), the test jobs are skipped and the required checks pass, with the reason and the tested commit in the log and the step summary.
- Anything else runs as usual: no such run, a lookup error, a list too long to trust, a force-push or a merge of `main` (both make the comparison include code).
- It can't help when the docs commit is pushed while the code run is still going, because the push cancels that run. Hence the CLAUDE.md rule to push the plan-archive commit together with the last code push, or after the run is green.

### Running the map check locally

**Objective**: an agent can check the map before pushing, in any command form.

- `scripts/check-ui-test-map.sh` runs `--check` and the fixture test and prints one pass or fail line. Its path has no "git" in it, so the session guard doesn't refuse it even with an exit-status echo appended.
- `--check` counts untracked files that aren't ignored as well as tracked ones, so a new folder or test file passes before it is staged.
- The `changes` job runs the same wrapper (its sparse checkout gains the file), so there is one entry point.

### Durations table

**Objective**: the cap and the shard split work from current numbers.

- This plan refreshes `ui-test-durations.txt` once, with the existing `ui-test-durations.sh`, from the newest passing full run's iPhone logs, before the cap's fixture cases are written. That adds the six missing classes and corrects `RecipeImportTests`.
- After this plan merges, plan 65 owns edits to the table's data lines as it rewrites tests. This plan edits the header comment only where the cap needs describing.

### Rules and documentation

**Objective**: the behaviour agents rely on is written where they read it.

CLAUDE.md gains or changes these rules (wording follows the file's existing style):

- **Flake claims.** A failed test may be called a flake only with a link to a run on `main` where the same test failed without the PR's change. The next step is then a quarantine PR, not a re-run. Without that link the failure is treated as caused by the PR. Never merge past a red required check.
- **No merging `main` into a ready PR** unless GitHub reports a conflict. Branches don't need to be up to date, and each merge cancels the run in progress.
- **Wake-up timers.** An agent that delegates a stream of work sets a timer to check on each stream, and re-sets it until the stream reports.
- **Plan-archive commit.** Push it with the last code push, or after the run is green.
- **Map check.** Run `scripts/check-ui-test-map.sh` before pushing a change to the map, a UI test class or a feature folder.
- The existing CI bullets are rewritten for the core set, the cap, the two jobs, the 4-hourly run, the quarantine list and the label's new role, and the trade-off is stated in one sentence.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **The cap's estimate is wrong**: table seconds are the longest time seen per test, and real steps ran 1.2 to 1.5 times the table.
    - **Mitigation**: the budget is one constant. Success criterion 2 measures real job times over ten runs, and the constant is adjusted once if the median misses the estimate.
- **Scheduled runs start late or are dropped**: GitHub delays cron runs under load, and they only run from `main`.
    - **Mitigation**: "changed since the last scheduled run" makes a late run cover everything merged meanwhile. The nightly run remains as a backstop.
- **The docs-only skip trusts an earlier run**: a mistake in finding it could skip tests for untested code.
    - **Mitigation**: it requires a successful run of this PR whose macOS job ran, and compares that run's commit with the head directly. Every doubtful case runs the tests.
- **The schedule and report paths can't run from a PR**: they are first exercised after merge.
    - **Mitigation**: Self Validation reads the first 4-hourly run and the first skipped one. The PR body lists them as unverified until then. A revert of the workflow restores PR #286's behaviour.
</details>

<details>
<summary>Quality Risks</summary>

- **More regressions reach `main`** (the accepted trade-off): a deferred or unselected class can break and merge.
    - **Mitigation**: the 4-hourly full run, its issue comment with the commit range, and the deferral list in each PR run. Missed regressions are counted (success criterion 6) so the cap or core set can be revisited with numbers.
- **HealthStore changes no longer run every gate test**: a model or migration change can break any screen.
    - **Mitigation**: HealthStore's 176 package tests run in every macOS job, the core set saves and reads through it on both platforms, and the 4-hourly run covers the rest. User decision.
- **Quarantine hides a real bug**: a listed test stops gating.
    - **Mitigation**: the entry rule needs a failure on unchanged `main` and an open issue; the test keeps running non-blocking with visible warnings; `--check` rejects a line without an issue.
- **`main` stays red**: with full runs every 4 hours, a failing gate test comments on the issue up to six times a day.
    - **Mitigation**: see "A red `main`" in Notes. A red `main` doesn't block PRs, and the comments stop when the test is fixed or meets the quarantine rule.
</details>

<details>
<summary>Implementation Risks</summary>

- **iPad evidence becomes expensive for feature PRs**: Strikethroo's hooks ask UI plans for iPad screenshots, and the label that now gates iPad also runs every gate and evidence test (four Apple jobs).
    - **Mitigation**: the hooks and CLAUDE.md say to add the label once, when the PR's code is final, re-run, and remove it afterwards. This is a cost of the user's choice, stated here so it isn't a surprise.
- **Collisions with plans 64, 65 and 66**: all touch CI-adjacent files.
    - **Mitigation**: plan 63 merges before plan 65 and adds nothing that names plan 65's script. Plan 64 needs no change: the selection script's interface is the same. Plan 66 adds its own class-list map line.
- **The map reorder changes nothing but order, yet a slip could drop a class**.
    - **Mitigation**: a fixture case checks each group still names the same set of classes as before.
</details>

## Success Criteria

### Primary Success Criteria

1. Replaying the 31 code PRs through the new script: none runs every gate test except those that change `UITestSupport.swift`; every other estimate is within the budget unless its always-run classes alone exceed it; none needs a second iPhone shard.
2. Over the first 10 ready PR runs after merge with a capped or narrower selection: each has exactly two Apple jobs; the median macOS and iPhone job times are reported against the estimates (about 12 and 16 to 20 minutes), and the median runner-minutes per run against the baseline of 145. A miss is reported with its cause.
3. A docs-only commit pushed to a green ready PR starts no Apple job and the required checks pass.
4. A 4-hourly run on a changed `main` runs every gate test and then the quarantined tests non-blocking; a 4-hourly run on an unchanged `main` skips its test jobs; a failing one comments on issue #241 with the kind of run and the commit range.
5. A quarantined test is skipped in a PR's Test step, and its failure in the non-blocking step leaves the job green with a warning.
6. `scripts/check-ui-test-map.sh` runs from a worktree-isolated agent session, alone and followed by an exit-status echo, and passes with a new, unstaged test file present.
7. Required check names are unchanged, `actionlint` is clean, and README, CLAUDE.md and the Strikethroo hooks describe the new behaviour, including the trade-off.

## Self Validation

Before merge, from the plan's branch:

1. Run `scripts/check-ui-test-map.sh` in an agent worktree session three ways: alone, followed by an exit-status echo, and with a new empty test class file and map folder present but unstaged. Confirm each runs and reports a pass, and that a deliberately broken map line reports a fail.
2. Run the fixture test and confirm the new cases are present and pass: `core`, HealthStore, an unmapped path, `UITestSupport.swift`, the cap with its deferral list and order, the shard count, quarantine skips, and `--check` rejecting a quarantine line with no issue or an unknown test.
3. Replay the last 60 merged PRs' file lists through the new script (the method used for this plan: each PR's files from the API, read-only) and record, per PR, the rule, the classes, the deferred classes and the estimate. Check criterion 1 against the output and put the table in the PR body.
4. Run `actionlint` on the workflow and `shellcheck` on the changed scripts.
5. Read the plan's own ready PR run: the `changes` log shows the rule and any deferred classes; the run has one macOS and one iPhone job, no iPad job and no shards; both required checks pass. Record each job's and step's minutes.
6. Push a docs-only commit to that PR after its run is green. Confirm the new run's `changes` log names the tested commit, the Apple jobs are skipped and the checks pass. Then confirm a code commit runs them again.
7. Add the `ui-evidence` label, re-run, and read the `changes` job's outputs: selection `all`, two iPhone shards and the iPad entry. Cancel the run once `changes` has finished and remove the label.
8. Run `swift test` in `Packages/HealthCore`, as for every push.

After merge (listed as unverified in the PR body until done, then reported on the PR):

9. Read the first push run on `main`: the narrowed selection with the core set, and no report.
10. Read the first 4-hourly run after a merge: every gate test in two shards, no evidence tests, no iPad, the quarantined tests in their own non-blocking step. Read the next one with `main` unchanged: test jobs skipped. If one fails, read its comment on issue #241 for the kind of run and the compare link.
11. Read the next nightly run: everything, with iPad.
12. After 10 ready PR runs, query job times and runner-minutes as in criterion 2 and post the figures.

## Documentation

Yes, this plan updates both the documentation and CLAUDE.md.

- **README**: the "CI" job list and time limits, the "UI test selection" table and bullets (core set, cap and deferral, the iPad job and the label, the 4-hourly run, quarantine, the docs-only skip after a green run, the local wrapper), "UI test shards" (full runs only), and a short statement of the trade-off.
- **CLAUDE.md**: the UI tests and CI bullets rewritten, and the new rules listed under "Rules and documentation" above.
- **Strikethroo hooks** (`.ai/strikethroo/config/hooks/POST_PLAN.md`, and `POST_EXECUTION.md` where it mentions the iPad job): iPad evidence needs the `ui-evidence` label; add it once when the code is final and remove it after.
- **Workflow and script comments**: the header of `ui-test-selection.sh`, the `changes` job's comment block and the note on going back to full push runs.
- `docs/mac-vm.md` is left to plan 64.

UI evidence: none. The plan changes no screen.

## Resource Requirements

### Development Skills

- GitHub Actions: events, schedules, concurrency groups, job outputs and matrices, the runs, jobs and compare APIs.
- Portable shell (bash 3.2, as macOS ships) for the selection script and its fixture test.
- `xcodebuild` test selection (`-only-testing:`, `-skip-testing:`) and reading its logs.

### Technical Infrastructure

- The existing GitHub-hosted runners and the repository's `gh` access. No new runner, secret, service or dependency.
- `actionlint` and `shellcheck` in the Linux VM.
- A Mac VM is not needed: nothing here builds app code. The selection is exercised by the fixture test and by CI itself.

## Integration Strategy

- **Plan 64 (Mac VM lanes)**: no ordering. `guest-run.sh` keeps calling the selection script with a job name and the changed files, and gets the capped selection and the quarantine skips when this plan merges.
- **Plan 65 (UI test budget)**: depends on this plan and merges after it. It adds its own step after each Apple Test step (`ui-test-budget.sh` on `build/<platform>-test.log`) in its own PR, and edits only the durations table's data lines. This plan leaves the Test steps' log paths and the table's format as they are. Plan 65 must also place its step so it sees the gate Test step, not the non-blocking quarantine step.
- **Plan 66 (`@Observable` pilot)**: adds its own map line naming specific classes, which the map supports unchanged. Its Linux-testable models need no UI test beyond what that line names.
- **Release-please PRs** get no CI run and are unaffected.

## Notes

- **A red `main`.** `main` was red when this plan was written (see Background). Execution starts by re-reading the newest push, 4-hourly and nightly runs. A test that fails there on code no open PR changes meets the entry rule and is quarantined with a tracking issue in this plan's PR; on the evidence so far that is `RecipeImportTests.testImportFromALinkResolveAndSave`, to be confirmed then. A failure that turns out to be a regression is reported in its own issue and fixed in its own PR, not quarantined. The 4-hourly run is switched on regardless: a red `main` doesn't block PRs, since their checks are their own, and the issue comments are the intended signal. While `main` has no passing run, PR #286's comparison for push runs reaches further back and selects more, which the cap now bounds.
- **Why `UITestSupport.swift` still runs everything**: it is the helper every UI test uses, plan 65 will be editing it heavily, and the user wasn't asked. Narrowing it later is a one-line map change.
- **Why two jobs and not one**: one runner doing macOS then iPhone would take about 26 minutes for the same runner-minutes; two jobs finish in the longer of about 12 and 16 to 20, and keep the job names and artifacts agents already use.
- **Not done on purpose**: no debounce before the Apple jobs start, no change to retries or time limits, no dedupe of the issue's comments, no way to run a single class on CI by name. None was asked for.
- **Strikethroo's update check** was not run while writing this plan: it writes a state file and calls the network, and this session was limited to writing the plan file.
- 2026-12-10: Plan created. Research and questions went through the coordinating agent; the user's answers are recorded above.

## Task Dependencies

```mermaid
graph TD
    001[Task 1: Refresh the durations table] --> 002[Task 2: Core set, time cap and shard rule]
    002 --> 003[Task 3: Quarantine list and map-check wrapper]
    003 --> 004[Task 4: Workflow: PR shape, 4-hourly run, docs-only skip, report]
    004 --> 005[Task 5: Non-blocking quarantine steps]
    004 --> 006[Task 6: README, CLAUDE.md and hooks]
    005 --> 006
```

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### ✅ Phase 1: Durations table
**Parallel Tasks:**
- ✔️ Task 1: Refresh the UI test durations table

### ✅ Phase 2: Selection tiers
**Parallel Tasks:**
- ✔️ Task 2: Core set, time cap and shard rule in the selection script (depends on: 1)

### ✅ Phase 3: Quarantine and wrapper
**Parallel Tasks:**
- ✔️ Task 3: Quarantine list and the local map-check wrapper (depends on: 2)

### ✅ Phase 4: Workflow runs
**Parallel Tasks:**
- ✔️ Task 4: Workflow: PR shape, 4-hourly full run, docs-only skip and report (depends on: 3)

### ✅ Phase 5: Quarantine steps
**Parallel Tasks:**
- ✔️ Task 5: Non-blocking quarantine test steps (depends on: 4)

### ✅ Phase 6: Documentation
**Parallel Tasks:**
- ✔️ Task 6: README, CLAUDE.md and Strikethroo hooks (depends on: 4, 5)

### Post-phase Actions

### Execution Summary
- Total Phases: 6
- Total Tasks: 6

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-10

### Results
All six tasks are done, in PR #291. The UI test selection now has a core set (`SmokeTests`, `LoggingFlowTests`, `AddFoodTests`, `TodayTests`) in place of the run-everything fallback, a 450-second cap that defers mapped classes in map order, and one iPhone job for every narrow run. The durations table is refreshed (29 classes). A quarantine list with two first entries (both the #288 UIKit animation stall on unchanged `main`) is skipped in blocking runs, including the iPad job, and run by a non-blocking step. `scripts/check-ui-test-map.sh` runs the map check from any session. `ci.yml` gains the 4-hourly full gate run (skipped when `main` hasn't changed), the docs-only skip after a green Apple run, iPad gating on `all`, the deferral list in the step summary, and a failure comment that names the kind of run and links the commits since the last passing full run. README, CLAUDE.md and the hooks describe it all.

Replay of the last 60 merged PRs: 29 docs or map only; of 31 code PRs, 4 run every gate test (all change `UITestSupport.swift`) and none of the rest needs a second iPhone shard. The plan's own ready run had one macOS and one iPhone job and no iPad job, with the core set selected.

### Noteworthy Events
- Code review gate JSON line, verbatim: `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. ... codex/cursor/gemini/copilot/opencode: not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped."}` (the harness detail is shortened here; the clean-session readiness check was refused a workspace write).
- Because the gate skipped, an independent general-purpose agent reviewed the cumulative diff (uncertified). Acted on: the iPad job ran quarantined tests as blocking tests (fixed: entries that are listed tests are dropped and whole-class entries skip them, with fixture cases); the quarantine step could push a slow job past its time limit (fixed: job limits gain 20 minutes; step limits unchanged); a re-run of a failed 4-hourly run could turn green untested (fixed: attempt 2 or later always runs); three stale workflow comments. Not acted on: a `ui-evidence` PR and a push to `main` that changes a quarantined test's file also run quarantined tests non-blocking (costs time, never a failure; the label means "everything").
- Quarantine entries were chosen from `main`'s runs at execution time: `DuplicateFoodTests/testMergeTwoYogurtsKeepsTheLogAndUndoes` (run 48647011310) and `RecipeTests/testBuildNestedRecipesLogAndRecalculate` (run 48576596135, and PR #285's merge-commit run), both tracked by #288. `RecipeImportTests/testImportFromALinkResolveAndSave` no longer qualified after #289 (251 s under its 420 s allowance), and `AmountTests/testPackageToggleIsExclusive` failed only once in a PR and passed on retry.
- A subagent's ipad-mode change called a shell function before its definition; caught by running the script and fixed by moving the block.

### Necessary follow-ups
- After merge: read the first push run on `main`, the first 4-hourly run after a merge (every gate test in two shards, no evidence, no iPad, quarantined tests non-blocking), the next 4-hourly run on an unchanged `main` (test jobs skipped), and the next nightly run (everything with iPad).
- After 10 ready PR runs: report median macOS and iPhone job times against the estimates (about 12 and 16 to 20 minutes) and runner-minutes against 145; adjust `cap_seconds` once if the median misses.
- The selection script was only run under bash 5 on Linux; the first macOS run exercises bash 3.2.
