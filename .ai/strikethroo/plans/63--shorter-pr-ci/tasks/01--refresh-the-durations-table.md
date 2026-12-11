---
id: 1
group: "selection-script"
dependencies: []
status: "completed"
created: 2026-12-10
skills:
  - github-actions
  - shell-scripting
complexity_score: 2
execution_profile: "docs-and-config"
---
# Refresh the UI test durations table

## Objective
Regenerate `.github/scripts/ui-test-durations.txt` from the newest passing full run's iPhone Test step logs, so the time cap and shard split (task 2) work from current numbers: every declared UI test class listed, `RecipeImportTests` corrected.

## Skills Required
GitHub Actions run/job APIs through `gh`; shell.

## Acceptance Criteria
- [ ] The data lines are the output of `.github/scripts/ui-test-durations.sh` over the iPhone Test logs of the newest passing full run (nightly, manual or `ui-evidence`; both shards if sharded), merged with a recent run for classes that run didn't include.
- [ ] Every class a `HealthTrackerUITests/*.swift` file declares has a line, unless no available run ran it (say which in the header).
- [ ] The header comment names the runs used. The comments in `ui-test-durations.sh` that call the table `ui-test-shards.txt` are corrected to `ui-test-durations.txt`.
- [ ] `.github/scripts/ui-test-selection.sh --check` and `bash .github/scripts/test-ui-test-selection.sh` still pass.

## Technical Requirements
`gh run list --workflow ci.yml --branch main --event schedule --status success`, `gh api repos/deviantintegral/healthtracker/actions/runs/RUN/jobs`, `gh api repos/deviantintegral/healthtracker/actions/jobs/JOB/logs > file` (put downloads in a fresh empty directory under /tmp).

## Input Dependencies
None.

## Output Artifacts
Updated `.github/scripts/ui-test-durations.txt` (task 2 uses it for the cap and its fixture cases).

## Implementation Notes
<details>
Plan 63's "Durations table" section. The nightly run of 2026-12-10 (48470897066) passed; check for a newer passing scheduled or `workflow_dispatch` run first. Test logs come from the jobs named `iOS Simulator (iPhone 1/2)` / `(iPhone 2/2)` or `iOS Simulator (iPhone)`. Run `bash .github/scripts/ui-test-durations.sh LOG...` and replace only the data lines; keep the line format `Class gate evidence`. If a class is missing from the newest full run (for example it was added later), take it from a more recent run's log that ran it, and say so in the header. Don't touch anything else. Don't commit; the coordinator commits.
</details>
