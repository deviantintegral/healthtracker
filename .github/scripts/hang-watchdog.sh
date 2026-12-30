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
# Until LOG shows its first test output (a "Test Suite" or "Test Case"
# line, or an XCTest "t = " step), the quiet period is STARTUP_SECONDS
# (default 300) instead: on a busy runner xcodebuild can take minutes to
# start. In run 47553863903 the iPhone step started at 22:00:56 and
# xcodebuild first wrote at 22:04:23; in run 47576692716 the iPad log sat
# at "Resolve Package Graph" for over 90 seconds. A 90-second limit took a
# spindump of both healthy start-ups. A run that never starts testing
# still hits the step's timeout.
#
# After each spindump it checks that WindowServer still answers: it takes
# a screenshot (also kept in OUTDIR) and allows PROBE_SECONDS (default 30).
# If neither check of a quiet period gets an answer, it annotates the step
# and stops xcodebuild. A WindowServer wedged in the VM's paravirtual GPU
# driver (AppleParavirtWorkQueue::addCommandLocked, issue #78) hasn't
# recovered within the step's limit: in run 47620638882 the GPU's
# completion threads last ran at 07:30:43, every new AppKit process
# blocked connecting to WindowServer, and the step sat until its 35-minute
# timeout. A screenshot waits on WindowServer even without screen-recording
# permission (it took 8 s while WindowServer was paused for 8 s on a Mac
# VM). A slow test with a healthy WindowServer still gets an answer, so it
# isn't stopped.
#
# When it stops xcodebuild that way it also writes OUTDIR/windowserver-hung,
# so the job's later UI test steps (the evidence and quarantined tests) skip
# instead of waiting out their timeouts on the same hung WindowServer (run
# 48742217896).

set -u
log="$1"
out="$2"
quiet_after_output="${3:-90}"
quiet_before_output="${STARTUP_SECONDS:-300}"
probe_seconds="${PROBE_SECONDS:-30}"
taken=0
unanswered=0
testing=0
mkdir -p "$out"

size() { stat -f %z "$1" 2>/dev/null || echo 0; }

# Succeeds unless a screenshot takes longer than probe_seconds. A failed
# screenshot (no screen-recording permission, say) still counts as an
# answer. perl's alarm survives exec and ends screencapture with SIGALRM
# (status 142) even while it waits on WindowServer.
windowserver_answers() {
  local status=0
  perl -e 'alarm shift; exec @ARGV or exit 127' "$probe_seconds" \
    screencapture -x "$1" >/dev/null 2>&1 || status=$?
  [ "$status" != 142 ]
}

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
    unanswered=0
    continue
  fi
  idle=$((now - last_change))
  if [ "$testing" = 0 ] && grep -qE '^(Test Suite|Test Case)|^ +t = ' "$log" 2>/dev/null; then
    testing=1
  fi
  if [ "$testing" = 1 ]; then quiet=$quiet_after_output; else quiet=$quiet_before_output; fi
  if [ "$idle" -ge "$quiet" ] && [ "$taken" -lt 2 ] && [ "$idle" -ge $((quiet + taken * 60)) ]; then
    taken=$((taken + 1))
    stamp=$(date -u +%H%M%S)
    echo "hang-watchdog: no test output for ${idle}s; writing spindump-$stamp.txt" >&2
    tail -n 40 "$log" > "$out/log-tail-$stamp.txt" 2>/dev/null
    # -noTarget: spindump reads a leading number as a target pid or partial
    # process name, so "spindump 5 10" exited 69 ("Cannot find process with
    # pid or partial name 5") on the macOS runner, and every macOS spindump
    # failed (run 47620638882). It only worked in the simulator jobs, where
    # a process named Unity2025Poster matched "5".
    sudo spindump -noTarget 5 10 -file "$out/spindump-$stamp.txt" -noBulkSymbolication \
      >/dev/null 2>"$out/spindump-$stamp.err" ||
      echo "hang-watchdog: spindump failed: $(tail -n 1 "$out/spindump-$stamp.err")" >&2
    if windowserver_answers "$out/screen-$stamp.png"; then
      continue
    fi
    unanswered=$((unanswered + 1))
    echo "hang-watchdog: WindowServer didn't answer a screenshot within ${probe_seconds}s" >&2
    if [ "$unanswered" -ge 2 ]; then
      echo "::error::WindowServer stopped answering (no screenshot within ${probe_seconds}s, twice a minute apart, after ${idle}s without test output). This is the runner VM's GPU hang from issue #78, which doesn't recover in time, so the test run was stopped instead of waiting for the step timeout. Re-run the job. Spindumps are in the hang-diagnostics artifact."
      : > "$out/windowserver-hung"
      "$(dirname "$0")/stop-xcodebuild.sh"
      exit 0
    fi
  fi
done
