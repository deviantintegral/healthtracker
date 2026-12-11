---
id: 2
group: "guest-lanes"
dependencies: []
status: "completed"
created: 2026-12-10
skills:
  - bash-scripting
complexity_score: 3
execution_profile: "docs-and-config"
---
# Switch a guest to lanes in setup-guest.sh

## Objective
Make `scripts/mac-vm/setup-guest.sh` mark a guest as provisioned for lanes and block branches with the old scripts from it: write the new marker `~/healthtracker-jobs/.lanes/ready` and replace the old marker file `~/healthtracker-jobs/.ready` with a folder, after waiting for any running old-script job.

## Skills Required
bash-scripting (bash 3.2 on macOS, `lockf`).

## Acceptance Criteria
- [ ] "Preparing the job directory" step: `mkdir -p "$jobs_dir/.lanes/checkouts"`; then, holding the old lock (`lockf -k -t 3600 "$jobs_dir/.lock" ...`, which waits for a running old job to finish), removes a `.ready` FILE if present and creates `.ready` as a folder (idempotent when it is already a folder); then writes the date to `$jobs_dir/.lanes/ready`.
- [ ] Prints what it did ("Waiting for a running job with the old scripts to finish" only if the old lock is busy; "Blocked the old scripts' marker (.ready is now a folder)").
- [ ] Safe to run again; works with `set -euo pipefail` under bash 3.2.
- [ ] Comment explains why: old `run.sh` only uses guests where `test -f .ready` passes, so it reports "not provisioned" and exits 75; an old `setup-guest.sh` can't write the file back (`date > .ready` fails on a folder, `set -e`); the fix for such a branch is to take `main`. And how to go back (remove the folder, write the file, remove `.lanes/ready`).
- [ ] `provision.sh` needs no change unless something in it conflicts (it only `mkdir -p healthtracker-jobs` and copies setup-guest.sh into `healthtracker-jobs/`, which is fine).
- [ ] `shellcheck scripts/mac-vm/setup-guest.sh scripts/mac-vm/provision.sh` and `bash -n` report nothing.

## Technical Requirements
macOS `lockf(1)`: `lockf [-k] [-t seconds] file command...`; exit 75 on timeout.

## Input Dependencies
The lane protocol in task 01 (`01--guest-lanes-in-guest-run.md`, "Lane protocol"): marker paths `J/.lanes/ready` (new, file) and `J/.ready` (old, becomes a folder).

## Output Artifacts
Updated `scripts/mac-vm/setup-guest.sh` (and `provision.sh` only if needed).

## Implementation Notes
<details>

Replace the current block:
```
step "Preparing the job directory"
mkdir -p "$jobs_dir"
# run.sh only uses guests with this marker.
date -u +%Y-%m-%dT%H:%M:%SZ > "$jobs_dir/.ready"
```
with something like:
```
step "Preparing the job directory"
mkdir -p "$jobs_dir/.lanes/checkouts"
# ... comment ...
if [ ! -d "$jobs_dir/.ready" ]; then
  if ! lockf -k -t 0 "$jobs_dir/.lock" true 2>/dev/null; then
    echo "Waiting for a running job with the old scripts to finish"
  fi
  lockf -k -t 3600 "$jobs_dir/.lock" /bin/sh -c 'rm -f "$1/.ready" && mkdir "$1/.ready"' sh "$jobs_dir"
  echo "Blocked the old scripts' marker (.ready is now a folder)"
fi
date -u +%Y-%m-%dT%H:%M:%SZ > "$jobs_dir/.lanes/ready"
```
Note: the old scripts' `lockf` (no `-k`) removes `.lock` after each job; that's fine, `lockf -k` recreates it.

Don't run it on the real guests: the coordinator switches guests during validation. Verify with shellcheck and `bash -n` only. Commit nothing; report a short summary.
</details>
