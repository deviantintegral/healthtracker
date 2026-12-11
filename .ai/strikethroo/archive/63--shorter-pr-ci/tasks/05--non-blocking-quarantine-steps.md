---
id: 5
group: "workflow"
dependencies: [4]
status: "completed"
created: 2026-12-10
skills:
  - github-actions
complexity_score: 4
execution_profile: "docs-and-config"
---
# Non-blocking quarantine test steps in the macOS and iPhone jobs

## Objective
After the Test step in the `macos` job and in the `simulator` job (iPhone only), run the quarantined tests the selection asks for in a separate step that never fails the job and turns each failure into a warning and a step-summary line.

## Skills Required
GitHub Actions.

## Acceptance Criteria
- [ ] A step "Test quarantined tests (non-blocking)" after "Test (macOS)" and after the iPhone "Test", with `if: ${{ !cancelled() && ... }}` (only when the build exists), `continue-on-error: true`, `timeout-minutes: 20`, and no `-retry-tests-on-failure`.
- [ ] It runs `.github/scripts/ui-test-selection.sh --quarantined macos|ios "$SELECTION"`; empty output prints "No quarantined test to run." and exits 0.
- [ ] It writes its own log (`build/<platform>-quarantine.log`) and result bundle (`build/results/<platform>-quarantine.xcresult`), leaving `build/<platform>-test.log` (plan 65 reads it) untouched. A sharded iPhone run runs it in shard 1/2 only; the iPad entry never runs it.
- [ ] Each failed test gives `::warning::Quarantined test failed (non-blocking): Class/test` and a line in `$GITHUB_STEP_SUMMARY`; passes are listed too. The step always exits 0.
- [ ] `actionlint` clean.

## Technical Requirements
The same xcodebuild flags as the Test steps (destination, signing, timeouts), `test-without-building`.

## Input Dependencies
Task 3's `--quarantined` mode; task 4's ci.yml.

## Output Artifacts
Updated ci.yml.

## Implementation Notes
<details>
Plan 63 "Quarantine", "Non-blocking runs". Build the argument array as the Test step does. The iPad matrix entry has `job: ipad`; skip there (`matrix.job == 'ios'`) and for shard `2/2`. `build/results` is uploaded with `if: always()`, so the quarantine bundle goes with it. Update the comments above the Test steps briefly. Don't commit; the coordinator commits.
</details>
