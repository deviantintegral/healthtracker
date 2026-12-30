#!/bin/bash
# Runs one part of the macOS job's tests from the build that
# build-for-testing left, under the hang watchdog.
#
# Usage: run-macos-ui-tests.sh NAME [XCODEBUILD_ARGUMENT...]
#
# Writes build/NAME-test.log and build/results/NAME.xcresult. The arguments
# are ui-test-selection.sh's. Exits with xcodebuild's status, or 1 when it
# was given tests to run (-only-testing:) and ran none.
#
# A step past its `timeout-minutes` leaves its xcodebuild and watchdog
# running (run 51895118731 ended with both as orphans). Two runs would fight
# over the screen, so this stops an earlier one first. xcodebuild then also
# finishes its result bundle, so what ran before the time limit is kept.

set -o pipefail

name="$1"
shift
here="$(cd "$(dirname "$0")" && pwd)"
log="build/$name-test.log"

pkill -f hang-watchdog.sh || true
"$here/stop-xcodebuild.sh"

mkdir -p build
: > "$log"
"$here/hang-watchdog.sh" "$log" build/hang-diagnostics &
watchdog=$!
status=0
xcodebuild test-without-building \
  -project HealthTracker.xcodeproj \
  -scheme HealthTracker \
  -destination 'platform=macOS' \
  -resultBundlePath "build/results/$name.xcresult" \
  "$@" \
  -test-timeouts-enabled YES \
  -default-test-execution-time-allowance 300 \
  -maximum-test-execution-time-allowance 600 \
  CODE_SIGN_IDENTITY=- \
  CODE_SIGNING_REQUIRED=NO \
  DEVELOPMENT_TEAM="" \
  -enableCodeCoverage NO \
  COMPILER_INDEX_STORE_ENABLE=NO 2>&1 | tee "$log" || status=$?
kill "$watchdog" 2>/dev/null || true

# A narrow selection that ran no test passed nothing: SmokeTests always runs
# in one, so an empty log means a wrong test name.
if [ "$status" -eq 0 ] && printf '%s\n' "$@" | grep -q '^-only-testing:' &&
  ! grep -qE "^Test Case '.*' (passed|failed)" "$log"; then
  echo "::error::The macOS job was given tests ($*) and ran none. Check the test map in .github/scripts/ui-test-selection.sh."
  status=1
fi
exit "$status"
