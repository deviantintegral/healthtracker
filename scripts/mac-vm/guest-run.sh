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
#   macos [ARGS]  xcodebuild test on macOS; ARGS go to xcodebuild
#                 (for example -only-testing:HealthTrackerTests/SomeTests)
#   ios [ARGS]    xcodebuild test on an iPhone simulator
#   ipad [ARGS]   xcodebuild test on an iPad simulator
#   all           packages, macos and ios, reporting every failure
#   sh CMD...     any command, from the checkout's root
#
# Exit status: the job's status, except 75, which means the lock wasn't
# free within --wait seconds. A job's own 75 is reported as 1.

# No `set -u`: bash 3.2 treats an empty "$@" as unbound.
set -o pipefail

lock="$HOME/healthtracker-jobs/.lock"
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

xcode_flags_common="-enableCodeCoverage NO COMPILER_INDEX_STORE_ENABLE=NO"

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

macos() {
  generate || return 1
  rm -rf build/results/macos.xcresult
  # Ad-hoc signing, as in CI: macOS may refuse unsigned test bundles.
  # shellcheck disable=SC2086
  xcodebuild test \
    -project HealthTracker.xcodeproj \
    -scheme HealthTracker \
    -destination 'platform=macOS' \
    -resultBundlePath build/results/macos.xcresult \
    CODE_SIGN_IDENTITY=- CODE_SIGNING_REQUIRED=NO DEVELOPMENT_TEAM="" \
    $xcode_flags_common \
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
# CI's runner gets iPad Pro 13-inch.
simulator() {
  local preferred="$1" device="$2" platform="$3" udid
  shift 3
  udid=$(pick_simulator --exact "$preferred")
  [ -n "$udid" ] || udid=$(pick_simulator "$device")
  [ -n "$udid" ] || { echo "No available $device simulator" >&2; return 1; }
  echo "Simulator: $(xcrun simctl list devices | grep -F "$udid" | sed -E 's/^ +//')"
  # Only one simulator at a time: each booted one holds 1-2 GB of the
  # guest's memory.
  xcrun simctl list devices booted | grep -oE '[0-9A-F]{8}-[0-9A-F-]{27}' | grep -vF "$udid" |
    while read -r other; do xcrun simctl shutdown "$other"; done
  generate || return 1
  # Booted before testing, as in CI, so the boot doesn't overlap XCTest's
  # stall window. It stays booted between jobs to save the next boot.
  xcrun simctl boot "$udid" 2>/dev/null || true
  xcrun simctl bootstatus "$udid" -b || return 1
  rm -rf "build/results/$platform.xcresult"
  # shellcheck disable=SC2086
  xcodebuild test \
    -project HealthTracker.xcodeproj \
    -scheme HealthTracker \
    -destination "platform=iOS Simulator,id=$udid" \
    -resultBundlePath "build/results/$platform.xcresult" \
    CODE_SIGNING_ALLOWED=NO \
    $xcode_flags_common \
    "$@"
}

preset="${1:-}"
[ $# -gt 0 ] && shift
status=0
case "$preset" in
  packages) packages || status=$? ;;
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
    sed -n '8,18p' "$0" >&2
    exit 2
    ;;
esac

# 75 is reserved for "couldn't get the lock".
[ "$status" -eq 75 ] && status=1
exit "$status"
