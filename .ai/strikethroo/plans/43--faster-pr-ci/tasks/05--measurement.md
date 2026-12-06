---
id: 5
group: "measurement"
dependencies: [1]
status: "completed"
created: 2026-12-06
skills:
  - github-api
complexity_score: 4
execution_profile: "docs-and-config"
---
# Baseline measurement and history replay

## Objective
Record the baseline (PR runs after `ffa79da`) with one repeatable `gh api` query, and replay the selection over the last ~30 app commits on `main` to count full against narrow selections.

## Skills Required
github-api.

## Acceptance Criteria
- [ ] A script (recorded in the PR body, not committed) prints, per PR run: the Apple jobs' queue waits and durations, runner-minutes, wall-clock to `apple`, and Apple runs per PR, with N and the run IDs.
- [ ] A script replays `ui-test-selection.sh ios` over the last ~30 app-changing commits on `main` and prints how many would run every gate test and how many a subset.
- [ ] The results go into the PR body.

## Technical Requirements
`gh`, `jq` and git. Respect the shared API budget: no tight loops.

## Input Dependencies
Task 1, for the replay.

## Output Artifacts
Numbers and the query, for the PR body.

## Implementation Notes
<details>
App-changing means at least one file outside the `changes` job's skip list.
</details>
