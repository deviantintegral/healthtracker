---
id: 42
summary: "Cut macOS runner-minutes per PR push and fail faster: run screenshot-only UI tests and the iPad job only for the test classes a PR changes (plus a nightly full run), check build warnings before any test runs, add test and job timeouts, switch appearance in place inside evidence tests, and add cleanup and a build check to the Mac VMs"
created: 2026-12-05
---

# Plan: CI Optimization

## Original Work Order

> Ok, great. Let's use /st-create-plan to create a CI Optimization plan that implements recommendations 1, 2, 4, and 5. Another agent will merge 157 and 77. Let's make sure we check for build warnings, and then fail early without running full tests if we can. That would get us back out of CI faster. Yes, we should add cleanup to my UTM instances. Once the plan is written, refine it with /st-refine-plan and once refined open a PR and merge it to main.

The recommendations are from the CI and Mac VM speed review of 2026-12-05 (268 CI runs from 2026-12-04 09:03 to 2026-12-05 17:17 UTC, and 52 job logs):

> 1. Run the iPad job only when UI test files change, limited to those classes.
> 2. Move evidence tests out of the gate, same rule.
> 4. Check warnings right after the build; add per-test and job timeouts.
> 5. Cut launches and switch appearance in place.

## Plan Clarifications

The user answered these on 2026-12-05. Rows marked "(refinement)" come from the refinement review the same day: each gap was found by reading the workflow, the tests and the VM scripts, and the user confirmed the fixes together.

| Question | Answer |
| --- | --- |
| Once evidence tests leave the gate, every gate test already launches the app once, and every multi-launch test is an evidence test. How far should recommendation 5 go? | **Evidence tests only.** Switch appearance in place and merge relaunches inside evidence tests. Gate tests keep one launch each and their isolation. No shared launches and no "reset store" hook. |
| Evidence tests and the iPad job will run only when a PR changes their class. How do we find one that a later PR broke without touching its file? | **A nightly full run on `main`**: every evidence test and the full iPad set, once a day. A failure opens or updates a GitHub issue. It never blocks a PR. |
| When evidence tests do run on a PR, does a failure block the merge? | Yes (approved with the scope). They are that PR's own tests. |
| What about a PR that changes a screen without changing its test class? | A `ui-evidence` PR label runs every evidence test and the full iPad set for that PR (approved with the scope). |
| How does the Mac VM cleanup run, and what does it remove? | Automatically at the start of each job, under the guest's lock: checkouts unused for 3 days, with their `.build` and DerivedData (approved with the scope). See Notes: measurements taken while writing the plan showed that an age rule alone can't keep the disk from filling, so the plan adds a free-space floor. |
| Is backwards compatibility needed? | No (approved with the scope). The required check's name and the `ui-media` artifact's layout stay as they are. Nothing else gets a compatibility layer. Evidence tests in open PRs that don't yet follow the naming rule keep running in the gate until renamed: slower, not broken. |
| What is out of scope? | PR #157 (batching `main` runs) and the parallel-worker follow-up from PR #77, which another agent handles. Also: disabling animations, moving package tests into the Xcode scheme, self-hosted or paid runners, and changing which platforms gate merges. |
| Would a nightly run and a `main` push run cancel each other? (refinement) | User-confirmed fix. Yes, as the workflow stands: its concurrency group is the commit for every event that isn't a pull request, with `cancel-in-progress`. Scheduled and manual runs get their own group. See "Nightly full run". |
| Can larger text be switched in place like the colour scheme? (refinement) | User-confirmed: no. A SwiftUI override doesn't scale what UIKit draws (navigation titles, alerts), so the screenshot would not show what a user with larger text sees. Larger text keeps `-UIPreferredContentSizeCategoryName` and a relaunch. See "In-place appearance in evidence tests". |
| Which job opens the nightly issue, and for which runs? (refinement) | User-confirmed: a separate small job, for scheduled and manual runs. PR and push runs never get `issues: write`, and the failure path can be tested after merge with a manual run on a scratch branch. |
| Can cleanup delete a checkout that is waiting for the lock? (refinement) | User-confirmed fix. It could: `run.sh` syncs before `guest-run.sh` takes the lock. `run.sh` marks the checkout as used when it syncs, and cleanup never removes a checkout used in the last hour, even under the free-space floor. See "Mac VM cleanup and build check". |
| Where is the runner-minute target measured? (refinement) | User-confirmed: on the first `main` run after merge. A PR's changed files are counted over the whole PR, and this plan's PR renames tests in most UI test classes, so its own runs select most evidence tests. |
| When does "asked for tests but ran none" fail a job? (refinement) | User-confirmed: on the iPad job only. The macOS and iPhone jobs always run the gate, and macOS can rightly run no evidence for an iOS-only class such as `ReminderTests`. |
| Smaller points (refinement) | User-confirmed: both simulator jobs share one job definition, so they share one 60-minute limit, and macOS gets 50; the `ui-evidence` label is created in the repository; a temporary hung test on a Mac VM shows the per-test limit works; an open sheet that doesn't follow a live appearance change keeps its relaunch. |

## Executive Summary

GitHub allows this repository five macOS jobs at once, and the review found them 92% used: about 8,900 runner-minutes against about 9,700 available. At that load the median job waited 29 to 43 minutes for a runner and one in ten waited about two hours. Each PR push costs about 85 runner-minutes (macOS 18.6, iPhone 33.5, iPad 32.6 at the median), and the cost grows with every plan, because each plan adds UI tests that take screenshots for its PR and then run on every push for good.

This plan cuts the work a push does, without changing what gates a merge on iPhone and macOS. Screenshot-only "evidence" tests get a name prefix and leave the gate; a PR runs them, and the iPad job, only for the test classes it changes. A `ui-evidence` label runs all of them for one PR, and a nightly run on `main` runs all of them so a broken one is found within a day. Each Apple job checks build warnings straight after the build and stops before booting a simulator or running a test, and tests and jobs get time limits so a hang costs minutes. Inside evidence tests, the colour scheme changes in place instead of through a relaunch, which makes the on-demand and nightly runs cheaper.

On the Mac VMs, each job first prunes old checkouts and their build caches so the guests stop filling up, and a new `build` preset runs the same warnings check as CI, so an app warning or compile error is caught before a push. From the review's measurements, a typical PR push should drop from about 85 to about 37 runner-minutes. That figure is an estimate; the real one is measured on the first `main` run after merge.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| The iPad job runs 28 to 30 tests on every PR push (32.6 min median, about 25% of all macOS minutes). It only takes screenshots, yet its failures (16% of its runs) block merges. | The iPad job runs only when a PR changes a UI test class file, for those classes; with the `ui-evidence` label, or nightly, it runs its full set. Otherwise it is skipped and counts as passed. | Largest single saving. Evidence is needed by the PR that changes a screen, not by every PR. |
| At least 12 UI tests exist only to take dark-mode, larger-text or state screenshots. They run on every push on iPhone (about 8 to 11 min) and macOS (about 3 to 5 min). | Evidence tests carry a name prefix. The iPhone and macOS jobs skip the ones in classes the PR didn't change. | They re-walk flows the gate tests already cover. |
| Nothing tells evidence tests from gate tests except wording in comments. | One naming rule and one script decide which tests run, used by CI and by the Mac VM presets. | A rule a script can apply, so the selection is the same everywhere and needs no judgement per run. |
| An evidence test broken by an unrelated PR would not be noticed. | A nightly run on `main` runs every evidence test and the full iPad set; a failure opens or updates an issue. | The user's choice for guarding against rot. |
| "Check build warnings" runs after the tests (26 min median on iPhone). The macOS job builds and tests in one `xcodebuild test`. | Each Apple job builds, checks warnings, and stops if there are any, before a simulator boots or a test runs. The macOS job is split into build, check and test. | A warning or compile error costs about 3 minutes per job, not a full cycle on three runners. |
| A hung macOS test idles until the step's 35-minute limit. The iOS jobs have no limit (GitHub's default is 6 hours). | Tests have an execution time allowance (5 minutes by default, 10 at most). Every job has `timeout-minutes`. | A hang should cost minutes and leave a spindump. |
| Evidence tests relaunch the app to change appearance: `ReminderTests` launches 7 times in two tests, the scan camera states 4 times in one. Each launch costs about 13 s on the iPhone runner. | Evidence tests switch colour scheme in place, and relaunch only when the seed data, a stubbed permission or the text size differs. | Cheaper on-demand and nightly runs. Gate tests already launch once each. |
| The Mac VMs never delete anything. `utm-mac-1` has 39 checkouts made in 26 hours, 34 DerivedData folders (9.7 GB), 20 GB of simulator data and 12 GiB free of 114. | Each job first removes checkouts unused for 3 days, and more (least recently used first) while free space is under a floor, with their DerivedData. It never removes one used in the last hour. It reports what it removed and the space left. | A full disk fails jobs in ways that look like flaky tests. |
| The VM catches package warnings only. An app-target warning or compile error is first seen in CI. | A `build` preset builds the app for macOS and iOS and runs CI's warnings check on the result. | Catch it before the push, in a minute or two. |
| `POST_PLAN.md`, `POST_EXECUTION.md`, CLAUDE.md, README and `docs/mac-vm.md` describe evidence as produced by every CI run. | They describe the naming rule, when evidence runs, the label, the nightly run and the new VM preset and cleanup. | Plans written after this one must follow the new rule. |

### Background

Measurements from the review (medians over ten recent job logs unless noted):

- **iPhone job**: 44 to 45 UI tests, 31 min of tests, 49 to 50 launches. A launch costs about 13 s (7 s setting up the automation session, about 3 s for the first idle wait, about 3.5 s terminating the previous instance). The same suite takes 16 min on the macOS job, where a launch takes 3 s.
- **Gate versus evidence** (one log per job, tests classified by name): iPhone 29 gate tests with 29 launches (23 min) and 16 evidence tests with 21 launches (11 min). macOS 26 gate tests (11 min) and 17 evidence tests with 20 launches (5 min). iPad 15 and 15 (14 min and 13 min). That classification over-counts: names ending in "States" need reading (see "Marking evidence tests").
- **Growth**: after PR #71 the iPhone test step took 13.7 min with 16 UI tests. It is 26 min at the median now and 33 min on today's `main`. Every plan's `POST_PLAN` hook asks for screenshot tests "so CI produces them".
- **Failures cost a full cycle**: failed jobs used 12.5% of macOS minutes. In PR #134's branch, jobs ran every test and then failed on two build warnings.
- **Build and setup are not the problem**: `build-for-testing` takes 1.2 min and `setup-xcode` 1.3 to 1.7 min. Nothing here needs build caching.

What already exists and stays:

- `.github/workflows/ci.yml`: a `changes` job (docs-only skip, simulator matrix), `linux`, `macos`, a `simulator` matrix (iPhone, and iPad on PRs), and `apple`, the required check `HealthTracker (iOS Simulator + macOS)`, which passes when the Apple jobs passed or were skipped and merges their artifacts into `xcresults` and `ui-media`.
- The iOS jobs already run `build-for-testing`, boot the simulator, then `test-without-building` with one retry per failed test (#54, #55). The iPad job's test list is written into the workflow.
- The macOS test step has a 35-minute limit (#78) and a watchdog that writes spindumps when output stops for 90 s (#151).
- `.github/scripts/check-build-warnings.sh` reads warnings from a result bundle and fails on any (#134).
- UI tests force appearance with `-ui-appearance dark|light` at launch; the app applies it through `UITestSeed.colorScheme` and `.preferredColorScheme`. Larger text is forced with `-UIPreferredContentSizeCategoryName`.
- `scripts/mac-vm/run.sh` syncs a checkout to `~/healthtracker-jobs/<worktree name>` on a guest and runs `guest-run.sh` there under a lock, one job per guest. Presets: `packages`, `macos`, `ios`, `ipad`, `all`, `sh`.

Tried before and not repeated here:

- Parallel simulators on the hosted runner were slower (PR #77): its 3 vCPUs are the limit.
- Booting the simulator during the build starved the build (#20, undone in #54).
- The VMs are not CI runners (the user's decision: they keep state between jobs).

## Architectural Approach

```mermaid
flowchart TD
    E[pull_request, push to main, nightly schedule or manual run] --> C[changes job]
    C -->|changed UI test classes, ui-evidence label, event| S[ui-test-selection script]
    S --> M[macos job]
    S --> P[iPhone job]
    S --> D{iPad needed?}
    D -->|no| K[skipped, counts as passed]
    D -->|yes| I[iPad job]
    M --> B1[build-for-testing]
    P --> B2[build-for-testing]
    I --> B3[build-for-testing]
    B1 --> W1{warnings?}
    B2 --> W2{warnings?}
    B3 --> W3{warnings?}
    W1 -->|yes| F[job fails, no tests run]
    W2 -->|yes| F
    W3 -->|yes| F
    W1 -->|no| T1[gate tests + selected evidence tests]
    W2 -->|no| T2[boot, then gate tests + selected evidence tests]
    W3 -->|no| T3[boot, then selected classes]
    T1 --> A[apple: required check]
    T2 --> A
    T3 --> A
    K --> A
    A -->|scheduled or manual run failed| N[report job: open or update an issue]
```

### Marking evidence tests

**Objective**: give CI and the VM presets a rule they can apply without judgement.

A UI test is an **evidence test** when it exists to take screenshots of an appearance or a state (dark mode, larger text, an empty or denied state) and it asserts nothing that a gate test or a package test doesn't already assert. Evidence tests are named with the prefix `testEvidence`. Everything else is a **gate test** and runs on every push, as now.

- The marker is the method name, so `xcodebuild`'s `-skip-testing:` and `-only-testing:` can address each one, and a test that isn't marked stays in the gate. That is the safe direction: forgetting the prefix costs time, never coverage.
- Each existing test is classified by reading it, not by its name. The candidates are the tests named for dark mode, light mode, larger text, screenshots or states: for example `testDarkModeScreenshots` in five classes, `BackupUITests.testDataScreensInDarkMode`, `SiriTests`' three appearance tests, `TrendsTests`' light and dark tests, `ReminderTests.testSettingsStates` and `testSettingsDarkAndLargeText`, `ScanFlowTests`' per-appearance and camera-state tests, `RecipeTests.testPhotoAndRatingWithLargerText` and `DeveloperSettingsUITests.testSampleDataScreensInDarkMode`. A candidate that is the only test of some behaviour stays a gate test (`TrendsTests.testTrendsEmptyStates` is a likely case), or its assertion moves to a gate test first.
- The attachment names don't change, so screenshots keep their names in the `ui-media` artifact and PR descriptions.
- Tests in open PRs keep working unrenamed; they run in the gate until their PR adopts the prefix.

### Test selection

**Objective**: decide in one place which tests each job runs.

One script, kept with CI's other scripts, takes the job (macOS, iPhone or iPad) and the selection (the changed UI test class files, or "all") and prints the `xcodebuild` test selection arguments:

- **macOS and iPhone**: every gate test, plus the evidence tests of the selected classes. It does this by skipping the evidence tests of every other class, which it finds by scanning `HealthTrackerUITests/` for the prefix.
- **iPad**: the iPad list's entries for the selected classes. The list is today's list in `ci.yml`, moved into the script as its only copy; most entries are whole classes and `BackupUITests` has one test. "All" means the whole iPad list.
- **Fail safe**: if the changed files can't be listed, the job runs everything. An iPad job that was given classes to run and ran no tests fails, so a wrong name can't pass as success. That check is for the iPad job only: the macOS and iPhone jobs always run the gate, and macOS can rightly run no evidence for an iOS-only class.
- A test name the platform doesn't compile (inside `#if os(iOS)`, for example) can appear in a skip list; `xcodebuild` ignores it there. The script reads source text and doesn't evaluate `#if`.

The `changes` job supplies the selection:

| Event | macOS and iPhone | iPad |
| --- | --- | --- |
| Pull request | Gate tests, plus evidence tests of the UI test classes the PR changes | Only if the PR changes a class in the iPad list; those classes |
| Pull request with the `ui-evidence` label | Everything | Full iPad list |
| Push to `main` | Gate tests | Not run (as now) |
| Nightly schedule, or a manual run | Everything | Full iPad list |

- A changed class is a changed `HealthTrackerUITests/<Class>.swift` file that still exists. Shared files (`UITestSupport.swift`, the app's seed code) don't select anything: gate tests already exercise them.
- Changed files are counted over the whole PR (the PR's file list, as the docs-only check already reads it), not per push. A class the PR changed runs its evidence on every later push of that PR.
- The `ui-evidence` label is created in the repository as part of this plan. It is read from the API when the job runs, not from the event, so adding the label and re-running the workflow picks it up. Adding a label doesn't start a run by itself. While the label is on, every push of that PR runs the full set.
- A skipped iPad job counts as passed in `apple`, as skipped jobs do today. When evidence tests or the iPad job run, a failure fails the required check.
- `guest-run.sh` uses the same script, so `scripts/mac-vm/run.sh macos` and `ios` run the gate by default and take an option to include evidence tests, and explicit `-only-testing:` arguments still work as now.

### Nightly full run

**Objective**: find a broken evidence test within a day, without blocking any PR.

- `ci.yml` gains a `schedule` trigger, once a day at a quiet hour (04:00 UTC to start: the quietest hour in the review's window), and `workflow_dispatch` so the same full run can be started by hand and the nightly path can be checked without waiting for the night.
- A scheduled or manual run selects "all": every evidence test on macOS and iPhone, and the full iPad list.
- **Concurrency**: scheduled and manual runs get their own concurrency group. Today the group is the commit for every event that isn't a pull request, with `cancel-in-progress`, so a nightly run on the commit a `main` push run is testing would cancel that run or be cancelled by it. This holds whichever way PR #157 leaves the `main` group.
- **Reporting**: a separate small job runs only for scheduled and manual runs, after `apple`. If the run failed, it opens an issue, or comments on the open one, with the run's link and the failing jobs. Only that job has `issues: write`, so pull request and push runs never get it. The issue is closed by whoever fixes it.
- Scheduled and manual runs only start once the workflow is on the default branch, so this path can't run before the plan's PR merges. It is checked right after merge: a manual run on `main` for the full selection, and a manual run on a scratch branch with one evidence test made to fail for the issue.

### Failing early

**Objective**: a build warning, a compile error or a hang takes the job out of CI in minutes.

- **iOS jobs**: "Check build warnings" moves to straight after "Build for testing" and fails the job there. The simulator isn't booted and no test runs.
- **macOS job**: `xcodebuild test` becomes `build-for-testing`, the warnings check, then `test-without-building`, with the same signing settings on both and the watchdog and step limit kept on the test step. The warnings check reads the build's result bundle, kept apart from the test results as on iOS.
- **Trade-off, accepted by the user**: a run with warnings no longer also reports test results. The README's "one run reports both" sentence goes.
- **Per-test limits**: the test steps turn on XCTest's execution time allowances, 5 minutes by default and 10 at most. A test that runs past its allowance fails with a spindump attached, and on iOS it gets its one retry. The slowest gate tests today take about 160 s on iPhone and 150 s on iPad. Two tests in open PR #144 take about 250 s on iPhone: that PR either shortens them or sets a longer allowance on those tests, up to the maximum. The option names and the behaviour are confirmed on a Mac VM with a temporary test that never finishes, before the workflow relies on them.
- **Job limits**: every job gets `timeout-minutes` with headroom over what was observed. To start: 50 for macOS (its 35-minute test step plus setup, package tests and the build), 60 for the simulator jobs (iPhone and iPad share one job definition, so they share one limit; the longest passing iPhone job in the review took 48 minutes), and small limits for the Linux jobs. The macOS test step keeps its own 35-minute limit.
- The watchdog from #151 stays. It isn't known whether the execution allowance fires when the macOS test runner itself is blocked, which is what that watchdog is for.

Considered and left out: cancelling the run's other Apple jobs when one job's build fails. A warning in shared code is found by each job within about 3 minutes of its own start, so the extra saving is small, and it would need `actions: write`.

### In-place appearance in evidence tests

**Objective**: an evidence test launches once per seed and takes its light and dark screenshots without relaunching.

- Under `-ui-testing`, the app can be told while running to change its forced colour scheme. `UITestSeed` holds the override as observable state, and the same `.preferredColorScheme` call sites read it. The launch argument keeps working for the first appearance.
- The test tells the app through a cross-process signal that needs no UI: a Darwin notification posted by the test runner and observed by the app only under `-ui-testing`. One mechanism covers iOS and macOS and adds no visible control, so screenshots are unchanged. If the signal doesn't reach the app in the iOS Simulator, the fallback on iOS is `XCUIDevice.shared.appearance`, reset after each test, with the app following the system appearance; macOS keeps the notification.
- `UITestSupport.swift` gets a helper that switches and waits for the change to show before a screenshot is taken.
- **Larger text is not switched in place.** It keeps `-UIPreferredContentSizeCategoryName` at launch, which sets the size for the whole process. A SwiftUI override would leave what UIKit draws (navigation titles, alerts) at the old size, and the evidence would be wrong.
- Evidence tests are then merged where they differ only by colour scheme: `SiriTests`' long-name light and dark tests, `TrendsTests`' light and dark tests, `ScanFlowTests`' per-appearance tests and the appearance loop in its camera states, and the dark launches of `ReminderTests` that share a seed. A relaunch stays wherever the seed, a stubbed permission or the text size differs.
- A sheet that is already open may not follow a live change. The test then switches before presenting it, or presents it again. If neither gives a correct screenshot, that screenshot keeps its relaunch.
- Dark-mode tests that walk a flow once (`testDarkModeScreenshots` and the like) already launch once; they only gain the prefix.
- Gate tests aren't touched by this component.

This saves nothing in the gate. It makes each on-demand evidence run and the nightly run shorter, by about 13 s on iPhone and iPad for every launch removed.

### Mac VM cleanup and build check

**Objective**: the guests stop filling up, and app warnings are caught before a push.

- **Cleanup** runs in `guest-run.sh` once the job holds the guest's lock and before the job starts, so it never runs beside another job.
  - `run.sh` marks a checkout as used when it syncs it, and the job marks it again when it starts. Checkouts not used for 3 days are removed.
  - While free space is under a floor (25 GiB to start), further checkouts are removed, least recently used first, until it isn't.
  - A checkout used in the last hour is never removed, nor is the running job's. `run.sh` syncs before `guest-run.sh` takes the lock, so a synced checkout can be waiting its turn while another job cleans up; an hour is longer than the 30-minute wait for a busy guest. If the floor can't be reached without removing one, cleanup stops and warns.
  - A removed checkout's DerivedData goes with it (Xcode records each DerivedData folder's project path), as does DerivedData whose project no longer exists.
  - Simulator data: unavailable devices are deleted. The 20 GB under `~/Library/Developer/CoreSimulator` on `utm-mac-1` is measured first, and what is safe to drop (data of devices no preset uses, caches Xcode rebuilds) is pruned by the same step.
  - The job's output lists what was removed and the free space left, and warns when the floor can't be reached. A cleanup error never fails the job.
- **`build` preset**: generates the project, runs `build-for-testing` for macOS and for the iPhone simulator with result bundles, and runs `.github/scripts/check-build-warnings.sh` on each. It fails on a compile error or any warning and runs no tests. The `macos`, `ios` and `ipad` presets run the same check after their build, so a VM run fails on warnings as CI does.
- The presets also pass the per-test time allowances, so a hang behaves the same on a VM as in CI.

### Rules and documentation

**Objective**: plans written after this one follow the new rule.

- `POST_PLAN.md` and `POST_EXECUTION.md`: evidence screenshots come from tests named `testEvidence…`; CI produces them for the classes a PR changes, on iPhone, iPad and macOS; the `ui-evidence` label is for a changed screen whose test class didn't change; the `ui-media` artifact and the embedding steps are as before.
- CLAUDE.md, README ("CI", "Build warnings") and `docs/mac-vm.md`: see Documentation.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **A regression in dark mode or larger text reaches `main`**: evidence tests no longer run on every push.
    - **Mitigation**: the nightly run finds it within a day and opens an issue. Gate tests still cover every flow in light mode, and the PR that changes a class runs that class's evidence tests.
- **The selection script skips too much**: a bug could drop gate tests without anyone noticing.
    - **Mitigation**: it can only skip tests that carry the prefix; it falls back to running everything when its inputs are missing; an iPad job that was given classes and ran no tests fails. The plan's PR compares the list of tests each job ran with the list before.
- **The in-app appearance signal doesn't cross from the test runner to the app in the iOS Simulator**.
    - **Mitigation**: checked first on a Mac VM. The fallback is `XCUIDevice.shared.appearance` on iOS, reset after each test.
- **A screenshot is taken before the new appearance has drawn, or an open sheet doesn't follow the change**.
    - **Mitigation**: the helper waits for the change before returning; a sheet is presented after the switch or presented again; a screenshot that still comes out wrong keeps its relaunch. The PR's screenshots are looked at one by one, as `POST_EXECUTION.md` already requires.
- **The execution time allowance doesn't behave as expected in Xcode 27** (option names, or whether it fires when the macOS test runner is blocked).
    - **Mitigation**: confirmed on a Mac VM with a temporary test that never finishes. The step limit and the #151 watchdog stay either way.
- **A nightly run and a `main` push run on the same commit cancel each other**.
    - **Mitigation**: scheduled and manual runs have their own concurrency group.
- **The 5-minute allowance fails a slow but healthy test on a slow runner**.
    - **Mitigation**: the slowest gate test today is under 3 minutes; iOS retries once; a test that needs longer sets its own allowance. The retried-test warnings show how close tests come.
- **Splitting the macOS job changes how the app is signed for testing**.
    - **Mitigation**: the same ad-hoc signing settings go to both commands; checked on a Mac VM and by the PR's CI run.
</details>

<details>
<summary>Implementation Risks</summary>

- **Renaming tests collides with open PRs** (#140, #141, #144, #147 and others add or edit UI tests).
    - **Mitigation**: the rename changes only method names; unmarked tests keep running in the gate, so nothing breaks before those PRs rebase. The PR body lists the renamed tests.
- **`ci.yml` and `guest-run.sh` are also changed by PR #157 and the parallel-worker follow-up**.
    - **Mitigation**: land after them, or rebase onto them; the changes touch different parts (concurrency and worker count against selection, step order and timeouts).
- **Cleanup deletes a checkout an agent is about to reuse, or one waiting for the lock**.
    - **Mitigation**: `run.sh` syncs the checkout again before every job, so a removed checkout costs one cold build. Cleanup runs under the lock, and never touches the running job's checkout or one used in the last hour, which covers a job that has synced and is waiting.
- **The nightly path can't be tested before merge**.
    - **Mitigation**: two manual runs right after merge, recorded on the PR: one on `main` for the full selection, one on a scratch branch with a failing evidence test for the issue. The report job is separate, so a failure in it can't change the run's own result.
- **The plan's PR can't show the saving**: it renames tests in most UI test classes, so its runs select most evidence tests and the iPad job.
    - **Mitigation**: the selection for "no class changed" is checked with the script on the Linux VM before merge, and the saving is measured on the first `main` run after merge, which runs the gate only.
- **App and UI test code can't be built on the Linux VM**.
    - **Mitigation**: verified on the Mac VMs and in CI; anything neither could check is listed as unverified in the PR.
</details>

<details>
<summary>Process Risks</summary>

- **Plans in progress still say "CI's iPad job passes" and expect evidence on every run**.
    - **Mitigation**: the hooks and CLAUDE.md change in this plan's PR; each open plan picks up the rule when its PR rebases. The `ui-evidence` label covers a PR that needs a full set.
- **The nightly issue is ignored and evidence tests rot anyway**.
    - **Mitigation**: one issue is kept open and commented on each night it fails, so it stays visible; a PR that later touches a broken class fails on it.
</details>

## Success Criteria

### Primary Success Criteria

1. A PR that changes no UI test class runs no iPad job and no evidence tests, and the required check passes. Its macOS and iPhone jobs run every gate test: the list of tests run equals the previous list minus the tests marked as evidence.
2. A PR that changes one UI test class runs that class's evidence tests on macOS and iPhone, and runs the class on iPad if it is in the iPad list. A PR with the `ui-evidence` label, and a manual or nightly run, run every evidence test and the full iPad list.
3. A build with a warning or compile error fails each Apple job before a simulator boots or a test runs, with the warning annotations as before.
4. Every job has a time limit, and the test steps set per-test allowances (5 minutes by default, 10 at most). On a Mac VM, a test that never finishes is failed by its allowance.
5. A failed scheduled or manual full run opens an issue or comments on the open one. A nightly run doesn't cancel a `main` push run, or the other way round.
6. No evidence test relaunches the app only to change its colour scheme, and the screenshots keep their names and show the right appearance.
7. On a Mac VM, a job removes old checkouts and their DerivedData, keeps free space above the floor where it can, never removes a checkout used in the last hour, and reports what it did. `scripts/mac-vm/run.sh build` fails on a warning or compile error and passes on a clean tree.
8. Measured on the first `main` run after merge (macOS and iPhone, gate only, which is what a PR that changes no UI test class runs): the Apple jobs' runner-minutes against the review's 52 for the same two jobs. The target is 45 or fewer.
9. The hooks, CLAUDE.md, README and `docs/mac-vm.md` describe the new rules.

## Self Validation

1. Run `actionlint` on the workflows and `shellcheck` on every new or changed script.
2. On the Linux VM, run the selection script for each job with: no changed classes, one changed class, a class outside the iPad list, an iOS-only class, a deleted file, and "all". Check each output against the tests in `HealthTrackerUITests/`. The "no changed classes" output must skip exactly the tests named `testEvidence…` and give the iPad job nothing to run.
3. On a Mac VM: `scripts/mac-vm/run.sh packages`, then `build` on a clean tree (passes), then `build` with a deliberate warning in an app file (fails and names the file and line; the warning is then removed).
4. On a Mac VM, add a temporary UI test that never finishes and run it alone with a short allowance. Confirm it is failed by the allowance, how long that takes, and that a spindump is attached, on macOS and on the iPhone simulator. Remove the test; it is never committed.
5. On a Mac VM, run the changed evidence tests on macOS, iPhone and iPad with `-only-testing:`. Export their screenshots and look at each one: right screen, right appearance, same name as before.
6. On a Mac VM, run a job and read its cleanup output. Compare `df` and the checkout and DerivedData counts before and after on both guests. Sync a second checkout without running it, run a job from the first, and confirm the second is still there.
7. Push the PR and read its CI run: the tests each job ran (from the logs) are every gate test plus the evidence tests of the classes the PR changes; the iPad job ran only the changed classes in its list; the step order is build, warnings check, boot, test.
8. In CI, push a commit with a deliberate warning to the PR branch, confirm each Apple job fails before the boot and test steps, then remove the commit's change.
9. After merge, read the first `main` run: its macOS and iPhone jobs ran every gate test and no evidence test, and no iPad job ran. Add up the two jobs' minutes and report them on the PR against criterion 8.
10. After merge, start a manual run on `main` and confirm it runs every evidence test and the full iPad list, in its own concurrency group. Then start a manual run on a scratch branch whose only change makes one evidence test fail: confirm the report job opens the issue, start it again and confirm it comments on the same issue, then close the issue and delete the branch. Report both on the PR.
11. Read `POST_PLAN.md`, `POST_EXECUTION.md`, CLAUDE.md, README and `docs/mac-vm.md` against the workflow as merged.

This plan changes no screen, so `POST_PLAN`'s UI evidence items don't apply. The app's only change is the appearance override, which shows nothing by itself. The evidence tests' own screenshots are checked in step 5, and the PR embeds a sample of them from each platform to show they are unchanged.

## Documentation

- **`.ai/strikethroo/config/hooks/POST_PLAN.md` and `POST_EXECUTION.md`**: the evidence rule (the `testEvidence` prefix, when CI produces evidence, the `ui-evidence` label).
- **CLAUDE.md**: a UI test rule (what an evidence test is, the prefix, one launch per seed with the colour scheme switched in place, never relaunch only to change the colour scheme, larger text by launch argument); the CI bullets (warnings fail before tests, the nightly run and its issue, the label); the Mac VM bullets (the `build` preset, automatic cleanup).
- **README, "CI" and "Build warnings"**: the job descriptions, the selection table, the nightly run, the time limits, and the warnings check's new place.
- **`docs/mac-vm.md`**: the `build` preset, the evidence option, the cleanup and its floor, and the timing table, whose test counts are out of date (18 and 15 tests; now 43 and 44).

## Resource Requirements

### Development Skills

- GitHub Actions: job outputs, matrices, skipped jobs under a required check, `schedule` and `workflow_dispatch`, permissions.
- `xcodebuild`: `build-for-testing` and `test-without-building`, test selection, execution time allowances, result bundles.
- XCUITest and SwiftUI: launch arguments, cross-process signalling, forced colour scheme and Dynamic Type.
- Shell (bash 3.2 on the guests), `rsync`, `lockf`, Xcode's DerivedData layout, `simctl`.

### Technical Infrastructure

- GitHub Actions' `xcode-27` runners, as now. No new dependency, service or secret.
- The Mac VMs `utm-mac-1` and `utm-mac-2` for building and running the app and UI tests before pushing.
- `actionlint` and `shellcheck` on the Linux VM.

## Integration Strategy

- **Order**: after PR #157 and the parallel-worker follow-up if they merge first; otherwise this plan's branch rebases onto them. They and this plan change `ci.yml` and `guest-run.sh`.
- **Open PRs with UI tests**: they keep passing unrenamed. Each adopts the prefix for its evidence tests when it rebases, which also takes those tests out of everyone else's gate.
- **Active plans** (19, 21 to 24, 29 to 31, 36 to 41): their text about CI evidence is not edited here. The hooks and CLAUDE.md carry the rule their execution reads.
- **One PR** for the plan's implementation, as the repository's conventions ask; the nightly path is checked after merge.

## Notes

- **Estimate behind criterion 8**: per push with no UI test class change, the review's medians give 85 runner-minutes now; without the iPad job, 52 (macOS 18.6 and iPhone 33.5); without evidence tests (about 11 min on iPhone and 5 on macOS in the sampled logs), about 37. The target of 45 leaves room for classification moving some candidates back into the gate. A `main` push run already has no iPad job, so the first `main` run after merge is compared with 52.
- **Cleanup floor**: the scope approved by the user named a 3-day age rule. A read-only check of the guests while writing the plan showed 39 checkouts made within 26 hours on `utm-mac-1` and 12 GiB free, so an age rule alone would not have removed anything yet. The free-space floor is added for that reason and is the one item beyond the approved wording.
- **In-place appearance**: the work order named `XCUIDevice.shared.appearance` for iOS and an app-side hook for macOS. macOS needs the app-side hook anyway, and the same hook on iOS forces the colour scheme exactly as the launch argument does today and leaves no simulator-wide setting behind, so the plan uses it on both and keeps `XCUIDevice` as the iOS fallback.
- **"77"**: PR #77 is closed (parallel simulators were slower on the hosted runner). The plan reads the user's "77" as its follow-up, parallel workers on the Mac VMs, and leaves that to the other agent.
- **Not verified in the review and not relied on here**: whether UI tests record screen video by default, and how many failed jobs were flakes.
- 2026-12-05: Plan created from the CI and Mac VM speed review and the user's answers above.
- 2026-12-05: Refined (st-refine-plan, interactive; the user confirmed the fixes together). Gave scheduled and manual runs their own concurrency group; limited in-place switching to the colour scheme and kept larger text on its launch argument; moved the nightly issue to its own job, for scheduled and manual runs; closed the cleanup race with a mark at sync time and a one-hour guard; moved the runner-minute measurement to the first `main` run after merge; limited the "ran no tests" check to the iPad job; set one limit for both simulator jobs; added the label's creation, the hung-test check on a Mac VM, and the open-sheet fallback.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### Dependency Diagram

```mermaid
graph TD
    001[Task 001: In-place appearance switch] --> 002[Task 002: Mark and merge evidence tests]
    003[Task 003: UI test selection script] --> 004[Task 004: CI workflow]
    003 --> 005[Task 005: Mac VM cleanup and build preset]
    002 --> 006[Task 006: Docs and hooks]
    004 --> 006
    005 --> 006
```

### ✅ Phase 1: Foundations
**Parallel Tasks:**
- ✔️ Task 001: In-place colour scheme switch for UI tests
- ✔️ Task 003: UI test selection script

### ✅ Phase 2: Tests, CI and VMs
**Parallel Tasks:**
- ✔️ Task 002: Mark evidence tests and merge colour-scheme relaunches (depends on: 001)
- ✔️ Task 004: CI workflow (depends on: 003)
- ✔️ Task 005: Mac VM cleanup, build preset and evidence option (depends on: 003)

### ✅ Phase 3: Documentation
**Parallel Tasks:**
- ✔️ Task 006: Documentation and hooks (depends on: 002, 004, 005)

### Post-phase Actions

### Execution Summary
- Total Phases: 3
- Total Tasks: 6

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-05

### Results
- `.github/scripts/ui-test-selection.sh` picks each job's UI tests: gate tests plus the selected classes' `testEvidence…` tests on macOS and iPhone, and the iPad list's entries for the selected classes on iPad (the list's only copy).
- `ci.yml`: `changes` outputs the selection (PR files, `ui-evidence` label, `none` on main, `all` nightly and manual); the iPad job runs only when selected; build, warnings check, then tests on every Apple job (macOS split into `build-for-testing` and `test-without-building`); `timeout-minutes` on every job; XCTest allowances (300 s, 600 s max); a 04:00 UTC schedule and `workflow_dispatch` in their own concurrency group, composed with #157's `main` group; a `report` job with `issues: write` only there. The `ui-evidence` label was created.
- App: `UITestAppearance` switches the forced colour scheme on a Darwin notification under `-ui-testing`; `setAppearance(_:in:)` in `UITestSupport.swift`.
- 14 evidence tests named `testEvidence…` (rename list in task 2); Siri's long-name light and dark screenshots on macOS now take one launch.
- Mac VMs: cleanup under the lock (3-day age, 25 GiB floor, one-hour guard, DerivedData, simulators), a `build` preset, `--evidence`, allowances, and the warnings check before tests.
- Hooks, CLAUDE.md, README and `docs/mac-vm.md` describe the rules.

### Noteworthy Events
- Review gate JSON line, verbatim: `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. ...","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. ..."}` (the full detail: the reviewer harness could not write its readiness file; codex, cursor-agent, gemini, copilot and opencode are not installed).
- Independent review (fresh subagent) instead. Fixed: (1) the scan camera's states were only checked by an evidence test, so the light half is back in the gate; (2) the iOS dark camera screenshots would have been light (open sheet keeps its scheme), so the dark half launches dark; (3) cleanup could remove a checkout mid-sync, so `run.sh` marks it before syncing; (4) a failing selection script was swallowed, so the step now fails; (5) an unreadable label list counted as no label, so it now counts as `ui-evidence`; (6) the report job's comment was wrong. Ignored: (6b) restricting the report to `main`, because the plan's post-merge check opens the issue from a scratch branch, and the comment records the branch; (7) simulator cleanup is tied to the two preset device names: the presets prefer those exact names, and a fallback device losing its data costs one cold boot.
- Tasks 3 to 6 (scripts, workflow, VM scripts, docs) were executed by the orchestrator rather than dispatched, because they share `ci.yml` and the VM scripts with the in-flight PRs #157, #181 and #185, and were checked together. Tasks 1 and 2 were dispatched to subagents.
- XCTest's allowance was confirmed on the VMs with a temporary hanging test (allowance 60 s): failed after 90 s on macOS and 102 s on iPhone; the iPhone result bundle had a spindump attachment. The macOS bundle was overwritten before its attachments were read, so a spindump on macOS is unconfirmed (the #151 watchdog still covers macOS).
- On iOS an open sheet keeps its colour scheme after an in-place switch, so tests switch before presenting a sheet. The `XCUIDevice.shared.appearance` fallback was tried and did not help.
- The first live floor cleanup on utm-mac-2 removed 7 checkouts and their DerivedData (23 to 25 GiB free).

### Necessary follow-ups
- After merge: the manual runs in Self Validation steps 9 and 10 (first `main` run's minutes, a manual full run on `main`, the scratch-branch issue check).
- Open PRs that add UI tests should rename their evidence tests to `testEvidence…`.
