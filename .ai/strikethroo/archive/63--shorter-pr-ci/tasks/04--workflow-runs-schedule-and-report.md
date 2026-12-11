---
id: 4
group: "workflow"
dependencies: [3]
status: "completed"
created: 2026-12-10
skills:
  - github-actions
complexity_score: 6
complexity_notes: "Several parts of one workflow change, but each is small and they share the changes job."
execution_profile: "standard-implementation"
---
# Workflow: PR shape, 4-hourly full run, docs-only skip and report

## Objective
Change `.github/workflows/ci.yml` so a ready PR runs two Apple jobs (iPad only with selection `all`), the full gate suite runs every 4 hours when `main` changed, a docs-only commit after a green Apple run skips the Apple jobs, the deferred classes go to the step summary, the map check runs through the wrapper, and the failure report names the kind of run and a compare link.

## Skills Required
GitHub Actions.

## Acceptance Criteria
- [ ] Schedule: keep `cron: '0 4 * * *'` (nightly) and add `cron: '0 0,8,12,16,20 * * *'` (every 4 hours without 04:00). `changes` tells them apart with `github.event.schedule`. Nightly and manual: `selection=all` as now. 4-hourly: selection `none quarantine-all` (every gate test, no evidence, no iPad; quarantined tests non-blocking), after a check: the head of `main` against the `head_sha` of the newest completed scheduled run other than this one (`actions/workflows/ci.yml/runs?branch=main&event=schedule&status=completed&per_page=5`); equal means `app=false` with a logged reason; a failed lookup means the run goes ahead.
- [ ] Concurrency: the 4-hourly run gets its own group (e.g. `ci-batch-<ref>`), without cancel-in-progress; nightly and manual keep `full-<ref>`.
- [ ] Docs-only skip after green: for a ready PR without `ui-evidence`, find the PR's newest successful CI run (`actions/workflows/ci.yml/runs?event=pull_request&status=success&branch=HEAD_REF`, filtered to this PR) whose `macOS` job concluded `success` (not skipped); compare its `head_sha` with the PR's head sha (`compare/A...B`); if the compare status is `ahead` and every changed file matches the docs-only skip regex, `app=false`, with the tested commit in the log and the step summary. Any doubt (no run, an API error, 300 files or more, status not `ahead`) runs as usual.
- [ ] The skip regex gains `^\.github/workflows/(pr-title|release-please)\.yml$`.
- [ ] The map check step runs `bash scripts/check-ui-test-map.sh`; the sparse checkout adds `scripts/check-ui-test-map.sh`.
- [ ] "Log the UI test selection rule" also writes the rule lines (including any `deferred` line) to `$GITHUB_STEP_SUMMARY`. `full` stays keyed on `every gate test`.
- [ ] Pick simulators: the iPad entry only when `SELECTION` is `all`. The shard count stays from the script (1 for narrow after task 2).
- [ ] Report job: the comment states the kind of run (`4-hourly full run`, `nightly full run`, `manual run`, `push to main`) and, for scheduled runs, a compare link `https://github.com/OWNER/REPO/compare/BASE...SHA` from the newest successful scheduled run's head sha (else says no passing full run was found).
- [ ] Comments updated: the `on:` block, the `changes` job comment (selection list including 4-hourly), the push-narrowing note (the 4-hourly and nightly runs are the full runs), the iPad comment and the Apple jobs' comment.
- [ ] Required check names unchanged (`HealthCore (Linux)`, `HealthTracker (iOS Simulator + macOS)`).
- [ ] Verification: `actionlint` (run with no arguments from the repo root) is clean.

## Technical Requirements
`gh api` inside the `changes` job (permissions `actions: read` and `pull-requests: read` are granted). Event payload: `github.event.pull_request.head.sha`, `github.event.pull_request.head.ref`, `github.event.schedule`.

## Input Dependencies
Task 3's wrapper and `quarantine-all` word; task 2's capped selection and stderr format.

## Output Artifacts
Updated ci.yml (task 5 adds the quarantine steps to the same file).

## Implementation Notes
<details>
Plan 63 sections "Pull request jobs", "Full gate runs on main", "Docs-only commits on a tested PR". Keep PR #286's push-to-main logic. Do the docs-only check after the files and labels lookup, only when `draft=false` and the selection isn't `all`. The macOS job's name in the jobs API is `macOS`. Keep each new shell block short and commented in the file's style. Don't add the quarantine test steps (task 5). Don't commit; the coordinator commits.
</details>
