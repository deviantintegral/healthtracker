---
id: 1
group: "candidate-testing"
dependencies: []
status: "completed"
created: 2026-12-10
skills:
  - shell-scripting
  - ci-log-analysis
complexity_score: 4
execution_profile: "docs-and-config"
---
# Record the baseline and the measurement script

## Objective
Record the pilot's baseline from the newest full passing CI run on `main`, with a small measurement script kept in the plan folder that later stops reuse for the "after" figures.

## Skills Required
Shell or Python scripting over GitHub Actions logs (`gh run`), reading xcodebuild test output.

## Acceptance Criteria
- [x] `.ai/strikethroo/archive/66--observable-screen-models-pilot/measure.sh` exists, takes a run ID (or a downloaded log directory), and prints per-test gate seconds for the pool classes (`RecipeImportTests`, `RecipeTests`, `MealRecipeTests`) on iPhone (both shards) and macOS, the pool totals, and the whole gate's totals per platform. Evidence tests (`testEvidence…`) and tests on `.github/scripts/ui-test-quarantine.txt` are excluded from the pool totals and listed separately.
- [x] Given two runs, the script also prints tests retired per platform and the pool-seconds saving as a percentage (the bar's arithmetic), so no figure is computed by hand.
- [x] `evaluation-report.md` in the plan folder starts with a "Stop 1" section whose "Baseline" subsection holds: the run ID, commit and date; the per-test table for both platforms; pool and gate totals; 25% of the pool per platform; the quarantined pool tests; and the line counts and `@State` counts of `HealthTracker/RecipeImport/RecipeImportSheet.swift` and `HealthTracker/Foods/RecipeEditor.swift`.
- [x] `bash measure.sh <baseline-run-id>` reproduces the report's figures.

## Technical Requirements
`gh run list --workflow ci.yml --branch main`, `gh run view --log` or `gh api` job logs. Per-test lines look like `Test Case '-[HealthTrackerUITests.Class testName]' passed (12.345 seconds).`

## Input Dependencies
None.

## Output Artifacts
`measure.sh`, the baseline section of `evaluation-report.md`.

## Implementation Notes
<details>
- Baseline rule (plan, "Measuring against the bar"): the newest full run on `main` in which every gate test in the Test step passed. Check `gh run list -R deviantintegral/healthtracker --branch main --workflow ci.yml --limit 30 --json databaseId,event,conclusion,headSha,createdAt`. A run that failed only outside the Test steps' gate tests may still qualify; say which run you picked and why. If none after plan 63's merge qualifies, use nightly 48470897066 (`d48bdfa`), which plan 65 also uses, and say so.
- Plan 65's draft PR #292 has `measure-log.sh` under its plan folder (`gh pr diff 292`); borrow its parsing approach if useful, but write your own script in this plan's folder.
- Take each test's longest time if it was retried. iPhone: sum both shards. macOS: the macOS job.
- All arithmetic by script, never by hand.
- Touch no file outside this plan's folder.
</details>
