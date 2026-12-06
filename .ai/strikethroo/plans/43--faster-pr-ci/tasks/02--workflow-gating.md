---
id: 2
group: "workflow"
dependencies: [1]
status: "completed"
created: 2026-12-06
skills:
  - github-actions
complexity_score: 6
complexity_notes: "One file, but several coupled conditions: draft state, selection, the required check and the report job's permissions."
execution_profile: "docs-and-config"
---
# CI workflow: changed-file selection, draft gating, main-push reporting

## Objective
Wire the new selection into `.github/workflows/ci.yml`, skip the Apple jobs on draft PRs, and report failed `main` push runs to the "Full CI run failed" issue.

## Skills Required
github-actions.

## Acceptance Criteria
- [ ] `pull_request` lists `opened, synchronize, reopened, ready_for_review, converted_to_draft`.
- [ ] On PRs, `changes` passes every changed file (including renamed files' previous names) as the selection, keeps `all` for `ui-evidence`, outputs `draft`, runs the selection script's `--check` and fixture test, and logs the chosen rule.
- [ ] `macos` and `simulator` run only when the PR isn't a draft; `linux` still runs on drafts.
- [ ] The macOS and iPhone jobs fail when a narrow selection ran no test.
- [ ] `apple` passes on drafts and writes "Apple jobs not run: draft PR" to its step summary.
- [ ] `report` also runs for pushes to `main`. Only it has `issues: write`, and pull request runs never run it.
- [ ] `actionlint` passes.

## Technical Requirements
GitHub Actions expressions, `gh api`, and the `main` ruleset's required checks (names unchanged).

## Input Dependencies
Task 1's selection interface and `--check`.

## Output Artifacts
Updated `.github/workflows/ci.yml`.

## Implementation Notes
<details>
Read the PR's draft state and labels in one `gh api repos/$REPO/pulls/$PR` call, so a re-run picks up the current state. The timeout expressions compare the selection with `all`, which stays correct.
</details>
