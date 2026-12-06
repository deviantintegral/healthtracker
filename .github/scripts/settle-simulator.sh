#!/bin/bash
# Waits until background-priority work gets scheduled promptly again, so
# the simulator tests don't start in the middle of a post-boot stall.
#
# Usage: settle-simulator.sh UDID
#
# Each sample times two probes:
#   host: `taskpolicy -b /usr/bin/true`, a process run at background
#         priority (PRIO_DARWIN_BG). The simulator's processes are host
#         processes, so this waits in the same queue as their background
#         threads. Healthy: under 0.2 s.
#   sim:  `xcrun simctl spawn UDID launchctl getenv HOME`, a round trip
#         through the simulator's launchd. simctl can't set a priority, so
#         this one runs at default priority. Healthy on the runners: about
#         1-2 s (under 1 s on a Mac VM).
# It proceeds once PROMPT_SAMPLES samples in a row (default 3) took under
# HOST_SECONDS (default 1) and SIM_SECONDS (default 3), or once MAX_SECONDS
# (default 300) have passed since it started. Each command runs under
# PROBE_LIMIT seconds (default 30); one that runs out counts as slow.
# It never fails the step: when it gives up, it annotates a warning and the
# tests run anyway. Every sample, and the top CPU users at the start, about
# every minute and at the end, go to the log and the step summary.
#
# Why: in run 47616165766 the simulator's testmanagerd, whose RunningBoard
# queue runs at background priority, got process-state updates 12-84 s
# late during the first ~2.5 minutes of UI testing. XCTest learns an app's
# pid only from those updates, so one launch failed with "Application ...
# does not have a process ID" and two adopted a dead instance's pid and
# failed with "Failed to get background assertion for target app". XCTest's
# spindump showed testmanagerd's queue and 648 other background threads
# runnable but unscheduled for 28 s; the delays were under a second for
# every launch after that stall ended. The same starvation is behind the
# "does not have a process ID" failures in runs 47320020825 and
# 47333023766 (PR #55).
#
# The limits matter: in run 47624586312 the stall was severe enough that
# one `ps` took over 2 minutes and the host probe 68 s, still 11 minutes
# after boot. The simulator's lock-screen poster and widget extensions
# (PridePosterExtension, MTLCompilerService, HealthMentalHealthWidget,
# healthappd) and Spotlight were the top CPU users.

set -u
udid="$1"
max_seconds="${MAX_SECONDS:-300}"
host_seconds="${HOST_SECONDS:-1}"
sim_seconds="${SIM_SECONDS:-3}"
prompt_samples="${PROMPT_SAMPLES:-3}"
probe_limit="${PROBE_LIMIT:-30}"
summary="${GITHUB_STEP_SUMMARY:-/dev/null}"

now() { perl -MTime::HiRes=time -e 'printf "%.3f\n", time'; }
started=$(now)
# Runs a command for at most probe_limit seconds. perl's alarm survives
# exec, so it ends the command itself.
limited() { perl -e 'alarm shift; exec @ARGV or exit 127' "$probe_limit" "$@"; }
# Runs a command and prints how long it took in seconds, or probe_limit
# if it ran out of time.
timed() {
  local start end
  start=$(now)
  limited "$@" >/dev/null 2>&1
  end=$(now)
  perl -e 'printf "%.2f\n", $ARGV[1] - $ARGV[0]' "$start" "$end"
}
under() { perl -e 'exit($ARGV[0] < $ARGV[1] ? 0 : 1)' "$1" "$2"; }
elapsed() { perl -e 'printf "%d\n", $ARGV[1] - $ARGV[0]' "$started" "$(now)"; }

top_cpu() {
  local rows
  echo "Top CPU users at $(date -u +%H:%M:%S):"
  rows=$(limited ps -Ao pid,pcpu,comm -r) || echo "(ps didn't finish within ${probe_limit}s)"
  printf '%s\n' "$rows" | sed -n '1,9p' | sed -E 's#^( *[0-9]+ +[0-9.]+ ).*/#\1#'
}

{
  echo "### Simulator settle"
  echo
  echo "Proceeds after $prompt_samples samples in a row under ${host_seconds}s (host) and ${sim_seconds}s (simulator), or after ${max_seconds}s."
  echo
  echo '| Time (UTC) | Host background probe (s) | Simulator spawn (s) |'
  echo '| --- | --- | --- |'
} >> "$summary"

top_cpu
next_top=60
streak=0
samples=0
settled=0
while :; do
  host=$(timed taskpolicy -b /usr/bin/true)
  sim=$(timed xcrun simctl spawn "$udid" launchctl getenv HOME)
  samples=$((samples + 1))
  stamp=$(date -u +%H:%M:%S)
  echo "settle: $stamp host=${host}s sim=${sim}s"
  echo "| $stamp | $host | $sim |" >> "$summary"
  if under "$host" "$host_seconds" && under "$sim" "$sim_seconds"; then
    streak=$((streak + 1))
  else
    streak=0
  fi
  if [ "$streak" -ge "$prompt_samples" ]; then
    settled=1
    break
  fi
  [ "$(elapsed)" -ge "$max_seconds" ] && break
  if [ "$(elapsed)" -ge "$next_top" ]; then
    top_cpu
    next_top=$((next_top + 60))
  fi
  sleep 2
done
top_cpu

waited=$(elapsed)
if [ "$settled" = 1 ]; then
  result="Settled after ${waited}s ($samples samples)."
else
  result="Still slow after ${waited}s ($samples samples); testing anyway."
  echo "::warning::Simulator settle: background work was still slow after ${waited}s. UI tests may fail at launch (\"does not have a process ID\"); the step retries them."
fi
echo "settle: $result"
{
  echo
  echo "$result"
} >> "$summary"
exit 0
