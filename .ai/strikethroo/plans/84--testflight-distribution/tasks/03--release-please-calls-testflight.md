---
id: 3
group: "testflight-workflow"
dependencies: [2]
status: "completed"
created: 2026-12-22
skills:
  - github-actions
complexity_score: 3
execution_profile: "docs-and-config"
---
# Call the TestFlight workflow from release-please

## Objective
When release-please creates a release on `main`, call `testflight.yml` with the release commit, with least-privilege permissions, and map the new workflow in the UI test selection.

## Skills Required
GitHub Actions (reusable workflows, job outputs, permissions).

## Acceptance Criteria
- [x] `.github/workflows/release-please.yml` has no workflow-level `permissions` with write access; the `release-please` job has `contents: write`, `issues: write`, `pull-requests: write`.
- [x] The release-please step has an `id` (e.g. `release`), and its job exposes `release_created` and `sha` as job outputs (`steps.release.outputs.release_created`, `steps.release.outputs.sha`; confirm the output names in the pinned action's README / `action.yml` for v5).
- [x] A new job `testflight` with `needs: release-please`, `if: needs.release-please.outputs.release_created == 'true'`, `permissions: contents: read`, `uses: ./.github/workflows/testflight.yml`, `with: sha: ${{ needs.release-please.outputs.sha }}`, and no `secrets:`.
- [x] `.github/scripts/ui-test-selection.sh` maps `.github/workflows/testflight.yml smoke` next to the `release-please.yml` line (~254). `bash .github/scripts/test-ui-test-selection.sh` passes and `scripts/check-ui-test-map.sh` (if present) reports no problem.
- [x] `actionlint .github/workflows/release-please.yml .github/workflows/testflight.yml` reports nothing.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
googleapis/release-please-action v5 (pinned SHA already in the file). Output names: for a manifest/single-package config the root outputs are `release_created` and `sha`; with a component path they may be prefixed (check `release-please-config.json`: if the package path is `.`, root outputs apply).

## Input Dependencies
Task 2's `workflow_call` input `sha`.

## Output Artifacts
Updated `release-please.yml` and `ui-test-selection.sh`.

## Implementation Notes
<details>
<summary>Guidance</summary>

- Keep the file's header comment and add a line explaining the TestFlight call and that a release made with `GITHUB_TOKEN` cannot trigger other workflows, which is why it is called directly.
- Read `release-please-config.json` to confirm the package path.
- Check the action's outputs: `gh api repos/googleapis/release-please-action/contents/action.yml?ref=<sha> -q .content | base64 -d` (SHA from the `uses:` line).
</details>
