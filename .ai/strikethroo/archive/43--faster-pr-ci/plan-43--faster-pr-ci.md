---
id: 43
summary: "Faster PR CI: on pull requests, run only the gate UI test classes a PR's changed files reach (with a fail-safe full run for shared code and an always-run smoke set), and run the Apple jobs only on PRs that are ready for review, so drafts and in-progress pushes stop holding macOS runners"
created: 2026-12-06
---

# Plan: Faster PR CI

## Original Work Order

> The user's main goal is fast CI and Mac VM work, so more gets done. They approved two changes as one plan:
>
> 1. **Run only the UI tests a PR touches.** On PRs, select the gate (non-evidence) UI test classes for iPhone and macOS by what the PR changes. Plan 42 already does this for evidence tests and the iPad job. The full suite keeps running nightly and on pushes to main, and the existing nightly full run reports failures by opening or updating a "Full CI run failed" issue.
> 2. **Hold fewer macOS runners per PR.** Stop drafts and pushes that are still in progress from occupying the roughly 3 concurrent macOS runners. Candidates, for the plan to weigh:
>    - run the Apple jobs only when the PR is ready (not draft), or when a label is present;
>    - cancel superseded runs more aggressively;
>    - skip the Apple jobs when the Mac VM has already passed. If you consider this, note that a VM result can't be trusted by CI, so be careful.
>
>    Recommend one option and list the others.
>
> Facts to build on (measured 2026-12-06):
>
> - Jobs per PR run: iPhone takes 42–55 min (49–55 in most recent runs) and is the critical path. macOS takes 21–28 min, iPad 10–16 min, and HealthCore on Linux about 1.5 min.
> - Queueing: queue waits for macOS runners were often 30–60 min with about 5 plan PRs open. Each PR uses 2–3 macOS jobs.
> - Runner speed varies about 2x between runners. The same iPhone suite took 29 min on a push run and 49 min on a PR run.
> - Runner-minutes: a push uses about 55 (macOS 22.6 + iPhone 32.7), against plan 42's target of 45. Tests added since then account for the gap.
> - The iPhone step limit: 50 min on PR and push runs; 80 for full runs (#203).
> - Post-boot work (#201) cut post-boot CPU by about 64%. One run's iPhone Test step took 42 min. More runs are needed for a baseline, so the plan should re-measure after #201 merges.
> - The macOS GPU freeze (#78) is a runner-host bug; #202's watchdog ends a frozen job in about 7 minutes. Don't plan around fixing it.
> - Constraints: no self-hosted runners; no paid account and no secrets; CI fails on any build warning; lint workflow changes with `actionlint`; one plan, one PR.
>
> The plan must address: how changed files map to UI test classes (a map from view and source files to test classes, a safe fallback that runs everything when a change touches shared code — HealthStore, HealthCore, UITestSupport, project.yml or the workflow itself — whether the map is kept by hand or derived, and a small always-run smoke set such as SmokeTests); how a regression a PR's selection missed is caught (nightly and push to main) and reported; the interaction with the `ui-evidence` label, the `main` ruleset's required checks (skipped jobs must still satisfy them), release-please PRs and the Mac VM presets; success criteria with numbers (median PR wall-clock time and runner-minutes per PR, over N runs before and after); and updates to the README, CLAUDE.md's CI bullet and `docs/mac-vm.md`.
>
> The user isn't in this conversation. For any product or scope decision that can't be settled from these facts, add a row marked **Open — needs user**, with a recommended default and the alternatives.

## Plan Clarifications

The user wasn't available while this plan was written. The row marked **User** was answered by the user on 2026-12-06. Every other decision is settled in the plan, with its reason, and listed here so it can be challenged.

| Question | Answer |
| --- | --- |
| **User** (2026-12-06). Should a change to `Packages/HealthCore` or `Packages/HealthStore` make a PR run every gate test? Over the last 31 app-changing commits on `main`, 13 touched one of them, and with the fallback list as worded (HealthCore, HealthStore, UITestSupport, `project.yml`, the workflow), 29 of the 31 would have run every gate test, so part 1 would save almost nothing on plan PRs. | **HealthStore only** (the recommended default). A change to `Packages/HealthStore` runs every gate test; a change to `Packages/HealthCore` doesn't. HealthCore is Foundation-only and fully tested on Linux in every run; it reaches the UI only through app files, which the map covers, and the smoke set plus `main`'s full gate run catch the rest. HealthStore (SwiftData models, migrations, seeds' persistence) can break any screen and stays in the fallback. **Alternatives not chosen:** (a) as worded: both run everything (safest, smallest saving); (b) neither runs everything: both select only the smoke set plus whatever else the PR changes (largest saving, more reliance on `main` and nightly). Measured over the same 31 commits, taking both packages and the per-feature seed files out of the fallback leaves 22 of 31 full runs, so the larger saving comes from part 2 either way. |
| Which part-2 option? (settled) | **Run the Apple jobs only on PRs that are ready for review.** Drafts run `changes` and `linux` only. See "Ready-for-review gating" for why, and for the options not chosen. |
| Keep the map by hand or derive it? (settled) | **By hand, in the selection script, at folder level with file overrides, failing safe.** A path the map doesn't name runs every gate test. Deriving it (from accessibility identifiers or seed flags shared between views and tests) was rejected: identifiers are built at run time and shared helpers reach many screens, so a derived map would under-select silently, which is the unsafe direction. |
| Should a mapped app change also select that class's evidence tests? (settled) | **No.** Plan 42's evidence rule stays as is (evidence for changed test-class files, or every evidence test with `ui-evidence`). This plan is about the gate; widening evidence would add runner-minutes the user didn't ask for. |
| Who catches what a PR's selection missed, and how is it reported? (settled) | Every push to `main` runs every gate test (as now), and the nightly run runs everything (as now). The existing `report` job also runs for failed `main` push runs and opens or comments on the same "Full CI run failed" issue, naming the event. Without that, a `main` failure is only a red commit nobody is told about. `main` push runs are trusted code, so giving that one job `issues: write` there keeps plan 42's rule that pull request runs never get it. |
| What do drafts run? (settled) | `changes` and `linux` (about 1.5 min, so HealthCore feedback stays immediate). The Apple jobs are skipped and `HealthTracker (iOS Simulator + macOS)` passes as skipped, as for docs-only PRs. A draft can't be merged, so that green check can't let untested code in; marking the PR ready starts a run that replaces it. |
| Is a new label needed for "run everything on this PR"? (settled) | No. `ui-evidence` already selects everything (all gate tests, every evidence test, the full iPad list). The docs say it doubles as the override. A draft with the label still runs no Apple jobs: ready-for-review is the only switch. |
| What does the Mac VM do? (settled) | `macos` and `ios` keep running every gate test by default and gain an option that selects as a PR would, from the branch's changes against `origin/main` (committed, uncommitted and untracked), computed by `run.sh` on the host because the guest's copy has no `.git`. CLAUDE.md points agents at that option instead of hand-picked `-only-testing:`. |
| Backwards compatibility? (settled) | Not needed beyond what already exists: the required check's name, the `ui-media` artifact layout, the `ui-evidence` label and plan 42's evidence rule stay. Open PRs opened as non-drafts keep running the Apple jobs on every push, exactly as today. |

## Executive Summary

A PR's Apple jobs take about 75–80 runner-minutes per run (iPhone 49–55, macOS 21–28), and the iPhone job is the critical path. With about five plan PRs open, the roughly three macOS jobs GitHub runs at once are full, so new runs wait 30–60 minutes before they start. Two things drive that: every PR run executes every gate UI test, however small the change, and every push, including drafts and work in progress that will be pushed again within minutes, starts a full set of Apple jobs.

This plan attacks both. First, on pull requests the iPhone and macOS jobs run the unit tests, an always-run smoke set and only the gate UI test classes the PR's changed files reach, using a hand-kept map from app folders and files to test classes in the existing selection script. Anything the map doesn't name, and any shared code (HealthStore, UITestSupport, the app shell, `project.yml`, the workflow and its scripts), runs every gate test, so a gap costs time, never coverage. Pushes to `main` keep running every gate test and the nightly run keeps running everything; a failure in either opens or updates the "Full CI run failed" issue. Second, the Apple jobs run only on PRs that are ready for review. Agents open PRs as drafts while they iterate (checking on the Mac VMs first) and mark them ready when the work is done, which starts the one CI run that matters.

The approach reuses what plan 42 built: one selection script for CI and the VMs, a required check that treats skipped jobs as passed, and the nightly run and its issue. The saving from part 1 depends on how often PRs touch shared code: over the last 31 app commits, most would still have run every gate test, so the plan measures it rather than promising it. Part 2 applies to every agent PR. Success is measured over 10 PR runs before and 10 after, on runner-minutes per run, Apple runs per PR and wall-clock time.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Every PR run executes every gate UI test on iPhone and macOS (iPhone 49–55 min, macOS 21–28 min). | PR runs execute the unit tests, the smoke set and the gate classes the PR's changed files reach. Shared or unmapped changes still run every gate test. | The iPhone job is the critical path; most PRs change one or two features. |
| `ui-test-selection.sh` takes only changed UI test files (for evidence and iPad). | It also takes the PR's other changed files and maps them to gate classes, with one hand-kept map and a fail-safe "everything" for shared and unmapped paths. | One place decides, for CI and the VMs alike. |
| Every push to a PR, draft or not, starts the Apple jobs; a newer push cancels the older run, after it has already held runners. | Draft PRs run `changes` and `linux` only. Marking a PR ready starts the Apple jobs; converting it back to draft cancels them. | Drafts and work in progress stop taking the three shared macOS runners. |
| Agents open PRs ready for review as soon as they push. | Agents open PRs as drafts, verify on the Mac VMs, and mark the PR ready once its pushes are done (at once if no VM is available). | The switch only helps if PRs start as drafts. |
| A failed `main` push run is a red commit; only scheduled and manual runs report to the issue. | A failed `main` push run also opens or updates "Full CI run failed". | `main` is now where a regression the PR selection missed shows up first. |
| VM presets run every gate test, or hand-picked `-only-testing:`. | VM `macos` and `ios` presets can select as a PR would, from the branch's changes. | Same selection before and after the push, without hand-picking. |
| Plan 42's target of 45 runner-minutes per push is missed (about 55 now). | Re-measured after #201, and compared over 10 PR runs before and 10 after. | The baseline moved with #201; numbers must come from runs, not estimates. |

### Background

- **What already exists** (plan 42, #157, #201, #202, #203): `changes` decides docs-only skips and a `selection` (`all`, `none` or changed UI test files); `ui-test-selection.sh` turns it into `-skip-testing:` for unselected evidence tests (macOS and iPhone) and `-only-testing:` for the iPad list; `apple` is the required check and passes when the Apple jobs passed or were skipped; the nightly 04:00 UTC run and manual runs select `all` in their own concurrency group and report through the `report` job; PR runs use `cancel-in-progress`; `main` runs one at a time and keeps only the newest waiting push.
- **Required checks** in the `main` ruleset: `HealthCore (Linux)`, `HealthTracker (iOS Simulator + macOS)` and `Conventional commit title`. Strict mode is off.
- **UI tests**: 20 test classes with about 83 tests, 18 of them evidence tests. The scheme runs the unit tests (`HealthTrackerTests`) and the UI tests in one `test-without-building`. `SmokeTests` launches the app and visits every section in one test.
- **How often shared code changes**: the last 31 commits on `main` that weren't docs-only were classified by path. 29 touched something in the fallback list as worded (13 HealthCore or HealthStore, 6 `UITestSupport.swift`, 10 the app shell in `HealthTracker/App/`, 13 `.github/`). Taking HealthCore, HealthStore and the per-feature seed files out of the fallback leaves 22. Part 1 helps narrow feature PRs and fixes; it won't shorten a plan PR that adds a UI test helper or changes the workflow.
- **Release-please PRs** are created with `GITHUB_TOKEN` and get no CI run; they are merged with `--admin`. Nothing here changes that.
- **Runner speed** varies about 2x, so comparisons use medians over 10 runs, not single runs.
- **Out of scope**: self-hosted runners, paid runners, secrets; fixing the macOS GPU freeze (#78); changing the evidence rule, the iPad list or the nightly schedule; time limits (they already fit a narrower run).

## Architectural Approach

```mermaid
flowchart TD
    E[pull_request: opened, synchronize, reopened, ready_for_review, converted_to_draft] --> C[changes job]
    C --> L[linux job: always]
    C --> D{draft?}
    D -->|yes| K[Apple jobs skipped: required check passes, draft can't merge]
    D -->|no| S[ui-test-selection.sh with the PR's changed files]
    S --> F{shared or unmapped path, or ui-evidence label?}
    F -->|yes| G[every gate test, plus evidence as plan 42]
    F -->|no| N[unit tests + smoke set + mapped gate classes, plus evidence as plan 42]
    G --> A[apple: required check]
    N --> A
    K --> A
    P[push to main] --> G2[every gate test]
    Q[nightly or manual] --> G3[everything]
    G2 --> R{failed?}
    G3 --> R
    R -->|yes| I[report job: open or update 'Full CI run failed']
```

### Gate test selection by changed files

**Objective**: a PR's macOS and iPhone jobs run the gate tests its changes can affect, and everything when that can't be told safely.

- **Inputs**: the PR's changed files over the whole PR (the list `changes` already reads), including deleted and renamed paths. Docs-only detection is unchanged.
- **Always run** on every PR run: the unit test target and the smoke set, which is `SmokeTests` alone. It launches the app on every platform and reaches every section, so a launch crash or a broken section is caught in one test. Adding more classes to the smoke set is left until a missed regression shows the need.
- **Mapped classes**: each changed path is looked up in a hand-kept map in `ui-test-selection.sh` (its only copy, like the iPad list). The map is by app folder (for example `HealthTracker/Trends/` to `TrendsTests`; `HealthTracker/Scanning/` to the scan and barcode classes), with file-level entries where a folder is shared, such as `HealthTracker/App/UITestSeed+Trends.swift`. Package entries cover the packages one feature uses (LabelScanning, HealthIntents, HealthSync). A changed `HealthTrackerUITests/<Class>.swift` selects that class's gate tests, as it already selects its evidence. The initial map is built by reading each test class (the sections it visits and the seed flags it launches with), not from names.
- **No UI test**: some paths map to the smoke set only: `Packages/HealthCore/` (tested on Linux in every run; its UI effects come through app files, which the map covers), `HealthTrackerTests/` (the unit tests always run), `HealthTrackerWatch/` and `HealthTracker/Watch/` (no UI test reaches the watch; the iPhone build still compiles it).
- **Fallback to every gate test**: any changed path the map doesn't name, and the shared paths: `Packages/HealthStore` (not `Packages/HealthCore`: see Plan Clarifications), `HealthTrackerUITests/UITestSupport.swift`, the app shell (`HealthTracker/App/` files without a file-level entry, `HealthTracker/Shared/`, `HealthTracker/Sections/`, `HealthTracker/Inspector/`), `project.yml`, `Config/`, `.github/workflows/ci.yml`, `.github/actions/` and `.github/scripts/`. A missing or unreadable file list already means `all`, and stays so.
- **Evidence and iPad**: unchanged. Evidence tests run for changed test-class files, or all with `ui-evidence`; the iPad job runs the iPad list's entries for changed test-class files. Within a selected class, only gate tests are added; unselected evidence tests stay skipped.
- **Output**: for a narrow selection the script prints `-only-testing:` for the unit test target, the smoke set and the selected classes, plus the evidence skips; for a fallback it prints what it prints today. The job logs which rule chose the selection (which path forced the fallback, or which classes were mapped), so a reviewer can see why a run was narrow or full.
- **Keeping the map honest**: the script gains a check mode that fails when a map entry names a class or folder that doesn't exist, and warns about app folders with no entry (they fall back safely, but cost time). `changes` runs it on every PR, so a rename that breaks the map is seen in the PR that makes it. A new test class needs no map entry to be safe: it runs when its file changes, on every `main` push and nightly.

### Ready-for-review gating

**Objective**: drafts and work in progress stop holding macOS runners.

- The workflow's `pull_request` trigger lists `ready_for_review` and `converted_to_draft` along with the default types. `changes` outputs whether the PR is a draft; the `macos` and `simulator` jobs run only when it isn't. `linux` still runs on drafts.
- **Required checks**: on a draft, the Apple jobs are skipped, so `apple` passes as it does for a docs-only PR, and writes "Apple jobs not run: draft PR" to its summary so the green check isn't mistaken for a test pass. A draft can't be merged (GitHub refuses it, even with `--admin`). Marking it ready starts a new run whose `apple` check replaces the draft's on the same commit, and merge waits for it.
- **Converting back to draft** starts a run in the same concurrency group, which cancels the Apple jobs in progress.
- **Agent workflow**: CLAUDE.md's PR rules say to open PRs as drafts, push and check on the Mac VMs while iterating, and mark the PR ready (`gh pr ready`) when the plan or fix is complete; when `run.sh` exits 75 (no VM), mark it ready at once so CI does the checking. A PR opened ready behaves exactly as today.

Options weighed and not chosen:

- **A label to run the Apple jobs**: same effect as drafts, but a missing label silently means "never tested", and labels don't start runs, so every PR would need a label and a re-run. Draft status is built into GitHub, blocks merging by itself, and starts a run when it changes.
- **Cancel superseded runs more aggressively**: PR runs already cancel in progress. The remaining waste is the minutes a run spends before the next push cancels it; a debounce (`changes` waiting a few minutes before the Apple jobs start) would trim that, but it delays every run, including the final one, and doesn't help a draft that sits for an hour between pushes. It can be added later if measurements show many cancelled Apple jobs on ready PRs.
- **Skip the Apple jobs when the Mac VM passed**: rejected. CI can't trust the VM's result: posting it would need a token with write access living on the VM (the repository uses no secrets), the VM tests the synced working tree, which can include uncommitted changes, not the commit, and it runs on a different machine and simulator set. A forged or stale status could merge untested code. The VMs stay a pre-push check.

### Catching what a PR's selection missed

**Objective**: a regression in a class a PR didn't select is found within one `main` run, and reported.

- Every push to `main` runs every gate test (selection `none`, unchanged), and the nightly run runs everything (unchanged). Because `main` keeps only the newest waiting push, a regression may be found on a later commit than the one that caused it; the issue comment names the run and its commit range is in the run.
- The `report` job also runs for `push` events on `main`. On failure it opens or comments on the same "Full CI run failed" issue, with the event, the commit and the failed jobs. Only that job gets `issues: write`, and only for `main` push, scheduled and manual runs; pull request runs never get it.
- The fix's PR closes the issue, as today. If missed regressions turn out to be frequent, the map or the smoke set is widened; the measurements below show whether that happens.

### Mac VM presets

**Objective**: the VMs select as CI does, so an agent runs the same tests before the push that the PR will run after it.

- `run.sh macos` and `run.sh ios` gain an option that computes the branch's changed files on the host (against the merge base with `origin/main`, plus uncommitted and untracked files) and passes them to `guest-run.sh`, which hands them to `ui-test-selection.sh` exactly as `changes` does. The guest's copy has no `.git`, so the host must compute the list.
- Without the option, the presets run every gate test (as now); `--evidence` and explicit `-only-testing:` keep their meaning.

### Measurement

**Objective**: numbers from runs, not estimates.

- One documented `gh api` query (recorded in the plan's PR so it can be repeated exactly) collects, per PR run: queue wait and duration of each Apple job, runner-minutes (the sum of the `macos` and `simulator` job durations), wall-clock from the run's creation to `apple`'s completion, and whether the selection was narrow or full (from the `changes` log). Per PR: the number of runs that started Apple jobs.
- **Before**: the 10 most recent PR runs on app-changing PRs that completed after #201 merged (commit `ffa79da`). If fewer than 10 exist when the plan executes, the baseline uses every one available (at least 5) and says how many.
- **After**: the first 10 such PR runs after this plan merges, split into narrow and full selections.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **The map under-selects, and a PR merges a regression in a class it didn't run**.
    - **Mitigation**: unmapped paths and shared code run everything; the smoke set reaches every section; the next `main` push runs every gate test and reports to the issue; the map's check catches stale entries.
- **Skipped Apple jobs on a draft look like a pass**.
    - **Mitigation**: drafts can't merge; `apple` says why it passed in its summary; ready-for-review starts a real run that replaces the check.
- **`-only-testing:` for the unit test target and selected classes, combined with evidence skips, behaves differently from the current skip-only selection** (for example a class compiled only on iOS).
    - **Mitigation**: `xcodebuild` ignores names a platform doesn't compile, as plan 42 found for skips; the macOS and iPhone jobs fail if a narrow selection ran no test, as the iPad job already does; checked on a Mac VM before the workflow relies on it.
- **A `main` push failure from runner flakiness opens noisy issues**.
    - **Mitigation**: one issue is reused and commented on, as for the nightly run; iOS tests already retry once.
</details>

<details>
<summary>Implementation Risks</summary>

- **Agents keep opening PRs ready for review out of habit**: part 2 then saves nothing, though nothing breaks.
    - **Mitigation**: CLAUDE.md's PR rules and the README say to open drafts; the before and after runs-per-PR numbers show whether it took.
- **The plan's own PR changes `ci.yml` and the selection script, so its runs fall back to everything** and can't show a narrow run.
    - **Mitigation**: a scratch PR that changes one mapped app file shows the narrow path and is then closed; the savings are measured on later PRs.
- **The push-to-main reporting path can't be triggered on purpose without breaking `main`**.
    - **Mitigation**: it shares its steps with the scheduled path, which plan 42's scratch-branch manual run already exercises; the condition is checked with `actionlint` and by reading the first `main` run's `report` job (skipped on success, with its condition visible).
- **Open PRs rebase onto a changed `ci.yml`**.
    - **Mitigation**: the changes are additive (trigger types, one job condition, the selection input); nothing they rely on is renamed.
</details>

## Success Criteria

### Primary Success Criteria

1. A draft PR's run starts no `macos` or `simulator` job, `HealthCore (Linux)` runs, and `HealthTracker (iOS Simulator + macOS)` passes with a "draft" note. Marking it ready starts the Apple jobs; converting it back to draft cancels them.
2. A PR that changes only files in one mapped app folder runs, on macOS and iPhone, the unit tests, `SmokeTests` and that folder's mapped classes, and no other gate class. A PR touching any fallback path, or carrying `ui-evidence`, runs every gate test (the same tests as today's PR runs).
3. The selection script's check mode passes on `main`, fails on a map entry naming a missing class, and every table case in Self Validation gives the expected output.
4. A failed `main` push run opens or comments on "Full CI run failed"; pull request runs never get `issues: write`.
5. Measured over 10 PR runs before and 10 after (see Measurement):
    - median runner-minutes per narrow PR run at most 60% of the baseline median (about 46 of about 77), and full PR runs within 10% of the baseline (no hidden change in what they run);
    - median iPhone job duration on narrow PR runs at most 30 minutes;
    - median number of runs that start Apple jobs per merged agent PR at most 2, and at most half the baseline;
    - median wall-clock from run creation to `apple` completion at most 70% of the baseline median, with the macOS queue wait reported alongside.
6. `run.sh ios` with the new option, on a branch that changes one mapped folder, runs the same tests CI's PR run selects.
7. The README, CLAUDE.md and `docs/mac-vm.md` describe the selection, the draft rule and the VM option.

## Self Validation

1. Run `actionlint` on the workflows and `shellcheck` on every changed script.
2. On the Linux VM, run the selection script for macOS, iPhone and iPad with: no changed files; one file in each mapped folder; a deleted mapped file; a renamed file; an unmapped app folder; each fallback path; a changed test-class file; `HealthTrackerWatch/` only; `HealthTrackerTests/` only; `Packages/HealthCore/` only (smoke set); `Packages/HealthStore/` only (every gate test); `all`. Check each output against the map and the tests in `HealthTrackerUITests/`, and that every fallback output equals today's output for the same evidence selection.
3. Run the script's check mode on the tree (passes), then with a map entry naming a missing class (fails), then with a new app folder (warns).
4. Collect the baseline with the measurement query and record it, with N and the run IDs, in the plan's PR before the workflow change is pushed.
5. On a Mac VM, run `run.sh ios` and `run.sh macos` with the new option on a branch that changes one file in `HealthTracker/Trends/`; confirm from the log that only the unit tests, `SmokeTests` and the mapped classes ran, and that a narrow selection that ran no test fails.
6. Open the plan's PR as a draft and confirm from its run that only `changes` and `linux` ran and the required check passed with the draft note. Mark it ready and confirm the Apple jobs start (a full selection, because the PR changes `ci.yml`). Convert it to draft while they run and confirm they are cancelled; then mark it ready again.
7. Open a scratch PR (not draft) from the plan's branch that changes one comment in a `HealthTracker/Trends/` file; confirm from the `changes` and test logs that the narrow selection ran and the required check passed. Close it and delete its branch.
8. After merge, read the first `main` push run: every gate test ran, and the `report` job was skipped on success with the push condition in place.
9. After 10 PR runs post-merge, re-run the measurement query and report before and after against criterion 5 on the plan's PR (or a follow-up issue if the PR is merged).
10. Read the README, CLAUDE.md and `docs/mac-vm.md` against the merged workflow.

This plan changes no screen, so `POST_PLAN`'s UI evidence items don't apply.

## Documentation

This plan needs documentation updates (and changes to CLAUDE.md, this repository's AGENTS.md equivalent):

- **README, "CI" and "UI test selection"**: the selection table gains the gate column's PR rule (mapped classes plus smoke, everything for shared or unmapped paths), the map's place and its check, the draft rule, `ui-evidence` as the "run everything" override, and the `report` job's push-to-main path. The sentence that the Apple jobs run on every PR changes accordingly.
- **CLAUDE.md**: the UI tests bullet ("runs on every push" becomes "runs on every push to `main`, nightly, and on PRs whose changes reach its class"); the CI bullet (gate selection, fallback, draft PRs skip the Apple jobs, `main` failures report to the issue); the Mac VM bullet (the new preset option replaces hand-picked `-only-testing:` for app changes); the PR rules (open PRs as drafts, mark ready when done or when no VM is available).
- **`docs/mac-vm.md`**: the new option on `macos` and `ios`, and that it selects as a PR run would.
- **`.ai/strikethroo/config/hooks/POST_PLAN.md`**: its sentence about which classes CI runs for evidence stays true; no change unless it states that every gate test runs on PRs.

## Resource Requirements

### Development Skills

- GitHub Actions: `pull_request` activity types, draft state in conditions, job outputs, skipped jobs under required checks, per-job permissions.
- `xcodebuild` test selection (`-only-testing:` with `-skip-testing:`), bash 3.2 on the guests.
- Reading the UI test classes to build the map.

### Technical Infrastructure

- GitHub-hosted `xcode-27` runners, as now. No new dependency, service, secret or label.
- The Mac VMs for checking selections before pushing; `actionlint` and `shellcheck` on the Linux VM; `gh` and `jq` for the measurement query.

## Integration Strategy

- One PR, opened as a draft so its first run shows the draft path.
- Lands after or rebases over open PRs that touch `ci.yml` or the VM scripts; the changes are additive.
- Open plan PRs adopt the draft habit when their agents next read CLAUDE.md; nothing in them needs editing.

## Notes

- **Why one smoke class**: `SmokeTests` is one launch and one test that reaches every section. Adding `LoggingFlowTests` was considered; logging is reached by most feature classes' maps already, and a missed logging regression is caught by the next `main` run.
- **Why `.github/scripts/` falls back entirely**: those scripts run around every test (boot, settle, watchdogs); a narrow run wouldn't exercise a change to them. CI-only PRs are a minority and already run everything today.
- **Limits of part 1**: from the commit classification in Background, most plan PRs will still run every gate test, mainly because they touch `UITestSupport.swift`, the app shell or the workflow. Part 2 applies to every agent PR regardless. The measurement splits narrow and full runs so each part's effect is visible.
- 2026-12-06: Plan created from the work order above, without the user; one open question recorded.
- 2026-12-06: The user answered the open question: HealthStore only. A HealthStore change runs every gate test; a HealthCore change selects the smoke set (plus what the PR's other files reach).

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### Dependency Diagram

```mermaid
graph TD
    001[Task 1: Gate selection map and check mode] --> 002[Task 2: CI workflow gating]
    001 --> 003[Task 3: Mac VM --changed option]
    001 --> 005[Task 5: Baseline and history replay]
    002 --> 004[Task 4: Documentation]
    003 --> 004
```

### ✅ Phase 1: Selection script
**Parallel Tasks:**
- ✔️ Task 1: Gate test selection by changed files, with a check mode

### ✅ Phase 2: Consumers and measurement
**Parallel Tasks:**
- ✔️ Task 2: CI workflow: changed-file selection, draft gating, main-push reporting (depends on: 1)
- ✔️ Task 3: Mac VM presets: select as a PR would (depends on: 1)
- ✔️ Task 5: Baseline measurement and history replay (depends on: 1)

### ✅ Phase 3: Documentation
**Parallel Tasks:**
- ✔️ Task 4: Document the selection, the draft rule and the VM option (depends on: 2, 3)

### Post-phase Actions

### Execution Summary
- Total Phases: 3
- Total Tasks: 5

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-06

### Results
- `.github/scripts/ui-test-selection.sh` maps a PR's changed files to gate UI test classes through a hand-kept map (`gate_map`), with a fail-safe "every gate test" for shared and unmapped paths, `SmokeTests` plus the unit tests always, and a `--check` mode. `.github/scripts/test-ui-test-selection.sh` is its fixture test. Fallback output is byte-identical to the old script's for the same evidence selection, and the iPad output is unchanged.
- `ci.yml`: PRs pass every changed file (and renamed files' old names) as the selection; `ready_for_review` and `converted_to_draft` trigger runs; the Apple jobs skip draft PRs and `apple` notes it; narrow macOS and iPhone runs fail if they ran no test; `report` also reports failed `main` push runs; `changes` runs `--check` and the fixture test.
- `scripts/mac-vm/run.sh macos|ios --changed` selects as a PR would, from the branch's changes computed on the host.
- README, CLAUDE.md and `docs/mac-vm.md` describe the selection, the draft rule and `--changed`.
- Replay over the last 30 app-changing commits on `main`: 27 would have run every gate test and 3 a subset (mostly because they changed `.github/`, HealthStore, `UITestSupport.swift` or the app shell), as the plan predicted. Part 2 (drafts) carries most of the saving.

### Noteworthy Events
- Tasks were routed to `sonnet` sub-agents (tasks 1-4); task 5 (measurement) was run by the coordinator, since its queries needed the shared API budget kept low.
- Coordinator fixes after task 1: a plain word is a class name only if it ends in `Tests` (so `LICENSE` or `Makefile` are paths, not classes), and only `HealthTrackerUITests/*.swift` files select evidence classes.
- No app-changing PR run had completed after #201 (`ffa79da`) when the plan ran, so the baseline is the 10 most recent completed app-changing PR runs before it (see the PR).
- Review gate: `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. ...","action":"continue","codeReview":"Failed; No reviewer performed a certified review. ..."}` (the reviewer can't write its readiness file in this environment; full line in the run log).
- Independent review (fresh sub-agent over `git diff origin/main...HEAD`), acted on:
  - Siri's Spotlight indexing (`Packages/HealthIntents`, `HealthTracker/Siri/`) and the iPhone's watch link (`HealthTracker/Watch/`) run on every save in every test, so they now map to every class that saves foods or entries, not `SiriTests` or smoke only.
  - `HealthTracker/Today/` is every test's landing screen (with seeds `SmokeTests` doesn't use), so it now runs every gate test.
  - Paths are split with globbing off, so a path with a glob character is never expanded.
  - A PR listing 3,000 files or more (the API's limit) runs every UI test.
  - README wording about the "ran no test" check corrected (`SmokeTests` is always in a narrow run, so stale class names are caught by `--check`).
- Not acted on: the map check and fixture test add about 15 s to `changes` before the Apple jobs start (measured on the draft run); kept, because a stale map would under-select silently.

### Necessary follow-ups
- After 10 PR runs post-merge, re-run the measurement query from the PR and report against Success Criterion 5 (on the PR or a follow-up issue).
- Read the first `main` push run after merge: every gate test ran and `report` was skipped on success.
