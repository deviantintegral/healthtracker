---
id: 6
group: "phase-2-fixes"
dependencies: [3, 4, 5]
status: "pending"
created: 2026-12-16
skills:
  - ui-review
complexity_score: 3
execution_profile: "docs-and-config"
---
# Phase 2 evidence and checks

## Objective
Show that every recorded problem is fixed at the largest text size and that default-size layouts didn't change, in the phase 2 PR.

## Skills Required
`ui-review`: comparing before and after screenshots.

## Acceptance Criteria
- [ ] `scripts/mac-vm/run.sh packages`, `build`, `ios --changed` and `macos --changed` pass with no warnings (or exit 75: CI).
- [ ] Once the code is final, the `ui-evidence` label is added, the workflow re-run, and the label removed after; the run's `ui-media` has the after-screenshots.
- [ ] Each "Phase 1 Results" problem row has an after-screenshot showing it fixed, or is marked moved to an issue; the plan's table gains an "After" column.
- [ ] Default-size screenshots of every changed screen match those in `main`'s latest `ui-media` in layout (checked by eye), and the Mac screenshots of those screens are unchanged.
- [ ] The phase 2 PR embeds before and after screenshots per POST_EXECUTION.md, and `gh pr view <n> --json body` shows no `./` references left.

## Technical Requirements
Follows POST_EXECUTION.md and README "UI test selection" for the label.

## Input Dependencies
Tasks 3, 4 and 5.

## Output Artifacts
The phase 2 PR's evidence and the plan's completed results table.

## Implementation Notes
<details>
<summary>Guidance</summary>

- Before screenshots are the ones phase 1's PR embedded.
- Add the label only once, when no more code changes are expected; adding it doesn't start a run, so re-run the workflow.
</details>
