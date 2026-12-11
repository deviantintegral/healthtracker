---
id: 3
group: "ci"
dependencies: []
status: "completed"
created: 2026-12-10
skills:
  - shell-scripting
  - github-actions
complexity_score: 5
execution_profile: "docs-and-config"
---
# Budget script, self-test, budget file and CI steps

## Objective
Every Apple job that runs UI tests appends a table of gate seconds and launches per class against `ui-test-budget.txt` to its job summary, with a GitHub warning per class (and total) over budget. Report only: it never fails a run.

## Skills Required
Shell (portable sed/awk) and GitHub Actions workflow editing.

## Acceptance Criteria
- [ ] `.github/scripts/ui-test-budget.sh PLATFORM LOG...` (PLATFORM: `macos`, `iphone`, `ipad`) prints a Markdown table: class, gate s, budget s, launches, launch budget, evidence s; then a total row over the classes that ran vs. the sum of their budgets. Seconds come from running `.github/scripts/ui-test-durations.sh` on the same logs. Launches are counted from XCTest launch activity lines inside gate test cases.
- [ ] `::warning::` line for each class over its seconds or launch budget, and for the total. A class without a budget line shows "no budget". An empty/cut-off log prints "No UI tests found in the log." Exit 0 in all those cases; exit 2 only for wrong arguments. `ipad` prints the table with no budget columns filled and no warnings.
- [ ] `.github/scripts/ui-test-budget.txt`: header comment (what it is, the rule: slowest measured full run +15% rounded up to 5 s; launches exact; the runs it came from), then one line per class: `Class macos_seconds macos_launches iphone_seconds iphone_launches`, `-` where a class doesn't run on a platform. Initially filled from task 1's baseline numbers (task 8 resets them from the final runs). Every class a `HealthTrackerUITests` file declares has a line.
- [ ] `.github/scripts/test-ui-test-budget.sh` passes on Linux using committed fixtures in `.github/scripts/fixtures/ui-test-budget/` (or the folder the selection self-test already uses): under budget, over budget (seconds and launches), class without a budget line, a retried test, an empty log. It checks table rows, warnings and exit status.
- [ ] `ci.yml`: a step after the macOS Test step and after the iOS Test step (`if: ${{ !cancelled() }}`) that runs the script on that job's gate Test log (`build/macos-test.log`, `build/$PLATFORM-test.log`; not the quarantine log) and appends stdout to `$GITHUB_STEP_SUMMARY`, with the platform passed correctly for the iPhone shards and the iPad job. A step in the `changes` job, beside the selection self-test, runs `test-ui-test-budget.sh`. The step must not fail the job (`|| true` or `continue-on-error`).
- [ ] `actionlint` passes (run with no arguments if a sandbox refuses `.github` paths); `bash .github/scripts/test-ui-test-budget.sh` passes; `bash .github/scripts/test-ui-test-selection.sh` and `scripts/check-ui-test-map.sh` still pass.

## Technical Requirements
- Follow the style of `ui-test-durations.sh` and `ui-test-selection.sh` (bash, `set -eo pipefail`, sed/awk only, macOS bash 3.2-safe, header comment with usage).
- The `changes` job checks out sparsely (`.github/scripts`, `scripts/check-ui-test-map.sh`, `HealthTrackerUITests`); fixtures must live under `.github/scripts` to be present.
- Find the iOS job's matrix/platform variable names in `ci.yml` (the Test step uses `$PLATFORM`); map iPhone shard and iPad to `iphone`/`ipad`.
- Check whether plan 63's CI already lists which `.github/scripts` files force which classes in `ui-test-selection.sh`'s map; a new script under `.github/scripts/` must not make every PR run everything. If a new path is unmapped, report it to the coordinator rather than editing `ui-test-selection.sh` (plan 63 owns it) — unless the existing map already covers `.github/scripts/*` sensibly.

## Input Dependencies
Task 1's baseline numbers for the initial budget lines (soft: if not ready, use `ui-test-durations.txt` seconds for iPhone and fill launches from a downloaded log yourself).

## Output Artifacts
`ui-test-budget.sh`, `ui-test-budget.txt`, `test-ui-test-budget.sh`, fixtures, `ci.yml` steps.

## Implementation Notes
<details>
- Get a real launch line format from a CI log (`gh api repos/deviantintegral/healthtracker/actions/jobs/JOB_ID/logs`); task 1 may already have logs in `/tmp/plan65/logs/`. Make fixtures small excerpts of real lines (a few test cases each), with timestamps stripped or kept as in real logs consistently.
- Retried test: the same test appears twice (failed, then passed); seconds follow `ui-test-durations.sh` (longest passed), launches count only the passing attempt's or the max of one attempt — pick one, document it in the header, test it.
- Write the table as Markdown so `$GITHUB_STEP_SUMMARY` renders it; the warnings are printed to stdout too (Actions reads `::warning::` from stdout), so don't append warning lines into the summary file: pipe through `tee` and filter, or print warnings to a separate stream that goes to stdout and the table to the summary.
- Test-only edit of ci.yml: two small steps, nothing else in ci.yml changes. Keep comments in the house style (why, not what).
- Do not commit; the coordinator commits. Don't edit `scripts/mac-vm/`.
- Write tests only for the script's real logic (parsing, budget comparison, exit status); no gold-plating.
</details>
