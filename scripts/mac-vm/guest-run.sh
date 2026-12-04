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
#   packages      swift test for HealthStore, HealthSync and LabelScanning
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

generate() {
  xcodegen generate --quiet
}

packages() {
  local status=0
  swift test --package-path Packages/HealthStore || status=1
  swift test --package-path Packages/HealthSync || status=1
  swift test --package-path Packages/LabelScanning || status=1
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

# Prints the UDID of the first available simulator whose name starts with
# $1, on the newest iOS runtime (the same rule as CI's "Pick simulator").
pick_simulator() {
  xcrun simctl list devices available --json | jq -r --arg prefix "$1" '
    .devices
    | to_entries
    | map(select(.key | test("SimRuntime\\.iOS-[0-9]+(-[0-9]+)*$")))
    | sort_by(.key | capture("iOS-(?<v>[0-9]+(-[0-9]+)*)$").v | split("-") | map(tonumber))
    | reverse
    | map(.value[] | select(.name | startswith($prefix)))
    | first
    | .udid // empty'
}

simulator() {
  local device="$1" platform="$2" udid
  shift 2
  udid=$(pick_simulator "$device")
  [ -n "$udid" ] || { echo "No available $device simulator" >&2; return 1; }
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
  ios) simulator iPhone ios "$@" || status=$? ;;
  ipad) simulator iPad ipad "$@" || status=$? ;;
  all)
    packages || status=1
    macos || status=1
    simulator iPhone ios || status=1
    ;;
  sh)
    [ $# -gt 0 ] || { echo "sh needs a command" >&2; exit 2; }
    "$@" || status=$?
    ;;
  *)
    sed -n '7,17p' "$0" >&2
    exit 2
    ;;
esac

# 75 is reserved for "couldn't get the lock".
[ "$status" -eq 75 ] && status=1
exit "$status"
