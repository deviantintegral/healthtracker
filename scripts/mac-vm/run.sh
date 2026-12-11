#!/usr/bin/env bash
# Runs a build or test job on a Mac VM from the Linux VM: picks a reachable,
# free guest, syncs this checkout (including uncommitted changes) to it, and
# runs guest-run.sh there. Output streams back as the job runs.
#
# Usage: scripts/mac-vm/run.sh PRESET [ARGS...]
#   Presets: packages [PACKAGE [SWIFT TEST ARGS...]], build, macos, ios,
#   ipad, all, sh CMD... (see guest-run.sh). `packages` runs all four
#   packages; `packages HealthStore --filter Backup` runs one package's
#   tests, with extra swift test arguments. macos and ios run the gate
#   tests; add --evidence for every evidence test too, or --changed to
#   select as a PR run would: the files this branch changed (since its
#   merge base with origin/main, with uncommitted and untracked files) go
#   to the guest's ui-test-selection.sh, as CI's `changes` job does, and
#   that script decides what runs.
#   scripts/mac-vm/run.sh --print-changed prints that file list and exits.
#
# Lanes: a guest runs jobs side by side when they use different lanes:
#   macos (macOS UI tests), simulator (ios and ipad tests) and compile
#   (builds and package tests). `sh` and `all` take the whole guest. This
#   script polls every listed guest about every 10 seconds and starts on
#   the first one whose lane (and this checkout) is free.
#
# Exit status:
#   75  No Mac VM was reachable (or no lane freed up in time, or, for macos
#       and all, none had a working display). Nothing was tested: fall
#       back to pushing and let CI test it.
#   *   The job's own status.
#
# Environment:
#   HEALTHTRACKER_MAC_HOSTS  SSH hosts to try, in order (default: the
#                            utm-mac-* hosts in ~/.ssh/config)
#   HEALTHTRACKER_MAC_WAIT   Seconds to wait for a free lane, from the start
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

[ $# -gt 0 ] || { sed -n '6,22p' "$0" >&2; exit 2; }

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

# The lane this preset uses, as a hint for the probe (guest-run.sh decides;
# an unknown preset gets its usage message from guest-run.sh).
lane=""
case "$1" in
  macos) lane=macos ;;
  ios | ipad) lane=simulator ;;
  sh | all) lane="" ;;
  *) lane=compile ;;
esac
whole=""
case "$1" in sh | all) whole=1 ;; esac

jobs_dir=healthtracker-jobs
lanes_dir="$jobs_dir/.lanes"
checkout_lock="$lanes_dir/checkouts/$name.lock"

# One ssh per guest per poll. Prints one line: unprovisioned, nodisplay,
# "busy REASON" or "free N" (N lanes in use; lane jobs also need theirs
# free). Only a hint: guest-run.sh takes the locks and has the final say.
# Kept POSIX-sh friendly: the guest's login shell is zsh or bash 3.2.
probe() {
  local host=$1 lane_check='' cmd
  if [ -z "$whole" ]; then
    lane_check="lockf -k -t 0 $lane.lock true 2>/dev/null || { echo \"busy \$(holder $lane)\"; exit 0; }"
  fi
  cmd="test -f $lanes_dir/ready || { echo unprovisioned; exit 0; }
     $display_check
     cd $lanes_dir || exit 0
     holder() { head -n 1 \"\$1.holder\" 2>/dev/null; }
     mkdir -p checkouts
     lockf -k -t 0 checkouts/$name.lock true 2>/dev/null || { echo 'busy this worktree is in use by another job or sync'; exit 0; }
     lockf -k -t 0 gate.lock true 2>/dev/null || { echo \"busy the guest is closed for a whole-VM job (\$(holder gate))\"; exit 0; }
     n=0; for l in macos simulator compile; do lockf -k -t 0 \$l.lock true 2>/dev/null || n=\$((n+1)); done
     $lane_check
     echo \"free \$n\""
  # shellcheck disable=SC2029 # expanded here on purpose
  ssh "${ssh_opts[@]}" "$host" "$cmd" 2>/dev/null | head -n 1
}

started=$(date +%s)
deadline=$((started + wait_seconds))
declare -A last_state
waiting_said=""
races=0

while :; do
  candidates=()   # "host:n" in listed order
  up=0
  for host in "${hosts[@]}"; do
    state=$(probe "$host")
    # Print a host's state when it changes, not on every poll.
    case "$state" in
      free*) up=1; candidates+=("$host:${state#free }"); msg="" ;;
      busy*) up=1; msg="$host is busy: ${state#busy }" ;;
      unprovisioned) msg="$host is up but not provisioned for lanes (run scripts/mac-vm/provision.sh $host; see docs/mac-vm.md)" ;;
      nodisplay) msg="$host has no working main display, so it can't run macOS UI tests (restart that VM; see docs/mac-vm.md)" ;;
      *) msg="$host is unreachable" ;;
    esac
    if [ "${last_state[$host]-unset}" != "$state" ]; then
      last_state[$host]=$state
      [ -n "$msg" ] && echo "mac-vm: $msg" >&2
    fi
  done
  if [ "$up" -eq 0 ]; then
    echo "mac-vm: no Mac VM available; nothing was run. Fall back to pushing for CI." >&2
    exit "$unavailable"
  fi

  chosen=""
  if [ ${#candidates[@]} -gt 0 ]; then
    chosen=${candidates[0]%:*}
    if [ -n "$whole" ]; then
      # Whole-VM job: the guest with the fewest lanes in use (ties: listed order).
      best=""
      for c in "${candidates[@]}"; do
        n=${c##*:}
        if [ -z "$best" ] || [ "$n" -lt "$best" ]; then best=$n; chosen=${c%:*}; fi
      done
    fi
  fi

  if [ -n "$chosen" ]; then
    # Mark the checkout as used before syncing, so another job's cleanup on
    # the guest doesn't remove it mid-sync (see guest-run.sh).
    # shellcheck disable=SC2029 # expanded here on purpose
    if ! ssh "${ssh_opts[@]}" "$chosen" "mkdir -p $remote_dir $lanes_dir/checkouts && touch $remote_dir/.last-used"; then
      echo "mac-vm: couldn't reach $chosen; nothing was run. Fall back to pushing for CI." >&2
      exit "$unavailable"
    fi
    echo "mac-vm: syncing $root to $chosen:$remote_dir" >&2
    # Ignored files (.build, the generated project, Config/Local.xcconfig, ...)
    # are neither sent nor deleted on the guest, so its caches survive. Deleting
    # after the transfer matters: the guest reads each .gitignore to know what
    # to protect, so it must have arrived first (with plain --delete, a first
    # sync into a populated directory wiped .build). The guest's rsync runs
    # under the checkout's lock, so a sync never overlaps a job in it.
    busy_sync=""
    sync_errors=$(mktemp)
    if ! rsync -az --delete-after \
        -e "ssh ${ssh_opts[*]}" \
        --rsync-path="lockf -k -t 0 $checkout_lock /opt/homebrew/bin/rsync" \
        --exclude=/.git --exclude=/.claude/worktrees --exclude=/.last-used --exclude=/.changed-files \
        --filter=':- .gitignore' \
        "$root/" "$chosen:$remote_dir/" 2>"$sync_errors"; then
      cat "$sync_errors" >&2
      # The guest's lockf says "already locked" when another job or sync
      # holds the checkout: a lost race, not a failure.
      if grep -q "already locked" "$sync_errors"; then
        busy_sync=1
      else
        rm -f "$sync_errors"
        echo "mac-vm: sync to $chosen failed; nothing was run. Fall back to pushing for CI." >&2
        exit "$unavailable"
      fi
    else
      cat "$sync_errors" >&2
    fi
    rm -f "$sync_errors"

    if [ -z "$busy_sync" ]; then
      # --changed: the guest's copy has no .git, so compute the list here and
      # send it as a file. It goes over ssh after the sync rather than inside the
      # synced tree, so it never shows up in this checkout's git status, can't be
      # deleted by the sync, and has no command-line length limit. guest-run.sh
      # reads it from the checkout's root (.changed-files); the rsync above never
      # touches it. It's written under the checkout's lock, like the sync, so it
      # never changes under a job from this worktree that is reading it.
      args=("$@")
      case "$1" in
        macos | ios)
          has_changed=""
          for arg in "$@"; do [ "$arg" = --changed ] && has_changed=1; done
          if [ -n "$has_changed" ]; then
            if list=$(changed_files); then
              # shellcheck disable=SC2029 # expanded here on purpose
              printf '%s' "$list" | ssh "${ssh_opts[@]}" "$chosen" \
                "lockf -k -s -t 0 $checkout_lock /bin/sh -c 'cat > $remote_dir/.changed-files'"
              sent=$?
              if [ "$sent" -eq 75 ]; then
                busy_sync=1
              elif [ "$sent" -ne 0 ]; then
                echo "mac-vm: couldn't send the changed-file list to $chosen; nothing was run. Fall back to pushing for CI." >&2
                exit "$unavailable"
              else
                if [ -n "$list" ]; then count=$(printf '%s\n' "$list" | wc -l | tr -d ' '); else count=0; fi
                echo "mac-vm: sent $count changed file(s) for test selection" >&2
                [ "$count" -eq 0 ] && echo "mac-vm: no changes found; the selection script decides what runs, as for an empty PR" >&2
              fi
            else
              echo "mac-vm: no merge base with origin/main (fetch it?); running without --changed" >&2
              args=()
              for arg in "$@"; do [ "$arg" = --changed ] || args+=("$arg"); done
            fi
          fi
          ;;
      esac
    fi

    if [ -z "$busy_sync" ]; then
      printf -v job '%q ' "${args[@]}"
      # The guest's copy has no .git, so pass the host's commit (with -dirty when
      # there are uncommitted changes) for the Debug build to show (plan 50).
      commit=$(git -C "$root" rev-parse HEAD 2>/dev/null || true)
      if [ -n "$commit" ] && [ -n "$(git -C "$root" status --porcelain 2>/dev/null)" ]; then
        commit="$commit-dirty"
      fi
      printf -v commit_q '%q' "$commit"
      remaining=$((deadline - $(date +%s)))
      [ "$remaining" -ge 1 ] || remaining=1
      # The .last-used mark tells the guest's cleanup this checkout is in use,
      # also while the job waits for a lock (see guest-run.sh).
      # shellcheck disable=SC2029 # expanded here on purpose; $job is quoted
      ssh "${ssh_opts[@]}" "$chosen" \
        "touch $remote_dir/.last-used && export HEALTHTRACKER_GIT_COMMIT=$commit_q && exec /bin/bash $remote_dir/scripts/mac-vm/guest-run.sh --wait $remaining $job"
      status=$?
      if [ "$status" -eq 255 ]; then
        echo "mac-vm: lost the connection to $chosen; the job's result is unknown. Fall back to pushing for CI." >&2
        exit "$unavailable"
      fi
      [ "$status" -ne "$unavailable" ] && exit "$status"
    fi
    # Lost a race: the lane or checkout was taken after the probe, so
    # nothing ran. Poll again while time is left.
    if [ "$(date +%s)" -lt "$deadline" ]; then
      echo "mac-vm: $chosen got busy before the job started; trying again" >&2
      races=$((races + 1))
      last_state[$chosen]=""
      # No pause after the first lost race; later ones wait like a normal poll.
      [ "$races" -le 1 ] && continue
    else
      echo "mac-vm: $chosen stayed busy for ${wait_seconds}s; nothing was run. Fall back to pushing for CI." >&2
      exit "$unavailable"
    fi
  elif [ -z "$waiting_said" ]; then
    waiting_said=1
    echo "mac-vm: waiting up to ${wait_seconds}s for a free lane on ${hosts[*]}" >&2
  fi

  now=$(date +%s)
  if [ "$now" -ge "$deadline" ]; then
    echo "mac-vm: no lane came free within ${wait_seconds}s; nothing was run. Fall back to pushing for CI." >&2
    exit "$unavailable"
  fi
  pause=10
  [ $((deadline - now)) -lt "$pause" ] && pause=$((deadline - now))
  sleep "$pause"
done
