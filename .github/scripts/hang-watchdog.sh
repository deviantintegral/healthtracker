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

set -u
log="$1"
out="$2"
quiet="${3:-90}"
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
  if [ "$idle" -ge "$quiet" ] && [ "$taken" -lt 2 ] && [ "$idle" -ge $((quiet + taken * 60)) ]; then
    taken=$((taken + 1))
    stamp=$(date -u +%H%M%S)
    echo "hang-watchdog: no test output for ${idle}s; writing spindump-$stamp.txt" >&2
    tail -n 40 "$log" > "$out/log-tail-$stamp.txt" 2>/dev/null
    sudo spindump 5 10 -file "$out/spindump-$stamp.txt" -noBulkSymbolication >/dev/null 2>&1 ||
      echo "hang-watchdog: spindump failed" >&2
  fi
done
