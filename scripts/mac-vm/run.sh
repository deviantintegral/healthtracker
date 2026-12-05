#!/usr/bin/env bash
# Runs a build or test job on a Mac VM from the Linux VM: picks a reachable,
# free guest, syncs this checkout (including uncommitted changes) to it, and
# runs guest-run.sh there. Output streams back as the job runs.
#
# Usage: scripts/mac-vm/run.sh PRESET [ARGS...]
#   Presets: packages, build, macos, ios, ipad, all, sh CMD... (see
#   guest-run.sh). macos and ios run the gate tests; add --evidence for
#   every evidence test too.
#
# Exit status:
#   75  No Mac VM was reachable (or none freed up in time). Nothing was
#       tested: fall back to pushing and let CI test it.
#   *   The job's own status.
#
# Environment:
#   HEALTHTRACKER_MAC_HOSTS  SSH hosts to try, in order (default: the
#                            utm-mac-* hosts in ~/.ssh/config)
#   HEALTHTRACKER_MAC_WAIT   Seconds to wait when every guest is busy
#                            (default 1800)
#
# See docs/mac-vm.md.

set -uo pipefail

# By default, every utm-mac-* host that connect.sh added to ~/.ssh/config.
default_hosts=$(awk '$1 == "Host" && $2 ~ /^utm-mac-/ { print $2 }' "$HOME/.ssh/config" 2>/dev/null | tr '\n' ' ')
read -r -a hosts <<< "${HEALTHTRACKER_MAC_HOSTS:-$default_hosts}"
wait_seconds="${HEALTHTRACKER_MAC_WAIT:-1800}"
unavailable=75

[ $# -gt 0 ] || { sed -n '6,9p' "$0" >&2; exit 2; }

root=$(git -C "$(dirname "$0")" rev-parse --show-toplevel) || exit 1
# One directory per checkout, so worktrees keep their own build caches.
name=$(basename "$root" | tr -c 'A-Za-z0-9._\n-' '_')
remote_dir="healthtracker-jobs/$name"
ssh_opts=(-o BatchMode=yes -o ConnectTimeout=5 -o ServerAliveInterval=30 -o ServerAliveCountMax=3)

# Find a guest that is up and provisioned, preferring one whose lock is
# free. If all are busy, wait on the first one that is up.
up=()
chosen=""
for host in "${hosts[@]}"; do
  state=$(ssh "${ssh_opts[@]}" "$host" \
    'test -f healthtracker-jobs/.ready || { echo unprovisioned; exit 0; }
     if lockf -t 0 healthtracker-jobs/.lock true; then echo free; else echo busy; fi' 2>/dev/null)
  case "$state" in
    free) chosen="$host"; break ;;
    busy) up+=("$host"); echo "mac-vm: $host is busy" >&2 ;;
    unprovisioned) echo "mac-vm: $host is up but not provisioned (run provision.sh)" >&2 ;;
    *) echo "mac-vm: $host is unreachable" >&2 ;;
  esac
done
if [ -z "$chosen" ]; then
  if [ ${#up[@]} -eq 0 ]; then
    echo "mac-vm: no Mac VM available; nothing was run. Fall back to pushing for CI." >&2
    exit "$unavailable"
  fi
  chosen="${up[0]}"
  echo "mac-vm: every guest is busy; waiting up to ${wait_seconds}s for $chosen" >&2
fi

# Mark the checkout as used before syncing, so another job's cleanup on
# the guest doesn't remove it mid-sync (see guest-run.sh).
# shellcheck disable=SC2029 # expanded here on purpose
if ! ssh "${ssh_opts[@]}" "$chosen" "mkdir -p $remote_dir && touch $remote_dir/.last-used"; then
  echo "mac-vm: couldn't reach $chosen; nothing was run. Fall back to pushing for CI." >&2
  exit "$unavailable"
fi
echo "mac-vm: syncing $root to $chosen:$remote_dir" >&2
# Ignored files (.build, the generated project, Config/Local.xcconfig, ...)
# are neither sent nor deleted on the guest, so its caches survive. Deleting
# after the transfer matters: the guest reads each .gitignore to know what
# to protect, so it must have arrived first (with plain --delete, a first
# sync into a populated directory wiped .build).
if ! rsync -az --delete-after \
    -e "ssh ${ssh_opts[*]}" \
    --rsync-path=/opt/homebrew/bin/rsync \
    --exclude=/.git --exclude=/.claude/worktrees --exclude=/.last-used \
    --filter=':- .gitignore' \
    "$root/" "$chosen:$remote_dir/"; then
  echo "mac-vm: sync to $chosen failed; nothing was run. Fall back to pushing for CI." >&2
  exit "$unavailable"
fi

printf -v job '%q ' "$@"
# The .last-used mark tells the guest's cleanup this checkout is in use,
# also while the job waits for the lock (see guest-run.sh).
# shellcheck disable=SC2029 # expanded here on purpose; $job is quoted
ssh "${ssh_opts[@]}" "$chosen" \
  "touch $remote_dir/.last-used && exec /bin/bash $remote_dir/scripts/mac-vm/guest-run.sh --wait $wait_seconds $job"
status=$?
if [ "$status" -eq 255 ]; then
  echo "mac-vm: lost the connection to $chosen; the job's result is unknown. Fall back to pushing for CI." >&2
  exit "$unavailable"
fi
if [ "$status" -eq "$unavailable" ]; then
  echo "mac-vm: $chosen stayed busy for ${wait_seconds}s; nothing was run. Fall back to pushing for CI." >&2
fi
exit "$status"
