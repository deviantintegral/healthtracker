---
id: 4
group: "validation"
dependencies: [1, 2, 3]
status: "in-progress"
created: 2026-12-10
skills:
  - bash-scripting
  - macos-xcode-tooling
complexity_score: 6
complexity_notes: "Live trials on shared VMs that other agents use; ordering and safety matter more than code."
execution_profile: "demanding"
---
# Validate the lanes on the real Mac VMs

## Objective
Run the plan's Self Validation steps on `utm-mac-1` and `utm-mac-2` and fix any defects found in tasks 1-3's scripts, so the PR can quote real evidence.

## Skills Required
bash-scripting, macos-xcode-tooling.

## Acceptance Criteria
- [ ] One guest switched to lanes first (`scripts/mac-vm/provision.sh HOST` from this branch), trialled pinned with `HEALTHTRACKER_MAC_HOSTS`; the second switched once the first passes the core trials (or when the PR merges, if other agents depend on it).
- [ ] Evidence (timestamped output lines) for: three lanes overlapping on one guest (plan step 2); exclusion of two jobs in one lane and of two jobs from one worktree (steps 4-5); whole-VM `sh` waiting and blocking (step 6); deadline exit 75 (step 7); `packages PKG --filter`, `packages` alone, unknown package (step 8); waiting across both guests (step 9); exit 75 when neither guest is reachable (`HEALTHTRACKER_MAC_HOSTS="nosuch1 nosuch2"`); old scripts blocked with 75 (step 10); cleanup keeps an in-use checkout and the holder file names the job (step 11); stopping one stuck job (step 12).
- [ ] Whatever of plan step 3 (interference trial) was run, with results; anything not run is listed as unverified.
- [ ] `shellcheck` and `bash -n` clean on the four scripts after any fixes.

## Technical Requirements
SSH to the guests; `scripts/mac-vm/run.sh`; extra git worktrees of this branch for distinct checkouts.

## Input Dependencies
Tasks 1, 2, 3.

## Output Artifacts
A validation log (in the report back to the coordinator, not a file) and any script fixes.

## Implementation Notes
<details>
Other agents use the guests. Never kill a job you didn't start, never remove another checkout, and switch a guest only through `provision.sh` (which waits for a running old job via the old lock). If `utm-mac-2` shows the stuck `universalAccessAuthWarn` screen-recording dialog, note it.
</details>
