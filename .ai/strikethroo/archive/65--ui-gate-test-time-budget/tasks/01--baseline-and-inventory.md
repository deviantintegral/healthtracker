---
id: 1
group: "measurement"
dependencies: []
status: "completed"
created: 2026-12-10
skills:
  - shell-scripting
  - xcuitest-logs
complexity_score: 6
complexity_notes: "Two scripts that parse xcodebuild logs and Swift sources; kept together because both describe the same 'before' state and share the log download."
execution_profile: "standard-implementation"
---
# Baseline measurement and coverage inventory

## Objective
Record what "before" means: per-class gate seconds, evidence seconds and launches per platform from a full green run, the time spent in long read runs, and a before inventory of every assertion, element identifier and screenshot name (from the sources and from the run logs). Provide the comparison script the final task reuses, and an empty ledger.

## Skills Required
Shell (`sed`, `awk`, `grep`, bash) and reading `xcodebuild` / XCTest activity logs.

## Acceptance Criteria
- [ ] `.ai/strikethroo/plans/65--ui-gate-test-time-budget/measure-log.sh LOG...` prints, per class: gate seconds, evidence seconds, gate launches, and seconds inside runs of 15+ consecutive element reads with no event between them; plus a total row.
- [ ] `.ai/strikethroo/plans/65--ui-gate-test-time-budget/inventory.sh sources DIR` prints sorted rows `platform<TAB>class<TAB>kind<TAB>value` (kind: assert, id, screenshot; gate and evidence tests kept apart) for `HealthTrackerUITests/`; `inventory.sh run LOG...` prints the same rows from logs (screenshot attachment names, identifiers queried); `inventory.sh compare BEFORE AFTER LEDGER` prints every BEFORE row missing from AFTER and not in the ledger, and exits 1 if there are any.
- [ ] `baseline/` in the plan folder holds: `measure-macos.txt`, `measure-iphone.txt` (both shards), `inventory-sources.tsv` (from `origin/main` at the branch point), `inventory-run.tsv`, and `README.md`-free notes in `baseline/RUNS.txt` naming the run IDs and commits used.
- [ ] `ledger.md` exists in the plan folder with the table header (UI class, test, assertion message; package, suite, test; remaining wiring assertion) and no rows.
- [ ] Running `inventory.sh compare baseline/inventory-sources.tsv baseline/inventory-sources.tsv ledger.md` exits 0; running it with one row deleted from AFTER exits 1 and prints that row.

## Technical Requirements
- Logs: `gh run list --workflow ci.yml --branch main --json databaseId,event,conclusion,headSha` and pick the newest `schedule` or `workflow_dispatch` run whose macOS and both iPhone jobs passed the Test step (the nightly 48470897066 at `d48bdfa` if nothing newer). Download each Apple job's log with `gh api repos/deviantintegral/healthtracker/actions/jobs/JOB_ID/logs > FILE`. Classes that run didn't have (WelcomeTests, SettingsTests, AmountTests, LogDragTests) come from the newest run that ran them; say which in RUNS.txt.
- Keep downloaded logs outside the repo (e.g. `/tmp/plan65/logs/`), never commit them; commit only the derived text outputs.
- Platform for source rows: `all`, `macos` or `ios` from the enclosing `#if os(...)` / `#if os(macOS)` / `#else` blocks (track nesting depth in awk). Test boundary: `func test...(`. Gate vs evidence: name starts with `testEvidence`.
- Assertion value: the message string literal of `XCTAssert*`/`XCTFail` when there is one, else the call text trimmed. Identifier values: string literals passed to the suite's helpers (`press`, `element`, `exists`, `waitForCount`, `reveal`, `scroll`, `app.buttons[...]`, etc.) and literal prefixes of interpolated ones (`"entry-row-\(x)"` → `entry-row-*`). Screenshot: first argument of `attachScreenshot(named:`.
- Run rows: XCTest logs show activities such as `t = ... Find the "id" ...` / `Tap "id" Button` and attachments; record class and platform from the log's job. The format is whatever the real log shows: inspect a log before writing the parser.
- Launches: count `Launch` / `Open ca.furrypaws.healthtracker` activity lines inside a gate test case (between its `Test Case '-[... started]'` and `passed|failed` lines).

## Input Dependencies
None. Uses `origin/main` sources and CI logs.

## Output Artifacts
`measure-log.sh`, `inventory.sh`, `ledger.md`, `baseline/*` in the plan folder. Tasks 4–8 append ledger rows; task 8 reruns both scripts.

## Implementation Notes
<details>
- Work in the repository root of the current worktree. Do not touch anything outside `.ai/strikethroo/plans/65--ui-gate-test-time-budget/`. Do not commit; the coordinator commits.
- Look at `.github/scripts/ui-test-durations.sh` for the log-cleaning idiom (strip ANSI escapes, `Test Case '-[HealthTrackerUITests.Class test]' passed (N seconds)`) and reuse it so seconds agree with the durations table. Take each test's longest passed/skipped time.
- GitHub job logs prefix each line with an ISO timestamp; strip it.
- "Long read run": consecutive XCTest activity lines that are queries/reads (e.g. `Find the`, `Get number of matches`, `Checking existence`, `Requesting snapshot`) with no event line (`Tap`, `Click`, `Type`, `Swipe`, `Scroll`, `Press`) in between; time = last line's `t =` minus first's. Report the per-class sum for runs of 15+ lines. Check the real log's wording first.
- Scripts: `#!/bin/bash`, `set -eo pipefail`, portable sed/awk (no GNU-only flags), usage line on wrong arguments.
- The inventory is a one-time proof, not a CI check; precision matters more than generality. Prefer over-reporting (more rows) to under-reporting.
- Verification: run each script on the downloaded logs; run the compare self-check from the acceptance criteria; `shellcheck` the scripts if available.
</details>
