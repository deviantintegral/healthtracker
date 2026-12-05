---
id: 4
group: "ci"
dependencies: [3]
status: "completed"
created: 2026-12-05
skills:
  - github-actions
complexity_score: 6
complexity_notes: "One file with several interlocking changes (selection outputs, schedule, concurrency, report job, step order, limits); splitting would have agents edit ci.yml at once."
execution_profile: "docs-and-config"
---
# CI workflow: selection, nightly run, failing early, limits

## Objective
Change `.github/workflows/ci.yml` as the plan's "Test selection", "Nightly full run" and "Failing early" sections describe, composing with PRs #157 and #181.

## Skills Required
GitHub Actions.

## Acceptance Criteria
- [ ] `changes` outputs the selection: a PR gives the changed, still-existing `HealthTrackerUITests/<Class>.swift` files over the whole PR, or `all` with the `ui-evidence` label (read from the API when the job runs); a push gives `none`; schedule and manual runs give `all`; a PR whose files can't be listed gives `all`. The simulator matrix has iPad only when its selection isn't empty.
- [ ] `schedule` (04:00 UTC daily) and `workflow_dispatch` triggers. Scheduled and manual runs have their own concurrency group, composing with #157's `main` group, so they never cancel or get cancelled by a main push run.
- [ ] macOS: `build-for-testing`, the warnings check, then `test-without-building` with the watchdog and the 35-minute step limit, same signing settings on both. Simulators: build, warnings check, boot, test.
- [ ] Test steps pass the selection script's arguments and XCTest's execution time allowances (300 s default, 600 s maximum). An iPad job given classes that ran no tests fails.
- [ ] `timeout-minutes` on every job: macOS 50, simulators 60, small for the Linux jobs.
- [ ] A `report` job runs only for scheduled and manual runs, after `apple`, and alone has `issues: write`. When the run failed it opens an issue, or comments on the open one, with the run's link and failing jobs.
- [ ] The `ui-evidence` label exists in the repository.
- [ ] `actionlint` is clean.

## Technical Requirements
The required check's name and the `ui-media` artifact layout stay.

## Input Dependencies
Task 3's script.

## Output Artifacts
The updated `ci.yml`.

## Implementation Notes
<details>
Keep the simulator Test step easy to extend: another PR adds a monitor for SpringBoard crashes to it.
</details>
