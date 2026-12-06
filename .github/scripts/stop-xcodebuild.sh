#!/bin/bash
# Stops a running xcodebuild: SIGINT first, which lets it finish the result
# bundle, then SIGTERM and SIGKILL if it doesn't exit within a minute.
#
# Usage: stop-xcodebuild.sh
#
# Shared by stop-on-critical-crash.sh and hang-watchdog.sh, which end a
# test run that can't recover instead of waiting for the step timeout.

for signal in INT TERM KILL; do
  pkill -"$signal" -x xcodebuild || exit 0
  for _ in $(seq 12); do
    sleep 5
    pgrep -x xcodebuild >/dev/null || exit 0
  done
done
