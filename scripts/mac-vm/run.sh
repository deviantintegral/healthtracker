#!/usr/bin/env bash
# Runs a build or test job on a Mac VM from the Linux VM: picks a reachable,
# free guest, syncs this checkout (including uncommitted changes) to it, and
# runs guest-run.sh there. Output streams back as the job runs.
#
# Usage: scripts/mac-vm/run.sh PRESET [ARGS...]
#   Presets: packages, build, macos, ios, ipad, all, sh CMD... (see
#   guest-run.sh). macos and ios run the gate tests; add --evidence for
#   every evidence test too, or --changed to select as a PR would: the
#   files this branch changed (since its merge base with origin/main, with
#   uncommitted and untracked files) go to the guest's ui-test-selection.sh,
#   as CI's `changes` job does. If no merge base is found, every gate test
#   runs instead.
#   scripts/mac-vm/run.sh --print-changed prints that file list and exits.
#
# Exit status:
#   75  No Mac VM was reachable (or none freed up in time, or, for macos
#       and all, none had a working display). Nothing was tested: fall
#       back to pushing and let CI test it.
#   *   The job's own status.
#
# Environment:
#   HEALTHTRACKER_MAC_HOSTS  SSH hosts to try, in order (default: the
#                            utm-mac-* hosts in ~/.ssh/config)
#   HEALTHTRACKER_MAC_WAIT   Seconds to wait when every guest is busy
#                            (default 1800)
#   The job's build gets HEALTHTRACKER_GIT_COMMIT: the host's HEAD commit,
#   with -dirty appended when there are uncommitted changes (the guest has
#   no .git), so Debug builds on the guest show it.
#
# See docs/mac-vm.md.

set -uo pipefail

# By default, every utm-mac-* host that connect.sh added to ~/.ssh/config.
default_hosts=$(awk '$1 == "Host" && $2 ~ /^utm-mac-/ { print $2 }' "$HOME/.ssh/config" 2>/dev/null | tr '\n' ' ')
read -r -a hosts <<< "${HEALTHTRACKER_MAC_HOSTS:-$default_hosts}"
wait_seconds="${HEALTHTRACKER_MAC_WAIT:-1800}"
unavailable=75

[ $# -gt 0 ] || { sed -n '6,15p' "$0" >&2; exit 2; }

root=$(git -C "$(dirname "$0")" rev-parse --show-toplevel) || exit 1

# Prints the files this branch changed, one per line, sorted and unique:
# tracked files that differ from the merge base with origin/main (committed
# and uncommitted changes, including deletions, and both names of a
# rename), plus untracked files that aren't ignored. Fails when there is
# no merge base. These are the paths ui-test-selection.sh expects.
changed_files() {
  local base
  base=$(git -C "$root" merge-base origin/main HEAD 2>/dev/null) || return 1
  {
    git -C "$root" -c core.quotePath=false diff -M --name-status "$base" |
      awk -F'\t' '{ for (i = 2; i <= NF; i++) print $i }'
    git -C "$root" -c core.quotePath=false ls-files --others --exclude-standard
  } | sort -u
}

if [ "$1" = --print-changed ]; then
  changed_files
  exit
fi
# One directory per checkout, so worktrees keep their own build caches.
name=$(basename "$root" | tr -c 'A-Za-z0-9._\n-' '_')
remote_dir="healthtracker-jobs/$name"
ssh_opts=(-o BatchMode=yes -o ConnectTimeout=5 -o ServerAliveInterval=30 -o ServerAliveCountMax=3)

# macOS UI tests need the guest's display. When the host Mac turns its
# displays off and on, UTM reconfigures each guest's display at the same
# moment (WindowServer logs a temporary virtual display), and macOS in the
# guest sometimes comes back with no main display: CGMainDisplayID() is 0
# and the only screen sits above the origin. XCTest then reports every
# element as "not hittable" or clicks nothing. Such a guest is skipped for
# jobs that run macOS UI tests; a restart of the guest fixes it.
needs_display=""
case "$1" in macos | all) needs_display=1 ;; esac
display_check=''
if [ -n "$needs_display" ]; then
  # shellcheck disable=SC2016 # expanded on the guest
  display_check='
     main=$(sudo -n launchctl asuser "$(id -u)" osascript -l JavaScript -e "ObjC.import(\"CoreGraphics\"); var m = \$.CGMainDisplayID(); (m != 0 && \$.CGDisplayIsActive(m) == 1) ? \"ok\" : \"bad\"" 2>/dev/null)
     [ "$main" = ok ] || { echo nodisplay; exit 0; }'
fi

# Find a guest that is up and provisioned, preferring one whose lock is
# free. If all are busy, wait on the first one that is up.
up=()
chosen=""
for host in "${hosts[@]}"; do
  # shellcheck disable=SC2029 # $display_check is expanded here on purpose
  state=$(ssh "${ssh_opts[@]}" "$host" \
    "test -f healthtracker-jobs/.ready || { echo unprovisioned; exit 0; }
     $display_check
     if lockf -t 0 healthtracker-jobs/.lock true; then echo free; else echo busy; fi" 2>/dev/null)
  case "$state" in
    free) chosen="$host"; break ;;
    busy) up+=("$host"); echo "mac-vm: $host is busy" >&2 ;;
    unprovisioned) echo "mac-vm: $host is up but not provisioned (run provision.sh)" >&2 ;;
    nodisplay) echo "mac-vm: $host has no working main display, so it can't run macOS UI tests (restart that VM; see docs/mac-vm.md)" >&2 ;;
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
    --exclude=/.git --exclude=/.claude/worktrees --exclude=/.last-used --exclude=/.changed-files \
    --filter=':- .gitignore' \
    "$root/" "$chosen:$remote_dir/"; then
  echo "mac-vm: sync to $chosen failed; nothing was run. Fall back to pushing for CI." >&2
  exit "$unavailable"
fi

# --changed: the guest's copy has no .git, so compute the list here and
# send it as a file. It goes over ssh after the sync rather than inside the
# synced tree, so it never shows up in this checkout's git status, can't be
# deleted by the sync, and has no command-line length limit. guest-run.sh
# reads it from the checkout's root (.changed-files); the rsync above never
# touches it.
args=("$@")
case "$1" in
  macos | ios)
    has_changed=""
    for arg in "$@"; do [ "$arg" = --changed ] && has_changed=1; done
    if [ -n "$has_changed" ]; then
      if list=$(changed_files); then
        # shellcheck disable=SC2029 # expanded here on purpose
        if ! printf '%s' "$list" | ssh "${ssh_opts[@]}" "$chosen" "cat > $remote_dir/.changed-files"; then
          echo "mac-vm: couldn't send the changed-file list to $chosen; nothing was run. Fall back to pushing for CI." >&2
          exit "$unavailable"
        fi
        if [ -n "$list" ]; then count=$(printf '%s\n' "$list" | wc -l | tr -d ' '); else count=0; fi
        echo "mac-vm: sent $count changed file(s) for test selection" >&2
        [ "$count" -eq 0 ] && echo "mac-vm: no changes found, so every gate test will run" >&2
      else
        echo "mac-vm: no merge base with origin/main (fetch it?); running every gate test instead of a narrow selection" >&2
        args=()
        for arg in "$@"; do [ "$arg" = --changed ] || args+=("$arg"); done
      fi
    fi
    ;;
esac

printf -v job '%q ' "${args[@]}"
# The guest's copy has no .git, so pass the host's commit (with -dirty when
# there are uncommitted changes) for the Debug build to show (plan 50).
commit=$(git -C "$root" rev-parse HEAD 2>/dev/null || true)
if [ -n "$commit" ] && [ -n "$(git -C "$root" status --porcelain 2>/dev/null)" ]; then
  commit="$commit-dirty"
fi
printf -v commit_q '%q' "$commit"
# The .last-used mark tells the guest's cleanup this checkout is in use,
# also while the job waits for the lock (see guest-run.sh).
# shellcheck disable=SC2029 # expanded here on purpose; $job is quoted
ssh "${ssh_opts[@]}" "$chosen" \
  "touch $remote_dir/.last-used && export HEALTHTRACKER_GIT_COMMIT=$commit_q && exec /bin/bash $remote_dir/scripts/mac-vm/guest-run.sh --wait $wait_seconds $job"
status=$?
if [ "$status" -eq 255 ]; then
  echo "mac-vm: lost the connection to $chosen; the job's result is unknown. Fall back to pushing for CI." >&2
  exit "$unavailable"
fi
if [ "$status" -eq "$unavailable" ]; then
  echo "mac-vm: $chosen stayed busy for ${wait_seconds}s; nothing was run. Fall back to pushing for CI." >&2
fi
exit "$status"
