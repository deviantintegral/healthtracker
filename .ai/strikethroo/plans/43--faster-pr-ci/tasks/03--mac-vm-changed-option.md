---
id: 3
group: "mac-vm"
dependencies: [1]
status: "completed"
created: 2026-12-06
skills:
  - bash-scripting
complexity_score: 4
execution_profile: "standard-implementation"
---
# Mac VM presets: select as a PR would

## Objective
Give `run.sh macos` and `run.sh ios` an option (`--changed`) that computes the branch's changed files on the host and hands them to the guest's selection, so the VM runs what the PR run will.

## Skills Required
bash-scripting.

## Acceptance Criteria
- [ ] `run.sh` computes the files changed since the merge base with `origin/main`, plus uncommitted and untracked files, and passes them to `guest-run.sh`.
- [ ] `guest-run.sh` passes them to `ui-test-selection.sh` as CI does, and fails a narrow run that ran no test.
- [ ] Without the option, the presets behave as today; `--evidence` and explicit `-only-testing:` keep their meaning.
- [ ] `shellcheck` is clean, and the guest side stays bash 3.2 compatible.

## Technical Requirements
git on the host only (the guest's copy has no `.git`).

## Input Dependencies
Task 1.

## Output Artifacts
Updated `scripts/mac-vm/run.sh` and `scripts/mac-vm/guest-run.sh`.

## Implementation Notes
<details>
Pass the list in a file synced with the checkout; that avoids command-line length limits.
</details>
