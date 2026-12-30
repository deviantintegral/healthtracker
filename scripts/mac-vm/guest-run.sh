#!/bin/bash
# The guest side of run.sh: runs one job in this checkout on the Mac guest,
# in its lane (see Lanes below). The commands mirror .github/workflows/ci.yml.
#
# macOS ships bash 3.2, so this script avoids bash 4 features.
#
# Usage: guest-run.sh [--wait SECONDS] PRESET [ARGS...]
#
# Presets:
#   packages [PKG [ARGS]]
#                 swift test for HealthStore, HealthSync, LabelScanning and
#                 HealthIntents, with warnings as errors (as in CI). With
#                 PKG, that package only, with ARGS passed on to swift test
#                 (for example: packages HealthStore --filter BackupTests)
#   build         build-for-testing for macOS and an iPhone simulator, and
#                 CI's build warnings check on each; runs no tests
#   macos [--evidence] [--changed] [ARGS]
#                 build, warnings check, then the tests on macOS. Gate tests
#                 only, unless --evidence (every evidence test too) or ARGS
#                 has -only-testing:. --changed selects as a PR run would:
#                 it hands the files listed in .changed-files (which run.sh
#                 writes from the host's git; one path per line) to
#                 .github/scripts/ui-test-selection.sh, as CI does. ARGS go
#                 to xcodebuild (for example
#                 -only-testing:HealthTrackerTests/SomeTests) and override
#                 the selection. A run with -only-testing: that ran no test
#                 fails.
#   ios [--evidence] [--changed] [ARGS]
#                 the same on an iPhone simulator
#   ipad [ARGS]   the same on the iPad simulator CI picks, with CI's full
#                 iPad list unless ARGS has -only-testing: (no --changed)
#   all           packages, macos and ios, reporting every failure
#   sh CMD...     any command, from the checkout's root
#
# Lanes: a guest runs up to three jobs at once, one in each lane:
#   macos       the macos preset (one GUI session, one app container)
#   simulator   ios and ipad (one booted simulator)
#   compile     packages, build, and the build step of macos, ios and
#               ipad, which holds it only while it builds
# Every build step runs at lower priority (nice 10). sh and all take the
# whole guest: they close the gate to new jobs, wait for the running ones
# to end, then hold every lane. A job also holds its checkout's lock, so a
# worktree runs one job at a time on a guest. Locks and holder files live
# in ~/healthtracker-jobs/.lanes (HEALTHTRACKER_JOBS_DIR moves the jobs
# folder, for testing this script).
#
# Before the job, old checkouts and their build caches are removed (see
# clean_up below).
#
# Exit status: the job's status, except 75, which means nothing ran: the
# checkout, the gate or the lane was busy (a lane job doesn't wait), or
# sh, all or a build step waited for its locks for SECONDS from the start
# (run.sh passes the time left to its deadline) in vain. A job's own 75 is
# reported as 1. A usage error exits 2 before any lock is taken.
usage_lines='7,54p'

# No `set -u`: bash 3.2 treats an empty "$@" as unbound.
set -o pipefail

jobs_dir="${HEALTHTRACKER_JOBS_DIR:-$HOME/healthtracker-jobs}"
lanes="$jobs_dir/.lanes"

# The lanes, in lock order. Each lane is a list of locks (files
# $lanes/NAME.lock), taken in this order everywhere: checkout, gate, macos,
# simulator, compile. Lanes run beside each other because each has its own
# lock. To make two lanes exclusive of each other, give the later lane the
# earlier one's lock too, keeping the order (for example
# simulator_lane="macos simulator"). Never give compile another lane's lock:
# macos, ios and ipad take compile while holding their own lane.
macos_lane="macos"
simulator_lane="simulator"
compile_lane="compile"
every_lane="macos simulator compile"

script_dir=$(cd "$(dirname "$0")" && pwd -P) || exit 1
script="$script_dir/$(basename "$0")"
checkout=$(cd "$script_dir/../.." && pwd -P) || exit 1
checkout_name=$(basename "$checkout")
cd "$checkout" || exit 1

# Seconds left of --wait, counted from the start of the outermost run.
remaining() {
  local left
  left=$((HEALTHTRACKER_GUEST_WAIT - ($(date +%s) - HEALTHTRACKER_GUEST_START)))
  [ "$left" -lt 0 ] && left=0
  echo "$left"
}

# The file each lock item uses.
lock_file() {
  case "$1" in
    checkout) echo "$lanes/checkouts/$checkout_name.lock" ;;
    *) echo "$lanes/$1.lock" ;;
  esac
}

# " (holder line)" for a lane or the gate, if it has a holder file.
holder_of() {
  local line
  line=$(head -n 1 "$lanes/$1.holder" 2>/dev/null) || return 0
  [ -n "$line" ] && printf ' (%s)' "$line"
}

write_holder() {
  local pgid
  pgid=$(ps -o pgid= -p $$ | tr -d ' ')
  printf '%s\n' "worktree=$checkout_name preset=$HEALTHTRACKER_GUEST_PRESET pid=$$ pgid=$pgid started=$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$lanes/$1.holder"
}

# Locks nest: lockf holds a lock while it runs a command, so taking the
# next lock means running this script again under lockf. `todo` lists the
# locks still to take; each run of the script takes the first and runs the
# script again with the rest, and the innermost run does the work ("$@").
# The env variables HEALTHTRACKER_GUEST_* carry the state between runs.
#
# `gate-check` isn't held: a lane job only checks that no sh or all job
# has closed the gate.
#
# How long a lock is waited for (HEALTHTRACKER_GUEST_WAITS):
#   ""     a lane job: not at all; busy prints the holder and exits 75
#   guest  sh and all: up to the time left (but the checkout not at all)
#   build  the build step of a UI job: up to the time left
todo=""
advance() {
  local item
  while [ -n "$todo" ]; do
    item=${todo%% *}
    if [ "$item" = "$todo" ]; then todo=""; else todo=${todo#* }; fi
    if [ "$item" = gate-check ]; then
      if ! lockf -k -s -t 0 "$lanes/gate.lock" true; then
        echo "guest-run: busy: gate$(holder_of gate)" >&2
        return 75
      fi
      continue
    fi
    take "$item" "$@"
    return
  done
  run_held "$@"
}

# lockf_next ITEM FILE MARKER TIMEOUT ARGS...: one attempt at ITEM's lock.
lockf_next() {
  local item="$1" file="$2" marker="$3" timeout="$4"
  shift 4
  HEALTHTRACKER_GUEST_STAGE=1 HEALTHTRACKER_GUEST_TOOK="$item" \
    HEALTHTRACKER_GUEST_TODO="$todo" HEALTHTRACKER_GUEST_MARKER="$marker" \
    HEALTHTRACKER_GUEST_HELD="$HEALTHTRACKER_GUEST_HELD $item" \
    lockf -k -s -t "$timeout" "$file" /bin/bash "$script" "$@"
}

# take ITEM ARGS...: runs this script with ARGS (and the rest of `todo`)
# while holding ITEM's lock. lockf's own 75 (the lock wasn't free) is told
# from the inner run's status by a marker file the inner run removes. It
# tries once at once, then, for sh, all and build steps, waits.
take() {
  local item="$1" file marker status timeout
  shift
  file=$(lock_file "$item")
  marker=$(mktemp "$lanes/.started.XXXXXX") || return 1
  lockf_next "$item" "$file" "$marker" 0 "$@"
  status=$?
  if [ "$status" -eq 75 ] && [ -e "$marker" ] && [ "$item" != checkout ] &&
    [ -n "${HEALTHTRACKER_GUEST_WAITS:-}" ]; then
    timeout=$(remaining)
    if [ "$HEALTHTRACKER_GUEST_WAITS" = build ]; then
      echo "guest-run: waiting up to ${timeout} s for the compile lane$(holder_of "$item")" >&2
    elif [ -z "${HEALTHTRACKER_GUEST_SAID_WAITING:-}" ]; then
      echo "guest-run: waiting for the running jobs on this guest to end" >&2
      export HEALTHTRACKER_GUEST_SAID_WAITING=1
    fi
    lockf_next "$item" "$file" "$marker" "$timeout" "$@"
    status=$?
  fi
  if [ -e "$marker" ]; then
    rm -f "$marker"
    if [ "$status" -ne 75 ]; then
      echo "guest-run: lockf failed on $file (status $status)" >&2
    elif [ "$item" = checkout ]; then
      echo "guest-run: busy: checkout ($checkout_name has a job or a sync running)" >&2
    elif [ -z "${HEALTHTRACKER_GUEST_WAITS:-}" ]; then
      echo "guest-run: busy: $item$(holder_of "$item")" >&2
    elif [ "$HEALTHTRACKER_GUEST_WAITS" = build ]; then
      echo "guest-run: the compile lane stayed busy; no test was run" >&2
    else
      echo "guest-run: the guest stayed busy, $item$(holder_of "$item"); nothing was run" >&2
    fi
  fi
  return "$status"
}

# with_compile_lane FUNCTION ARGS...: runs one of this script's functions
# while holding the compile lane, waiting up to the time left for it. A job
# that already holds it (build, packages, all) runs the function directly.
# Sets compile_lane_timed_out when it returns 75 because the lane stayed
# busy, so the job reports 75 (nothing ran) rather than its own failure.
compile_lane_timed_out=""
with_compile_lane() {
  local lock missing="" status
  for lock in $compile_lane; do
    case " $HEALTHTRACKER_GUEST_HELD " in
      *" $lock "*) ;;
      *) missing="$missing $lock" ;;
    esac
  done
  if [ -z "$missing" ]; then
    "$@"
    return
  fi
  todo=${missing# }
  HEALTHTRACKER_GUEST_WAITS=build advance --internal "$@"
  status=$?
  [ "$status" -eq 75 ] && compile_lane_timed_out=1
  return "$status"
}

# Removes what the guests would otherwise keep for ever. Jobs in the other
# lanes run beside it, so it has its own lock (a job skips cleanup while
# another job's runs), and it removes a checkout only while holding that
# checkout's lock: never one with a job or a sync running. A failure here
# never fails the job.
#   - Checkouts not used for 3 days, with their DerivedData.
#   - While free space is under the floor (25 GiB), more checkouts, least
#     recently used first.
#   - Never this job's checkout, nor one used in the last hour: run.sh
#     marks a checkout when it syncs it, and its job may not have started.
#   - DerivedData whose project no longer exists.
#   - Unavailable simulators, and the data of shut-down simulators no
#     preset uses.
# A checkout's last use is the time on its .last-used mark (see last_used
# for a checkout without one).
free_floor_gib=25
max_age_seconds=$((3 * 24 * 3600))
recent_seconds=3600
derived_data="$HOME/Library/Developer/Xcode/DerivedData"

free_gib() {
  df -g "$HOME" | awk 'NR == 2 { print $4 }'
}

last_used() {
  if [ -f "$1/.last-used" ]; then
    stat -f %m "$1/.last-used"
    return
  fi
  # A checkout synced by an older run.sh has no mark: take the newest of
  # the folder, its build output and its generated project.
  # (stat fails for the missing ones and still prints the others.)
  { stat -f %m "$1" "$1/build" "$1/HealthTracker.xcodeproj" 2>/dev/null || true; } | sort -n | tail -n 1
}

clean_up() {
  local me now dir used age removed=0 oldest oldest_used skip=""
  me=$(pwd -P)
  now=$(date +%s)
  echo "guest-run: cleanup: $(free_gib) GiB free before" >&2

  # Returns 1, keeping it, when a job or sync holds the checkout's lock.
  remove_checkout() {
    local status
    lockf -k -s -t 0 "$lanes/checkouts/$(basename "$1").lock" rm -rf "$1"
    status=$?
    if [ "$status" -eq 75 ]; then
      echo "guest-run: cleanup: keeping $1 (a job or sync is using it)" >&2
      return 1
    fi
    echo "guest-run: cleanup: removed $1 (last used $(( (now - $2) / 3600 )) h ago)" >&2
    removed=$((removed + 1))
    return 0
  }

  # The glob skips dot-folders such as .lanes.
  for dir in "$jobs_dir"/*/; do
    dir="${dir%/}"
    [ -d "$dir" ] || continue
    [ "$(cd "$dir" && pwd -P)" = "$me" ] && continue
    used=$(last_used "$dir") || continue
    age=$((now - used))
    [ "$age" -gt "$max_age_seconds" ] && remove_checkout "$dir" "$used"
  done

  while [ "$(free_gib)" -lt "$free_floor_gib" ]; do
    oldest=""
    oldest_used=$now
    for dir in "$jobs_dir"/*/; do
      dir="${dir%/}"
      [ -d "$dir" ] || continue
      [ "$(cd "$dir" && pwd -P)" = "$me" ] && continue
      case " $skip " in *" $dir "*) continue ;; esac
      used=$(last_used "$dir") || continue
      [ $((now - used)) -lt "$recent_seconds" ] && continue
      if [ "$used" -lt "$oldest_used" ]; then
        oldest="$dir"
        oldest_used=$used
      fi
    done
    if [ -z "$oldest" ]; then
      echo "guest-run: cleanup: warning: under ${free_floor_gib} GiB free, and every other checkout is in use or was used in the last hour" >&2
      break
    fi
    if ! remove_checkout "$oldest" "$oldest_used"; then
      skip="$skip $oldest"
      continue
    fi
    if [ -d "$oldest" ]; then
      echo "guest-run: cleanup: warning: couldn't remove $oldest; stopping" >&2
      break
    fi
    # Its DerivedData goes too, so the space is counted before the next.
    clean_derived_data
  done

  clean_derived_data

  xcrun simctl delete unavailable 2>/dev/null || true
  clean_simulators

  echo "guest-run: cleanup: removed $removed checkout(s); $(free_gib) GiB free; $(find "$jobs_dir" -mindepth 1 -maxdepth 1 -type d ! -name '.*' | wc -l | tr -d ' ') checkout(s) left" >&2
}

# Xcode records each DerivedData folder's project in its info.plist.
clean_derived_data() {
  local folder project name
  for folder in "$derived_data"/*/; do
    folder="${folder%/}"
    [ -f "$folder/info.plist" ] || continue
    project=$(/usr/libexec/PlistBuddy -c 'Print :WorkspacePath' "$folder/info.plist" 2>/dev/null) || continue
    if [ -z "$project" ] || [ -e "$project" ]; then continue; fi
    # A checkout with a job or sync running keeps its DerivedData, even
    # while its project is missing (a fresh sync, or xcodegen rewriting it).
    case "$project" in
      "$jobs_dir"/*/*)
        name=${project#"$jobs_dir"/}
        name=${name%%/*}
        if ! lockf -k -s -t 0 "$lanes/checkouts/$name.lock" true; then continue; fi
        ;;
    esac
    echo "guest-run: cleanup: removing DerivedData $(basename "$folder") (its project $project is gone)" >&2
    rm -rf "$folder"
  done
}

# The presets use only two devices: iPhone 17 and the iPad pick_simulator
# picks. Others (made by Xcode or an earlier preset) keep gigabytes of app
# data: erase the shut-down ones holding more than 500 MB. The two in use
# keep their data, which saves a cold boot and app install on the next job.
clean_simulators() {
  local device name size ipad
  ipad=$(pick_simulator iPad)
  # Without an answer, erase nothing rather than the iPad in use.
  [ -n "$ipad" ] || return 0
  for device in "$HOME"/Library/Developer/CoreSimulator/Devices/*/; do
    device="${device%/}"
    [ -f "$device/device.plist" ] || continue
    [ "$(basename "$device")" != "$ipad" ] || continue
    name=$(/usr/libexec/PlistBuddy -c 'Print :name' "$device/device.plist" 2>/dev/null) || continue
    case "$name" in
      "iPhone 17") continue ;;
    esac
    size=$(du -sm "$device" 2>/dev/null | cut -f1)
    [ "${size:-0}" -gt 500 ] || continue
    if xcrun simctl erase "$(basename "$device")" 2>/dev/null; then
      echo "guest-run: cleanup: erased simulator $name (${size} MB)" >&2
    fi
  done
}

# A system alert left on the guest's screen breaks every later UI test
# run, from any branch. UserNotificationCenter draws crash reports ("... quit
# unexpectedly", for example from a simulator torn down mid-run) and privacy
# prompts at the top centre of the screen, over the app window's toolbar.
# XCTest sees the alert but has no handler for it, so it clicks anyway and
# the click lands on the alert: on macOS the Foods toolbar's Favourites
# filter and New Food buttons stopped responding. Ask for no crash report
# dialogs (reports are still written to ~/Library/Logs/DiagnosticReports;
# something on the guest sets it back to "server" during test runs, so
# it may not stop every dialog) and close any alert still open before the job starts.
# Closing an alert dismisses it without an answer. An alert's sender
# can show it again as soon as it is closed, so check a few times.
# Only jobs that own the GUI session (macos, sh, all; with --close) close
# alerts: a job in another lane mustn't touch the screen during a macOS run.
clear_system_alerts() {
  local attempt
  defaults write com.apple.CrashReporter DialogType -string none
  [ "${1:-}" = --close ] || return 0
  for attempt in 1 2 3 4 5; do
    pgrep -x UserNotificationCenter >/dev/null || return 0
    echo "guest-run: closing a system alert left on screen (UserNotificationCenter, attempt $attempt)" >&2
    pkill -x UserNotificationCenter || true
    sleep 2
  done
  pgrep -x UserNotificationCenter >/dev/null &&
    echo "guest-run: warning: a system alert keeps reopening; macOS UI tests that click near the top of the window may fail" >&2
  return 0
}

xcode_flags_common="-enableCodeCoverage NO COMPILER_INDEX_STORE_ENABLE=NO"
# XCTest's execution time allowances, as in CI: a test that runs past 5
# minutes (or the longer allowance it sets, 10 at most) fails with a
# spindump attached.
test_time_flags="-test-timeouts-enabled YES -default-test-execution-time-allowance 300 -maximum-test-execution-time-allowance 600"
mac_signing="CODE_SIGN_IDENTITY=- CODE_SIGNING_REQUIRED=NO DEVELOPMENT_TEAM="
sim_signing="CODE_SIGNING_ALLOWED=NO"

package_names="HealthStore HealthSync LabelScanning HealthIntents"

generate() {
  nice -n 10 xcodegen generate --quiet
}

# Warnings fail the build, as CI's package steps do. With a package name,
# runs that package only, passing the rest to swift test.
packages() {
  local status=0 package
  if [ $# -gt 0 ]; then
    package="$1"
    shift
    nice -n 10 swift test --package-path "Packages/$package" -Xswiftc -warnings-as-errors "$@"
    return
  fi
  for package in $package_names; do
    nice -n 10 swift test --package-path "Packages/$package" -Xswiftc -warnings-as-errors || status=1
  done
  return "$status"
}

# build_for_testing NAME DESTINATION SIGNING: builds into build/build-NAME
# and runs CI's warnings check on its result bundle, so a compile error or
# any warning fails here, before a test runs.
build_for_testing() {
  local name="$1" destination="$2" signing="$3"
  rm -rf "build/build-$name.xcresult"
  # shellcheck disable=SC2086
  nice -n 10 xcodebuild build-for-testing \
    -project HealthTracker.xcodeproj \
    -scheme HealthTracker \
    -destination "$destination" \
    -resultBundlePath "build/build-$name.xcresult" \
    $signing $xcode_flags_common
  local status=$?
  if [ -f "build/build-$name.xcresult/Info.plist" ]; then
    .github/scripts/check-build-warnings.sh "build/build-$name.xcresult" "$name" || status=1
  fi
  return "$status"
}

# The build step of macos, ios and ipad, run under the compile lane
# (through with_compile_lane, which shellcheck can't follow).
# shellcheck disable=SC2317
build_step() {
  generate || return 1
  build_for_testing "$@"
}

build() {
  local status=0
  generate || return 1
  build_for_testing macOS 'platform=macOS' "$mac_signing" || status=1
  build_for_testing iPhone 'generic/platform=iOS Simulator' "$sim_signing" || status=1
  return "$status"
}

# Sets `selection` to the test selection for $1 (macos, ios or ipad): none
# when the arguments already pick tests with -only-testing:, else CI's
# selection script with $2 (none for the gate only, all for everything).
# With $3 = changed, the files in .changed-files go to the script too, as
# CI's changed files do, so it selects as a PR run would (an empty list
# goes to the selection script as is). Globbing is off while the list is
# expanded, so a path is never a pattern.
selection=""
select_tests() {
  local job="$1" which="$2" changed="$3" argument words
  shift 3
  selection=""
  for argument in "$@"; do
    case "$argument" in
      -only-testing:*) return 0 ;;
    esac
  done
  if [ -n "$changed" ]; then
    if [ ! -f .changed-files ]; then
      echo "guest-run: --changed needs .changed-files (run it through run.sh)" >&2
      return 1
    fi
    words=$(tr '\n' ' ' < .changed-files)
    [ "$which" = all ] && words="all $words"
    set -f
    # shellcheck disable=SC2086
    selection=$(.github/scripts/ui-test-selection.sh "$job" $words | tr '\n' ' ')
    set +f
  else
    selection=$(.github/scripts/ui-test-selection.sh "$job" "$which" | tr '\n' ' ')
  fi
}

# run_tests LOG COMMAND...: runs an xcodebuild test command, keeping its
# output in LOG, and fails a run that picked tests with -only-testing: (the
# narrow selection, or ARGS) but ran none: such a run exits 0 yet proves
# nothing, for example when a selected class no longer exists. Output
# streams as usual; pipefail keeps xcodebuild's own status.
run_tests() {
  local log="$1" status
  shift
  mkdir -p "$(dirname "$log")"
  "$@" 2>&1 | tee "$log"
  status=${PIPESTATUS[0]}
  if [ "$status" -eq 0 ]; then
    case "$selection $*" in
      *-only-testing:*)
        if ! grep -Eq "^Test Case '.*' (passed|failed)" "$log"; then
          echo "guest-run: error: the selection ($selection) ran no test" >&2
          return 1
        fi
        ;;
    esac
  fi
  return "$status"
}

# CI starts every job on a fresh runner, so the app never finds data an
# earlier job left. Here every checkout shares the guest's app container
# and simulators, so a store written by another branch's newer schema
# makes the app-hosted unit tests crash at launch ("Cannot use staged
# migration with an unknown model version"). Remove the app's data before
# each test run, as CI's runner would. It runs under the macOS UI lane, so
# no other job is using it.
# The Debug app's bundle ID (the one these tests run), then the ones Debug
# used before: checkouts of older branches still build under them, and share
# the guest's data.
app_ids="ca.furrypaws.healthtracker.app.dev ca.furrypaws.healthtracker.app ca.furrypaws.healthtracker"
fresh_mac_app_data() {
  local app_id
  for app_id in $app_ids; do
    rm -rf "$HOME/Library/Containers/$app_id" 2>/dev/null ||
      echo "guest-run: couldn't remove the app's container ($app_id); tests may see old data" >&2
  done
}

macos() {
  local which=none changed="" n=$# argument
  # Rotate the arguments, dropping our flags; the rest go to xcodebuild.
  while [ "$n" -gt 0 ]; do
    argument="$1"
    shift
    case "$argument" in
      --evidence) which=all ;;
      --changed) changed=1 ;;
      *) set -- "$@" "$argument" ;;
    esac
    n=$((n - 1))
  done
  select_tests macos "$which" "$changed" "$@" || return 1
  with_compile_lane build_step macOS 'platform=macOS' "$mac_signing" || return
  rm -rf build/results/macos.xcresult
  fresh_mac_app_data
  # Ad-hoc signing, as in CI: macOS may refuse unsigned test bundles.
  # shellcheck disable=SC2086
  run_tests build/results/macos.log xcodebuild test-without-building \
    -project HealthTracker.xcodeproj \
    -scheme HealthTracker \
    -destination 'platform=macOS' \
    -resultBundlePath build/results/macos.xcresult \
    $selection $test_time_flags $mac_signing $xcode_flags_common \
    "$@"
}

# Prints the UDID of the first available simulator on the newest iOS
# runtime whose name starts with $1 (CI's "Pick simulator" rule), or, with
# --exact, is $1.
# shellcheck disable=SC2016 # $prefix is jq's variable, not the shell's
pick_simulator() {
  local match='startswith($prefix)'
  if [ "$1" = --exact ]; then
    match='. == $prefix'
    shift
  fi
  xcrun simctl list devices available --json | jq -r --arg prefix "$1" '
    .devices
    | to_entries
    | map(select(.key | test("SimRuntime\\.iOS-[0-9]+(-[0-9]+)*$")))
    | sort_by(.key | capture("iOS-(?<v>[0-9]+(-[0-9]+)*)$").v | split("-") | map(tonumber))
    | reverse
    | map(.value[] | select(.name | '"$match"'))
    | first
    | .udid // empty'
}

# simulator PREFERRED KIND PLATFORM [ARGS]: PREFERRED is a device's exact
# name, or empty to take KIND's first device, as CI does. The iPad must be
# the one CI picks (an iPad mini in December 2026): its toolbar is narrower
# than an iPad Pro's and moves buttons into the More menu, so a run on an
# iPad Pro passed tests that failed in CI (#449). clean_simulators keeps the
# devices used here.
simulator() {
  local preferred="$1" device="$2" platform="$3" udid which=none changed="" n argument app_id
  shift 3
  [ "$platform" = ipad ] && which=all
  n=$#
  while [ "$n" -gt 0 ]; do
    argument="$1"
    shift
    case "$argument" in
      --evidence) which=all ;;
      --changed) changed=1 ;;
      *) set -- "$@" "$argument" ;;
    esac
    n=$((n - 1))
  done
  udid=""
  [ -z "$preferred" ] || udid=$(pick_simulator --exact "$preferred")
  [ -n "$udid" ] || udid=$(pick_simulator "$device")
  [ -n "$udid" ] || { echo "No available $device simulator" >&2; return 1; }
  echo "Simulator: $(xcrun simctl list devices | grep -F "$udid" | sed -E 's/^ +//')"
  select_tests "$platform" "$which" "$changed" "$@" || return 1
  # Built before the simulator boots, as in CI, and stops on a warning.
  with_compile_lane build_step "$device" "platform=iOS Simulator,id=$udid" "$sim_signing" || return
  # Only one simulator at a time: each booted one holds 1-2 GB of the
  # guest's memory. This runs under the simulator lane, so no other job
  # is using one.
  xcrun simctl list devices booted | grep -oE '[0-9A-F]{8}-[0-9A-F-]{27}' | grep -vF "$udid" |
    while read -r other; do xcrun simctl shutdown "$other"; done
  # Booted before testing, as in CI, so the boot doesn't overlap XCTest's
  # stall window. It stays booted between jobs to save the next boot.
  xcrun simctl boot "$udid" 2>/dev/null || true
  xcrun simctl bootstatus "$udid" -b || return 1
  # The simulator stays booted between jobs, so remove the app and its data
  # (see fresh_mac_app_data). It's fine if it isn't installed.
  for app_id in $app_ids; do xcrun simctl uninstall "$udid" "$app_id" 2>/dev/null || true; done
  rm -rf "build/results/$platform.xcresult"
  # shellcheck disable=SC2086
  run_tests "build/results/$platform.log" xcodebuild test-without-building \
    -project HealthTracker.xcodeproj \
    -scheme HealthTracker \
    -destination "platform=iOS Simulator,id=$udid" \
    -resultBundlePath "build/results/$platform.xcresult" \
    $selection $test_time_flags $sim_signing $xcode_flags_common \
    "$@"
}

# The job itself, once every lock it needs is held.
run_job() {
  local preset="$1" status=0
  shift
  eval "$(/opt/homebrew/bin/brew shellenv)"
  export HOMEBREW_NO_AUTO_UPDATE=1

  # run.sh marks the checkout when it syncs it; mark it again now it runs.
  touch .last-used

  lockf -k -s -t 0 "$lanes/cleanup.lock" /bin/bash "$script" --internal clean_up
  case $? in
    0) ;;
    75) echo "guest-run: cleanup: another job's cleanup is running; skipped" >&2 ;;
    *) echo "guest-run: cleanup failed; running the job anyway" >&2 ;;
  esac

  case "$preset" in
    macos|sh|all) clear_system_alerts --close ;;
    *) clear_system_alerts ;;
  esac

  case "$preset" in
    packages) packages "$@" || status=$? ;;
    build) build || status=$? ;;
    macos) macos "$@" || status=$? ;;
    ios) simulator "iPhone 17" iPhone ios "$@" || status=$? ;;
    ipad) simulator "" iPad ipad "$@" || status=$? ;;
    all)
      packages || status=1
      macos || status=1
      simulator "iPhone 17" iPhone ios || status=1
      ;;
    sh) "$@" || status=$? ;;
  esac

  # 75 is reserved for "nothing ran" (a lock wasn't free).
  [ "$status" -eq 75 ] && [ -z "$compile_lane_timed_out" ] && status=1
  return "$status"
}

# Runs "$@" once every lock is held: the job, or --internal FUNCTION ARGS.
run_held() {
  local status
  unset HEALTHTRACKER_GUEST_STAGE HEALTHTRACKER_GUEST_TOOK HEALTHTRACKER_GUEST_TODO HEALTHTRACKER_GUEST_WAITS
  if [ "$1" = --internal ]; then
    shift
    "$@"
    status=$?
    [ "$status" -eq 75 ] && status=1
    return "$status"
  fi
  run_job "$@"
}

print_usage() {
  sed -n "$usage_lines" "$script" >&2
}

# --internal FUNCTION ARGS: runs one function (cleanup under its lock).
if [ "${1:-}" = --internal ] && [ -z "${HEALTHTRACKER_GUEST_STAGE:-}" ]; then
  shift
  case "${1:-}" in
    clean_up) clean_up; exit ;;
    *) echo "guest-run: unknown internal step ${1:-}" >&2; exit 2 ;;
  esac
fi

# A later run, now holding HEALTHTRACKER_GUEST_TOOK: record the holder and
# take the next lock, or run the job.
if [ -n "${HEALTHTRACKER_GUEST_STAGE:-}" ]; then
  rm -f "$HEALTHTRACKER_GUEST_MARKER"
  unset HEALTHTRACKER_GUEST_MARKER
  case "$HEALTHTRACKER_GUEST_TOOK" in
    checkout) ;;
    *) write_holder "$HEALTHTRACKER_GUEST_TOOK" ;;
  esac
  todo="$HEALTHTRACKER_GUEST_TODO"
  advance "$@"
  exit
fi

# The first run: check the arguments (exit 2 before any lock), then take
# the locks.
wait_seconds=1800
if [ "${1:-}" = --wait ]; then
  wait_seconds="${2:-}"
  shift 2
  case "$wait_seconds" in
    ''|*[!0-9]*) echo "guest-run: --wait needs a number of seconds" >&2; exit 2 ;;
  esac
fi

preset="${1:-}"
[ $# -gt 0 ] && shift
case "$preset" in
  packages)
    lanes_needed="gate-check $compile_lane"
    if [ $# -gt 0 ]; then
      case " $package_names " in
        *" $1 "*) ;;
        *)
          echo "guest-run: unknown package $1 (HealthStore, HealthSync, LabelScanning or HealthIntents)" >&2
          exit 2
          ;;
      esac
    fi
    ;;
  build) lanes_needed="gate-check $compile_lane" ;;
  macos) lanes_needed="gate-check $macos_lane" ;;
  ios) lanes_needed="gate-check $simulator_lane" ;;
  ipad)
    lanes_needed="gate-check $simulator_lane"
    for argument in "$@"; do
      if [ "$argument" = --changed ]; then
        echo "guest-run: --changed isn't supported for ipad" >&2
        exit 2
      fi
    done
    ;;
  all) lanes_needed="gate $every_lane" ;;
  sh)
    [ $# -gt 0 ] || { echo "guest-run: sh needs a command" >&2; exit 2; }
    lanes_needed="gate $every_lane"
    ;;
  *)
    print_usage
    exit 2
    ;;
esac

mkdir -p "$lanes/checkouts" || exit 1
export HEALTHTRACKER_GUEST_WAIT="$wait_seconds"
HEALTHTRACKER_GUEST_START=$(date +%s)
export HEALTHTRACKER_GUEST_START
export HEALTHTRACKER_GUEST_PRESET="$preset"
export HEALTHTRACKER_GUEST_HELD=""
unset HEALTHTRACKER_GUEST_SAID_WAITING
case "$preset" in
  sh|all) export HEALTHTRACKER_GUEST_WAITS=guest ;;
  *) export HEALTHTRACKER_GUEST_WAITS="" ;;
esac
# A lane may list a lock twice in this list (see the lanes above); take each
# once.
todo="checkout"
for item in $lanes_needed; do
  case " $todo " in *" $item "*) ;; *) todo="$todo $item" ;; esac
done
advance "$preset" "$@"
exit
