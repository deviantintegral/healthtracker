---
id: 5
group: "mac-vm"
dependencies: [3]
status: "completed"
created: 2026-12-05
skills:
  - bash
complexity_score: 5
execution_profile: "docs-and-config"
---
# Mac VM cleanup, build preset and evidence option

## Objective
The guests prune old checkouts, DerivedData and unavailable simulators under the lock; a `build` preset runs CI's warnings check; the test presets use the selection script and the per-test allowances.

## Skills Required
Bash 3.2.

## Acceptance Criteria
- [ ] `run.sh` marks the checkout as used when it syncs; `guest-run.sh` marks it again when the job starts.
- [ ] Cleanup runs under the lock before the job: it removes checkouts unused for 3 days; while free space is under 25 GiB it removes more, least recently used first; it never removes one used in the last hour or the running one; it removes DerivedData whose project is gone; it deletes unavailable simulators; it reports what it removed and the free space; it warns when the floor can't be reached; it never fails the job.
- [ ] `build` preset: generate, `build-for-testing` for macOS and the iPhone simulator with result bundles, and `.github/scripts/check-build-warnings.sh` on each. Fails on a compile error or any warning; runs no tests.
- [ ] `macos`, `ios` and `ipad` build, check warnings, then test without building. They run the gate by default; `--evidence` includes every evidence test; explicit `-only-testing:` arguments still work. They pass the per-test allowances.
- [ ] shellcheck-clean. Checked on a Mac VM: `build` passes on a clean tree and fails with a deliberate warning; cleanup output read on both guests.

## Technical Requirements
`scripts/mac-vm/guest-run.sh`, `scripts/mac-vm/run.sh`.

## Input Dependencies
Task 3.

## Output Artifacts
Updated VM scripts.

## Implementation Notes
<details>
Measure `~/Library/Developer/CoreSimulator` before pruning anything beyond unavailable devices.
</details>
