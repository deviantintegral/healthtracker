---
id: 8
group: "measurement"
dependencies: [1, 2, 3, 4, 5, 6, 7]
status: "in-progress"
created: 2026-12-10
skills:
  - shell-scripting
  - github-actions
complexity_score: 5
execution_profile: "docs-and-config"
---
# Final measurement: budget file, durations table, inventory and screenshot comparison

## Objective
From full CI runs of the finished branch, record measured gate time and launches per platform beside the baseline, set `ui-test-budget.txt`, refresh `ui-test-durations.txt`, run the inventory comparison and the screenshot-name comparison.

## Skills Required
Shell and GitHub Actions (`gh run`, `gh api`).

## Acceptance Criteria
- [ ] At least two full runs of the branch head (the PR run, with every gate test because `UITestSupport.swift` changed, and/or `gh workflow run ci.yml --ref <branch>`, which runs everything incl. evidence and iPad) passed, or their failures are explained.
- [ ] `baseline/` gets an `after/` sibling with `measure-macos.txt`, `measure-iphone.txt`, `inventory-sources.tsv`, `inventory-run.tsv`, `RUNS.txt`; a `results.md` in the plan folder gives per-platform gate seconds and launches before/after, against 1,500 s (macOS) and 2,400 s (iPhone, both shards), long-read-run time before/after, and the classes that hold the remaining time.
- [ ] `inventory.sh compare` passes for the sources half and the run half (only ledger rows missing). Every ledger row's package test passes by name.
- [ ] `ui-media` artifact file names of the final full run match the baseline run's per platform (list differences and explain them in results.md).
- [ ] `ui-test-budget.txt` lines: slowest of the measured runs +15%, rounded up to 5 s; launches exact; header names the runs. `ui-test-durations.txt` data lines replaced with `ui-test-durations.sh` output over the iPhone logs of a full run; header updated with the run numbers. Every class has a line in both.
- [ ] `bash .github/scripts/test-ui-test-budget.sh`, `bash .github/scripts/test-ui-test-selection.sh`, `scripts/check-ui-test-map.sh` pass; `ui-test-budget.sh` run on the final logs with the committed file exits 0.

## Technical Requirements
Download job logs with `gh api repos/deviantintegral/healthtracker/actions/jobs/JOB_ID/logs`; artifacts with `gh run download RUN -n NAME` into a fresh empty directory outside the repo.

## Input Dependencies
All earlier tasks; the coordinator provides the run IDs.

## Output Artifacts
`after/`, `results.md`, final `ui-test-budget.txt` and `ui-test-durations.txt`.

## Implementation Notes
<details>
- Don't commit or push; the coordinator does. Starting a manual workflow run is a write action the coordinator does or authorises.
- If a platform misses its target, say by how much in results.md; nothing more is cut.
</details>
