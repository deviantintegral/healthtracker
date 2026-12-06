#!/bin/bash
# The guest side of run.sh: runs one job in this checkout on the Mac guest,
# holding the guest's lock so only one job uses it at a time. The commands
# mirror .github/workflows/ci.yml.
#
# macOS ships bash 3.2, so this script avoids bash 4 features.
#
# Usage: guest-run.sh [--wait SECONDS] PRESET [ARGS...]
#
# Presets:
#   packages      swift test for HealthStore, HealthSync, LabelScanning and
#                 HealthIntents, with warnings as errors (as in CI)
#   build         build-for-testing for macOS and an iPhone simulator, and
#                 CI's build warnings check on each; runs no tests
#   macos [--evidence] [--changed] [ARGS]
#                 build, warnings check, then the tests on macOS. Gate tests
#                 only, unless --evidence (every evidence test too) or ARGS
#                 has -only-testing:. --changed selects as a PR would: it
#                 hands the files listed in .changed-files (which run.sh
#                 writes from the host's git; one path per line) to
#                 .github/scripts/ui-test-selection.sh, as CI does. ARGS go
#                 to xcodebuild (for example
#                 -only-testing:HealthTrackerTests/SomeTests) and override
#                 the selection. A run with -only-testing: that ran no test
#                 fails.
#   ios [--evidence] [--changed] [ARGS]
#                 the same on an iPhone simulator
#   ipad [ARGS]   the same on an iPad simulator, with CI's full iPad list
#                 unless ARGS has -only-testing: (no --changed)
#   all           packages, macos and ios, reporting every failure
#   sh CMD...     any command, from the checkout's root
#
# Before the job, under the lock, old checkouts and their build caches are
# removed (see clean_up below).
#
# Exit status: the job's status, except 75, which means the lock wasn't
# free within --wait seconds. A job's own 75 is reported as 1.

# No `set -u`: bash 3.2 treats an empty "$@" as unbound.
set -o pipefail

jobs_dir="$HOME/healthtracker-jobs"
lock="$jobs_dir/.lock"
wait_seconds=1800
if [ "${1:-}" = --wait ]; then
  wait_seconds="$2"
  shift 2
fi

if [ -z "${HEALTHTRACKER_GUEST_LOCKED:-}" ]; then
  export HEALTHTRACKER_GUEST_LOCKED=1
  # lockf exits 75 if it can't get the lock in time.
  exec lockf -t "$wait_seconds" "$lock" /bin/bash "$0" "$@"
fi

cd "$(dirname "$0")/../.." || exit 1
eval "$(/opt/homebrew/bin/brew shellenv)"
export HOMEBREW_NO_AUTO_UPDATE=1

# run.sh marks the checkout when it syncs it; mark it again now it runs.
touch .last-used

# Removes what the guests would otherwise keep for ever. It runs under the
# lock, so never beside another job, and a failure here never fails the job.
#   - Checkouts not used for 3 days, with their DerivedData.
#   - While free space is under the floor (25 GiB), more checkouts, least
#     recently used first.
#   - Never this job's checkout, nor one used in the last hour: run.sh syncs
#     before waiting for the lock, so a synced checkout can be waiting its
#     turn (the wait is at most 30 minutes by default).
#   - DerivedData whose project no longer exists.
#   - Unavailable simulators, and the data of simulators no preset uses.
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
  local me now dir used age removed=0 oldest oldest_used
  me=$(pwd -P)
  now=$(date +%s)
  echo "guest-run: cleanup: $(free_gib) GiB free before" >&2

  remove_checkout() {
    echo "guest-run: cleanup: removing $1 (last used $(( (now - $2) / 3600 )) h ago)" >&2
    rm -rf "$1"
    removed=$((removed + 1))
  }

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
      used=$(last_used "$dir") || continue
      [ $((now - used)) -lt "$recent_seconds" ] && continue
      if [ "$used" -lt "$oldest_used" ]; then
        oldest="$dir"
        oldest_used=$used
      fi
    done
    if [ -z "$oldest" ]; then
      echo "guest-run: cleanup: warning: under ${free_floor_gib} GiB free, and every other checkout was used in the last hour" >&2
      break
    fi
    remove_checkout "$oldest" "$oldest_used"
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

  echo "guest-run: cleanup: removed $removed checkout(s); $(free_gib) GiB free; $(find "$jobs_dir" -mindepth 1 -maxdepth 1 -type d | wc -l | tr -d ' ') checkout(s) left" >&2
}

# Xcode records each DerivedData folder's project in its info.plist.
clean_derived_data() {
  local folder project
  for folder in "$derived_data"/*/; do
    folder="${folder%/}"
    [ -f "$folder/info.plist" ] || continue
    project=$(/usr/libexec/PlistBuddy -c 'Print :WorkspacePath' "$folder/info.plist" 2>/dev/null) || continue
    if [ -z "$project" ] || [ -e "$project" ]; then continue; fi
    echo "guest-run: cleanup: removing DerivedData $(basename "$folder") (its project $project is gone)" >&2
    rm -rf "$folder"
  done
}

# The presets use only these two devices. Others (made by Xcode or an
# earlier preset) keep gigabytes of app data: erase the shut-down ones
# holding more than 500 MB. The two in use keep their data, which saves a
# cold boot and app install on the next job.
clean_simulators() {
  local device name size
  for device in "$HOME"/Library/Developer/CoreSimulator/Devices/*/; do
    device="${device%/}"
    [ -f "$device/device.plist" ] || continue
    name=$(/usr/libexec/PlistBuddy -c 'Print :name' "$device/device.plist" 2>/dev/null) || continue
    case "$name" in
      "iPhone 17"|"iPad Pro 13-inch (M5)") continue ;;
    esac
    size=$(du -sm "$device" 2>/dev/null | cut -f1)
    [ "${size:-0}" -gt 500 ] || continue
    if xcrun simctl erase "$(basename "$device")" 2>/dev/null; then
      echo "guest-run: cleanup: erased simulator $name (${size} MB)" >&2
    fi
  done
}

if ! clean_up; then
  echo "guest-run: cleanup failed; running the job anyway" >&2
fi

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
clear_system_alerts() {
  local attempt
  defaults write com.apple.CrashReporter DialogType -string none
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
clear_system_alerts

xcode_flags_common="-enableCodeCoverage NO COMPILER_INDEX_STORE_ENABLE=NO"
# XCTest's execution time allowances, as in CI: a test that runs past 5
# minutes (or the longer allowance it sets, 10 at most) fails with a
# spindump attached.
test_time_flags="-test-timeouts-enabled YES -default-test-execution-time-allowance 300 -maximum-test-execution-time-allowance 600"
mac_signing="CODE_SIGN_IDENTITY=- CODE_SIGNING_REQUIRED=NO DEVELOPMENT_TEAM="
sim_signing="CODE_SIGNING_ALLOWED=NO"

generate() {
  xcodegen generate --quiet
}

# Warnings fail the build, as CI's package steps do.
packages() {
  local status=0 package
  for package in HealthStore HealthSync LabelScanning HealthIntents; do
    swift test --package-path "Packages/$package" -Xswiftc -warnings-as-errors || status=1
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
  xcodebuild build-for-testing \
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
# CI's changed files do (an empty list selects every gate test). Globbing
# is off while the list is expanded, so a path is never a pattern.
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
# each test run, as CI's runner would. It runs under the lock, so no other
# job is using it.
app_id=ca.furrypaws.healthtracker
fresh_mac_app_data() {
  rm -rf "$HOME/Library/Containers/$app_id" 2>/dev/null ||
    echo "guest-run: couldn't remove the app's container; tests may see old data" >&2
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
  generate || return 1
  select_tests macos "$which" "$changed" "$@" || return 1
  build_for_testing macOS 'platform=macOS' "$mac_signing" || return 1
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

# $1 is the device CI uses, by exact name; $2 the kind to fall back to.
# CI's first-match rule alone isn't enough here: the guest lists iPad mini
# first, whose narrower toolbar hides buttons the iPad tests press, while
# CI's runner gets iPad Pro 13-inch. clean_simulators keeps these two.
simulator() {
  local preferred="$1" device="$2" platform="$3" udid which=none changed="" n argument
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
  if [ -n "$changed" ] && [ "$platform" = ipad ]; then
    echo "guest-run: --changed isn't supported for ipad" >&2
    return 2
  fi
  udid=$(pick_simulator --exact "$preferred")
  [ -n "$udid" ] || udid=$(pick_simulator "$device")
  [ -n "$udid" ] || { echo "No available $device simulator" >&2; return 1; }
  echo "Simulator: $(xcrun simctl list devices | grep -F "$udid" | sed -E 's/^ +//')"
  generate || return 1
  select_tests "$platform" "$which" "$changed" "$@" || return 1
  # Built before the simulator boots, as in CI, and stops on a warning.
  build_for_testing "$device" "platform=iOS Simulator,id=$udid" "$sim_signing" || return 1
  # Only one simulator at a time: each booted one holds 1-2 GB of the
  # guest's memory.
  xcrun simctl list devices booted | grep -oE '[0-9A-F]{8}-[0-9A-F-]{27}' | grep -vF "$udid" |
    while read -r other; do xcrun simctl shutdown "$other"; done
  # Booted before testing, as in CI, so the boot doesn't overlap XCTest's
  # stall window. It stays booted between jobs to save the next boot.
  xcrun simctl boot "$udid" 2>/dev/null || true
  xcrun simctl bootstatus "$udid" -b || return 1
  # The simulator stays booted between jobs, so remove the app and its data
  # (see fresh_mac_app_data). It's fine if it isn't installed.
  xcrun simctl uninstall "$udid" "$app_id" 2>/dev/null || true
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

preset="${1:-}"
[ $# -gt 0 ] && shift
status=0
case "$preset" in
  packages) packages || status=$? ;;
  build) build || status=$? ;;
  macos) macos "$@" || status=$? ;;
  ios) simulator "iPhone 17" iPhone ios "$@" || status=$? ;;
  ipad) simulator "iPad Pro 13-inch (M5)" iPad ipad "$@" || status=$? ;;
  all)
    packages || status=1
    macos || status=1
    simulator "iPhone 17" iPhone ios || status=1
    ;;
  sh)
    [ $# -gt 0 ] || { echo "sh needs a command" >&2; exit 2; }
    "$@" || status=$?
    ;;
  *)
    sed -n '8,40p' "$0" >&2
    exit 2
    ;;
esac

# 75 is reserved for "couldn't get the lock".
[ "$status" -eq 75 ] && status=1
exit "$status"
