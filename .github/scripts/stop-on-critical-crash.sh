#!/bin/bash
# Stops a simulator test run as soon as XCTest reports that a critical
# simulator process (SpringBoard, backboardd and the like) crashed.
#
# Usage: stop-on-critical-crash.sh LOG
#
# Runs until killed. When LOG gets XCTest's "Critical process NAME crashed"
# line, it annotates the step and stops xcodebuild: SIGINT first, which
# lets xcodebuild finish the result bundle, then SIGTERM and SIGKILL if it
# doesn't exit.
#
# Why: in run 47527074806, SpringBoard crashed inside Apple's code
# (BaseBoardUI's mapped image cache, in FileManager.setAttributes) while
# xcodebuild installed the app for the first UI test. It crashed again on
# restart, and the screen stayed black. XCTest failed that test, then
# -retry-tests-on-failure launched the app again on the same simulator,
# and XCUIApplication.launch() waited 3 h 14 min: it has no deadline.
# Nothing can pass on that simulator, so failing at once beats waiting
# for the step timeout.

set -u
log="$1"
pattern='Critical process [A-Za-z0-9_.-]+ crashed'

while sleep 5; do
  line=$(grep -m 1 -o -E "$pattern" "$log" 2>/dev/null) && break
done

echo "::error::XCTest reported \"$line\". The simulator doesn't recover from that, so the test run was stopped instead of waiting for the step timeout. Re-run the job."
for signal in INT TERM KILL; do
  pkill -"$signal" -x xcodebuild || exit 0
  for _ in $(seq 12); do
    sleep 5
    pgrep -x xcodebuild >/dev/null || exit 0
  done
done
