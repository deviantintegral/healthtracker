---
id: 5
group: "docs"
dependencies: [4]
status: "in-progress"
created: 2026-12-10
skills:
  - technical-writing
complexity_score: 3
execution_profile: "docs-and-config"
---
# Document the lanes in docs/mac-vm.md and CLAUDE.md

## Objective
Describe the lanes, polling both guests, the `packages` form, cleanup beside other jobs, the old-scripts block and stopping one stuck job, in `docs/mac-vm.md` and CLAUDE.md's Mac VM bullets, matching the behaviour seen in validation.

## Skills Required
technical-writing.

## Acceptance Criteria
- [ ] `docs/mac-vm.md`: "How it fits together" (lanes, polling both guests), "Running jobs" (`packages PKG [ARGS]`, which presets overlap, one job per worktree per guest, neutral `--changed` wording, a short table of solo vs overlapped times from task 4, or a note that it wasn't measured), "Cleanup" (own lock, in-use checkouts kept), exit status table, Troubleshooting (stopping one stuck job via the holder file instead of `pkill xcodebuild`; "not provisioned" on a branch with the old scripts means take `main`; how to go back to the old marker).
- [ ] CLAUDE.md Mac VM bullets: "One job runs per VM at a time" replaced with the lanes; `packages PKG --filter …` named for targeted package tests instead of `sh swift test …`; exit status 75 rule kept. Follows `docs/ui-text.md`-style plain English as the existing text does.
- [ ] README.md unchanged unless a Mac VM line became untrue (`grep -n "mac-vm\|Mac VM" README.md` reviewed).
- [ ] No "every gate test" fallback claim remains in docs/mac-vm.md's `--changed` text.

## Technical Requirements
Markdown.

## Input Dependencies
Tasks 1-4 (final scripts and validation results).

## Output Artifacts
Updated `docs/mac-vm.md`, `CLAUDE.md`.

## Implementation Notes
<details>
Keep the existing voice: short plain sentences, no marketing. Keep the line about exit 75 meaning "push and let CI test it".
</details>
