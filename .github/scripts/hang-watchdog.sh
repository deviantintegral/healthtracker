#!/bin/bash
# Captures what every process is doing when a UI test run stops making
# progress, so a hang leaves evidence instead of only a step timeout.
#
# Usage: hang-watchdog.sh LOG OUTDIR [QUIET_SECONDS]
#
# Runs until killed. When LOG hasn't grown for QUIET_SECONDS (default 90),
# it writes a system-wide spindump (every process's stacks, including the
# app, the test runner, testmanagerd and WindowServer) to OUTDIR. It takes
# at most two per quiet period, a minute apart, so a busy loop and a
# deadlock can be told apart, and starts again once LOG grows.
#
# XCTest attaches its own spindump only when an app's main thread stays
# busy past its 30-second query limit, and only on iOS. On macOS a stuck
# event or screen query blocks the test runner itself, so nothing is
# attached and the step just times out (runs 47497503280, 47498387303).
#
# Until LOG has its first byte, the quiet period is STARTUP_SECONDS
# (default 300) instead: on a busy runner xcodebuild can take minutes to
# print its first line. In run 47553863903 the iPhone step started at
# 22:00:56 and xcodebuild first wrote at 22:04:23, so a 90-second limit
# took a spindump of a healthy start-up. A run that never prints anything
# still hits the step's timeout.

set -u
log="$1"
out="$2"
quiet_after_output="${3:-90}"
quiet_before_output="${STARTUP_SECONDS:-300}"
taken=0
mkdir -p "$out"

size() { stat -f %z "$1" 2>/dev/null || echo 0; }

last_size=$(size "$log")
last_change=$(date +%s)
while true; do
  sleep 10
  now=$(date +%s)
  current=$(size "$log")
  if [ "$current" != "$last_size" ]; then
    last_size=$current
    last_change=$now
    taken=0
    continue
  fi
  idle=$((now - last_change))
  if [ "$current" -gt 0 ]; then quiet=$quiet_after_output; else quiet=$quiet_before_output; fi
  if [ "$idle" -ge "$quiet" ] && [ "$taken" -lt 2 ] && [ "$idle" -ge $((quiet + taken * 60)) ]; then
    taken=$((taken + 1))
    stamp=$(date -u +%H%M%S)
    echo "hang-watchdog: no test output for ${idle}s; writing spindump-$stamp.txt" >&2
    tail -n 40 "$log" > "$out/log-tail-$stamp.txt" 2>/dev/null
    sudo spindump 5 10 -file "$out/spindump-$stamp.txt" -noBulkSymbolication >/dev/null 2>&1 ||
      echo "hang-watchdog: spindump failed" >&2
  fi
done
