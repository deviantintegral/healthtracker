---
id: 3
group: "host-polling"
dependencies: []
status: "completed"
created: 2026-12-10
skills:
  - bash-scripting
complexity_score: 6
complexity_notes: "One file, one skill, but a polling loop with a deadline, races and several exit paths. The protocol in task 01 fixes the contract, so it runs beside task 01."
execution_profile: "standard-implementation"
---
# run.sh polls every guest and starts on the first free lane

## Objective
Rewrite the guest choice in `scripts/mac-vm/run.sh` so it polls every listed guest until `HEALTHTRACKER_MAC_WAIT` runs out, starts on the first guest whose lane (and this worktree's checkout) is free, goes back to polling when it loses a race, syncs under the checkout lock, and prints who holds a busy lane once per change.

## Skills Required
bash-scripting (bash 5 on Linux; ssh, rsync).

## Acceptance Criteria
- [ ] Implements the host side of the **Lane protocol** in task 01 (`01--guest-lanes-in-guest-run.md`): new marker check `healthtracker-jobs/.lanes/ready`, probe, rsync wrapped in the checkout lock, `--wait` = remaining seconds.
- [ ] One deadline: `HEALTHTRACKER_MAC_WAIT` seconds (default 1800) from start. Polls about every 10 s.
- [ ] Exit 75 at once (first poll) when no listed guest is reachable and provisioned (or, for `macos` and `all`, none has a working display). Exit 75 at the deadline. Exit 75 when a sync fails for a reason other than the checkout being busy, or the connection drops (ssh 255). A guest-run 75 before the deadline means "lost the race / busy": print it and keep polling; at or after the deadline: exit 75 with "nothing was run".
- [ ] Lane jobs: the first guest (in listed order) whose probe says `free` is used. Whole-VM jobs (`sh`, `all`): among guests whose probe says `free N`, the one with the smallest N (ties: listed order); the guest then waits on the guest side up to the remaining time.
- [ ] Busy messages: `mac-vm: HOST is busy: <holder text>` printed only when a host's state text changes, not on every poll. Prints once `mac-vm: waiting up to Ns for a free lane on HOST1 HOST2`.
- [ ] `HEALTHTRACKER_MAC_HOSTS` still limits and orders the guests; with one guest, waits on that one only.
- [ ] Usage text (header) names the lanes, shows `packages [PACKAGE [SWIFT TEST ARGS...]]` (e.g. `packages HealthStore --filter Backup`), and uses neutral `--changed` wording (no "every gate test" fallback claim; say the list goes to ui-test-selection.sh, which selects as a PR run would). The `sed -n 'A,Bp' "$0"` usage range matches the header. Messages that say "every gate test will run" when the list is empty or there is no merge base are reworded neutrally (e.g. "no changes found; the selection script decides what runs as for an empty PR" / "no merge base with origin/main (fetch it?); running without --changed").
- [ ] `shellcheck scripts/mac-vm/run.sh` and `bash -n` report nothing; `scripts/mac-vm/run.sh` with no args prints the usage and exits 2; `HEALTHTRACKER_MAC_HOSTS=nosuchhost scripts/mac-vm/run.sh build; echo $?` prints the unreachable line and `75` within seconds.

## Technical Requirements
Linux bash 5; ssh with BatchMode; rsync with `--rsync-path`.

## Input Dependencies
Task 01's Lane protocol (read the "Lane protocol" section of `01--guest-lanes-in-guest-run.md` first). Task 01 implements the guest side in parallel; don't edit `guest-run.sh`.

## Output Artifacts
Updated `scripts/mac-vm/run.sh`.

## Implementation Notes
<details>

Preset to the lane to probe (a hint only; guest-run.sh is the authority):
`macos`→macos, `ios`|`ipad`→simulator, `packages`|`build`→compile, `sh`|`all`→whole. Anything else: let guest-run.sh print the usage (probe as compile).

Probe command (one ssh per guest per poll, `ssh_opts` as now, output one line; `J=healthtracker-jobs`, NAME = this checkout's name as computed now):
```
test -f J/.lanes/ready || { echo unprovisioned; exit 0; }
$display_check            # unchanged, for macos and all
cd J/.lanes || exit 0
holder() { cat "$1.holder" 2>/dev/null | head -n 1; }
mkdir -p checkouts
lockf -k -t 0 checkouts/NAME.lock true 2>/dev/null || { echo "busy this worktree's checkout is in use by another job or sync"; exit 0; }
lockf -k -t 0 gate.lock true 2>/dev/null || { echo "busy the guest is closed for a whole-VM job ($(holder gate))"; exit 0; }
n=0; for l in macos simulator compile; do lockf -k -t 0 $l.lock true 2>/dev/null || n=$((n+1)); done
# lane jobs:
lockf -k -t 0 LANE.lock true 2>/dev/null || { echo "busy $(holder LANE)"; exit 0; }
echo "free $n"
```
(For whole-VM jobs skip the LANE check and just echo `free $n`.) Guests run bash 3.2 / zsh as login shell: keep the probe POSIX-sh friendly. `NAME` must be safe in the remote command: it is already restricted to `[A-Za-z0-9._-]`.

Loop sketch:
```
start=$(date +%s); deadline=$((start + wait_seconds)); first=1
declare -A last_state   # bash 5 on Linux is fine here
while :; do
  candidates=(); up=0
  for host in "${hosts[@]}"; do probe; case state in
     free*) up=1; candidates+=("$host:${n}") ;;
     busy*) up=1; print-if-changed ;;
     unprovisioned|nodisplay|unreachable) print-if-changed ;;
  esac; done
  [ $up -eq 0 ] && { echo "no Mac VM available; nothing was run..."; exit 75; }   # whenever all are down, not just first poll
  pick host (lane: first candidate; whole: least n)
  if picked: prepare (mkdir -p J/NAME J/.lanes/checkouts && touch J/NAME/.last-used); sync; changed-files; run guest-run with --wait $((deadline-now)) (at least 1)
     status 255 → exit 75 (lost connection)
     status 75 → if now < deadline: echo "mac-vm: HOST got busy before the job started; trying again"; continue polling (no sleep needed the first time); else exit 75 "stayed busy"
     other → exit status
  now >= deadline → exit 75 "no lane came free within Ns; nothing was run..."
  first poll and no free: echo waiting line once
  sleep 10 (but not past the deadline)
done
```

Sync: keep the rsync options; change `--rsync-path=/opt/homebrew/bin/rsync` to `--rsync-path="lockf -k -t 0 healthtracker-jobs/.lanes/checkouts/$name.lock /opt/homebrew/bin/rsync"`. If rsync fails, re-probe that host's checkout lock (`ssh HOST lockf -k -t 0 healthtracker-jobs/.lanes/checkouts/NAME.lock true`): if busy (exit 75), treat as busy and keep polling; otherwise exit 75 "sync failed".

`.changed-files` write: keep as now (after the sync, before the job). The "no merge base" branch drops `--changed` as now; reword its message neutrally.

The final ssh command stays: `touch $remote_dir/.last-used && export HEALTHTRACKER_GIT_COMMIT=... && exec /bin/bash $remote_dir/scripts/mac-vm/guest-run.sh --wait $remaining $job`.

Remove the old "busy → wait on up[0]" logic entirely. Keep the comment explaining the display check.

Local checks only (Linux): shellcheck, bash -n, the no-args usage, and the unreachable-host 75 check. Do not run real jobs on the VMs (the guests aren't switched to lanes yet; a probe would just say "unprovisioned", which you may confirm with `HEALTHTRACKER_MAC_HOSTS=utm-mac-1 HEALTHTRACKER_MAC_WAIT=5 scripts/mac-vm/run.sh build` — it must exit 75 without syncing). Commit nothing; report a short summary.
</details>
