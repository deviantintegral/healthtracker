---
id: 3
group: "selection-script"
dependencies: [2]
status: "completed"
created: 2026-12-10
skills:
  - shell-scripting
  - github-actions
complexity_score: 5
execution_profile: "standard-implementation"
---
# Quarantine list and the local map-check wrapper

## Objective
Add the quarantine list (read by the selection script in every mode), a mode that lists the quarantined tests a run should exercise non-blocking, `--check` validation of the list, `--check` counting untracked files, the `scripts/check-ui-test-map.sh` wrapper, and the first quarantine entries chosen from `main`'s recent runs.

## Skills Required
bash; `gh` to read runs and open a tracking issue.

## Acceptance Criteria
- [ ] `.github/scripts/ui-test-quarantine.txt`: a header comment (entry rule: failed on unchanged `main` in a push, 4-hourly or nightly run, with a tracking issue; exit rule: a PR removes the line and links non-blocking runs where it passed), then lines `Class/test #ISSUE`.
- [ ] Every macos/ios output (full, narrow, shard) adds `-skip-testing:HealthTrackerUITests/Class/test` for each listed test (no duplicate of an evidence skip); the ipad job leaves listed entries out.
- [ ] New mode `ui-test-selection.sh --quarantined JOB [SELECTION...]` prints `-only-testing:HealthTrackerUITests/Class/test` for the quarantined tests the run should exercise non-blocking: all of them for `all` and for a new selection word `quarantine-all` (otherwise ignored, like `gate-only`; the 4-hourly run passes it), else only those whose class's test file is in the changed paths or whose class is named as a word. Prints nothing otherwise.
- [ ] `--check` fails on a quarantine line whose test no `HealthTrackerUITests` file declares in that class, or which has no `#N` issue number.
- [ ] `--check` counts untracked, non-ignored files (`git ls-files --cached --others --exclude-standard`), so a new unstaged folder or test file passes.
- [ ] `scripts/check-ui-test-map.sh`: runs `--check` then the fixture test, prints one `UI test map check: passed` or `UI test map check: failed` line, exits non-zero on failure, works from any cwd. The map gains `scripts/check-ui-test-map.sh smoke` and `.github/scripts/ui-test-quarantine.txt smoke` (before `.github/scripts/`).
- [ ] Fixture cases: quarantine skips in macos/ios full and narrow output (use an env override such as `UI_TEST_QUARANTINE=/tmp/file` so the fixture doesn't depend on the real list), `--quarantined` output for `all` / `quarantine-all` / a changed test file / an unrelated path, `--check` rejecting a line with no issue and a line naming an unknown test.
- [ ] First entries: read the newest push and scheduled runs on `main` (`gh run list --workflow ci.yml --branch main -L 15 --json databaseId,event,conclusion,headSha,createdAt`, then failed jobs' logs). A test qualifies only if it failed (after retry) on `main` in code no open PR changes, and no later merge fixed it (#289 gave `RecipeImportTests` an allowance of 420 s for issue #288; check whether `testImportFromALinkResolveAndSave` has failed since #289 merged). If one qualifies, open a tracking issue (`gh issue create --title "Quarantined: Class/test"`, body linking the failing runs and issue #288 if relevant) and add its line. If none qualifies, leave the list with no entries and report why with run IDs.
- [ ] Verification: `bash scripts/check-ui-test-map.sh` prints the passed line; `bash scripts/check-ui-test-map.sh; echo "exit $?"` runs; with an untracked `HealthTrackerUITests/ZzzTmpTests.swift` declaring `final class ZzzTmpTests: XCTestCase {}` it still passes (remove the file afterwards); a deliberately broken map line reports failed (revert it); shellcheck clean.

## Technical Requirements
bash 3.2.

## Input Dependencies
Task 2's script and fixture.

## Output Artifacts
`ui-test-quarantine.txt`; the `--quarantined` mode (task 5 calls `ui-test-selection.sh --quarantined macos "$SELECTION"` and `ios`); the `quarantine-all` word (task 4 uses it in the 4-hourly selection); `scripts/check-ui-test-map.sh` (task 4 calls it from the `changes` job).

## Implementation Notes
<details>
Plan 63 sections "Quarantine" and "Running the map check locally". The `--quarantined` output must be usable directly as xcodebuild arguments; when it prints nothing, the CI step does nothing. Document the mode, the list and `quarantine-all` in the script header.

Tests ("write a few tests, mostly integration"): write tests for custom logic, critical workflows and edge cases; don't test trivial things or third-party functionality; combine related scenarios.

Creating the GitHub issue is a write authorised by the plan (its entry rule requires a tracking issue); report the issue number. Don't commit; the coordinator commits.
</details>
