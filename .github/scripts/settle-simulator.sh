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
#         threads.
#   sim:  `xcrun simctl spawn UDID launchctl getenv HOME`, a round trip
#         through the simulator's launchd. simctl can't set a priority, so
#         this one runs at default priority.
# It proceeds once PROMPT_SAMPLES samples in a row (default 3) took under
# PROMPT_SECONDS each (default 1), or after MAX_SECONDS (default 300).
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

set -u
udid="$1"
max_seconds="${MAX_SECONDS:-300}"
prompt_seconds="${PROMPT_SECONDS:-1}"
prompt_samples="${PROMPT_SAMPLES:-3}"
summary="${GITHUB_STEP_SUMMARY:-/dev/null}"

now() { perl -MTime::HiRes=time -e 'printf "%.3f\n", time'; }
# Runs a command and prints how long it took in seconds.
timed() {
  local start end
  start=$(now)
  "$@" >/dev/null 2>&1
  end=$(now)
  perl -e 'printf "%.2f\n", $ARGV[1] - $ARGV[0]' "$start" "$end"
}
under() { perl -e 'exit($ARGV[0] < $ARGV[1] ? 0 : 1)' "$1" "$2"; }

top_cpu() {
  echo "Top CPU users at $(date -u +%H:%M:%S):"
  ps -Ao pid,pcpu,comm -r | head -n 9 | sed -E 's#^( *[0-9]+ +[0-9.]+ ).*/#\1#'
}

{
  echo "### Simulator settle"
  echo
  echo "Proceeds after $prompt_samples samples in a row under ${prompt_seconds}s, or after ${max_seconds}s."
  echo
  echo '| Time (UTC) | Host background probe (s) | Simulator spawn (s) |'
  echo '| --- | --- | --- |'
} >> "$summary"

top_cpu
started=$(now)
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
  if under "$host" "$prompt_seconds" && under "$sim" "$prompt_seconds"; then
    streak=$((streak + 1))
  else
    streak=0
  fi
  elapsed=$(perl -e 'printf "%d\n", $ARGV[1] - $ARGV[0]' "$started" "$(now)")
  if [ "$streak" -ge "$prompt_samples" ]; then
    settled=1
    break
  fi
  [ "$elapsed" -ge "$max_seconds" ] && break
  if [ "$elapsed" -ge "$next_top" ]; then
    top_cpu
    next_top=$((next_top + 60))
  fi
  sleep 2
done
top_cpu

if [ "$settled" = 1 ]; then
  result="Settled after ${elapsed}s ($samples samples)."
else
  result="Still slow after ${elapsed}s ($samples samples); testing anyway."
  echo "::warning::Simulator settle: background work was still slow after ${elapsed}s. UI tests may fail at launch (\"does not have a process ID\"); the step retries them."
fi
echo "settle: $result"
{
  echo
  echo "$result"
} >> "$summary"
exit 0
