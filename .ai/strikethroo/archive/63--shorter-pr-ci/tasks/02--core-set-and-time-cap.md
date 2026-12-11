---
id: 2
group: "selection-script"
dependencies: [1]
status: "completed"
created: 2026-12-10
skills:
  - shell-scripting
complexity_score: 6
complexity_notes: "One script and its fixture test, but several interacting rules (core tier, cap, map order, shard rule). Kept as one task because they all live in resolve/compute_run and share the fixture."
execution_profile: "standard-implementation"
---
# Core set, time cap and shard rule in the selection script

## Objective
Change `.github/scripts/ui-test-selection.sh` so a PR's narrow run is: unit tests, `SmokeTests`, changed test classes, the core set when any path resolves to `core`, then mapped classes in map order up to a budget, with the rest deferred and printed on stderr. Only `UITestSupport.swift`, `all`, and `none`/no paths still run every gate test. Extend the fixture test to pin it.

## Skills Required
Portable bash (3.2), awk.

## Acceptance Criteria
- [ ] Map values: `smoke`, `core`, `all`, or class lists. The core set (`SmokeTests LoggingFlowTests AddFoodTests TodayTests`) is defined once in the script.
- [ ] Every `all` line becomes `core` except `HealthTrackerUITests/UITestSupport.swift all`; an unmapped path resolves to `core` (the rule text says so). So `Packages/HealthStore/`, `HealthTracker/App/` (after its file entries), `Shared/`, `Sections/`, `Inspector/`, `Settings/`, `Today/`, `project.yml`, `Config/`, `.github/workflows/`, `.github/actions/` and the remaining `.github/scripts/` go to `core`.
- [ ] Map files go to `smoke`: `.github/scripts/ui-test-selection.sh`, `.github/scripts/test-ui-test-selection.sh`, `.github/scripts/ui-test-durations.sh`, `.github/scripts/ui-test-durations.txt` (task 3 adds the quarantine list and the wrapper). `.github/workflows/pr-title.yml` and `.github/workflows/release-please.yml` go to `smoke` (docs-only; task 4 adds them to the workflow's skip regex). File entries precede their folder entries.
- [ ] Class groups (`log`, `foods`, `scan`, `recipes`, `health`) and map lines reordered so a folder's own classes come first (e.g. `log` starts `LoggingFlowTests QuickLoggingTests EmptyMealsTests AddFoodTests ...`; `foods` starts with the Foods-screen classes). Each group still names exactly the same set of classes as before (a fixture case checks this against a literal sorted list).
- [ ] Cap: constant `cap_seconds=450` beside `shard_threshold`, in durations-table seconds. Always-run: unit tests, SmokeTests, classes named as words or by changed test file (with their evidence as now), the core set when any path is `core`. Then the mapped classes of each changed path in map order (paths in the order given), each added if its table seconds (gate, plus evidence if evidence-selected; a class the table lacks costs `unknown_seconds`) fit the remaining budget, else deferred; the fill continues to later, smaller classes. Always-run classes count against the budget but are never dropped. stderr keeps the `ui-test-selection: narrow: ...` line and adds `ui-test-selection: deferred (over the 450 s cap): A B` when any class is deferred.
- [ ] `--shard-count` prints 2 only when the run is every gate test (full mode) and its estimate reaches `shard_threshold`; a narrow run always prints 1.
- [ ] `--check` warns (doesn't fail) for a declared class the durations table doesn't list.
- [ ] Outputs keep the shape CI and `scripts/mac-vm/guest-run.sh` parse: `-only-testing:`/`-skip-testing:` lines on stdout; the stderr rule starts `narrow:` or `every gate test:`. `gate-only`, `ipad` and `--shard K/N` keep their behaviour.
- [ ] Fixture cases in `.github/scripts/test-ui-test-selection.sh`: core resolution, a HealthStore path to core, an unmapped path to core, UITestSupport.swift to every gate test, the cap with its deferral list and order (e.g. a `HealthTracker/Log/` file), always-run classes exceeding the budget, shard count 1 for narrow and 2 for full, map group sets unchanged, map files to smoke. Existing cases updated where they relied on the `all` fallback.
- [ ] Verification: `bash .github/scripts/test-ui-test-selection.sh` passes, `.github/scripts/ui-test-selection.sh --check` exits 0, `shellcheck .github/scripts/ui-test-selection.sh .github/scripts/test-ui-test-selection.sh` is clean.
- [ ] Replay: for the last 60 merged PRs (per-PR `gh api repos/deviantintegral/healthtracker/pulls/N/files --paginate --jq '.[].filename, (.[].previous_filename // empty)'`), run `ui-test-selection.sh ios FILES` and `--shard-count FILES` and save a table (PR, rule, classes, deferred, estimate) to `/tmp/plan63-replay.txt` for the PR body. Expected: only PRs touching UITestSupport.swift run every gate test; none needs 2 shards. Skip docs-only PRs in the table but count them.

## Technical Requirements
bash 3.2 compatible (no associative arrays, no `mapfile`, no `${var,,}`); macOS awk/sed compatible.

## Input Dependencies
Task 1's refreshed durations table.

## Output Artifacts
Updated `ui-test-selection.sh` and fixture test; `/tmp/plan63-replay.txt`.

## Implementation Notes
<details>
Read plan 63's "Selection tiers and the time cap" section and the current script fully first. Current flow: `resolve` sets `kind` (classes/smoke/all); `compute_run` returns full mode at the first `all` path, else builds `run`. Change: `resolve` gets kind `core`; `compute_run` collects always-run classes and an ordered, de-duplicated list of mapped candidate classes (first occurrence wins), and sets `need_core`; full mode only for kind `all` (UITestSupport.swift), `$all`, or no paths. Then apply the cap with an awk pass over the durations table (reuse the table-reading awk from `shard_plan`). The final `run` keeps SmokeTests first and the rest sorted as now; the order matters only for the fill. Keep `details` per path. Update the header comment to describe core, the cap and the shard rule. Plan 66 will add a class-list map line; plain class lists must keep working.

Tests ("write a few tests, mostly integration"): write tests for custom logic, critical workflows and edge cases; don't test trivial things or third-party functionality; combine related scenarios.

Don't commit; the coordinator commits. Don't touch ci.yml (tasks 4 and 5) or add the quarantine list (task 3).
</details>
