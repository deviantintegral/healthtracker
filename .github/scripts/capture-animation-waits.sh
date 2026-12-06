#!/bin/bash
# Captures what the simulator shows while XCTest waits for the app's
# animations to finish.
#
# Usage: capture-animation-waits.sh LOG UDID OUTDIR
#
# Runs until killed. Each time LOG gets XCTest's "App animations complete
# notification not received" line (at most 4 times), it writes to OUTDIR:
# a simulator screenshot, the app's log for the last 2 minutes, and a
# system-wide spindump. XCTest gives up on that wait after 60 s and the
# tests usually trigger a second one straight away, so the capture lands
# inside the next wait.
#
# Why: in runs 47617690528, 47618486431 and 47637929465 the first toolbar
# overflow menu opened by most RecipeImportTests launches waited twice for
# 60 s, and it never happens on the Mac VMs. This is diagnosis only; remove
# it once the cause is found.

set -u
log="$1"
udid="$2"
out="$3"
pattern='App animations complete notification not received'
taken=0
seen=0
mkdir -p "$out"

while [ "$taken" -lt 4 ] && sleep 2; do
  count=$(grep -c "$pattern" "$log" 2>/dev/null || true)
  [ "${count:-0}" -gt "$seen" ] || continue
  seen=$count
  taken=$((taken + 1))
  stamp=$(date -u +%H%M%S)
  echo "capture-animation-waits: capture $taken at $stamp" >&2
  xcrun simctl io "$udid" screenshot "$out/animation-wait-$stamp.png" >/dev/null 2>&1
  sudo spindump -noTarget 3 10 -file "$out/animation-wait-$stamp-spindump.txt" -noBulkSymbolication \
    >/dev/null 2>&1
  xcrun simctl io "$udid" screenshot "$out/animation-wait-$stamp-after.png" >/dev/null 2>&1
  xcrun simctl spawn "$udid" log show --last 2m --style compact \
    --predicate 'process == "HealthTracker" OR process == "SpringBoard" OR process == "backboardd"' \
    > "$out/animation-wait-$stamp-log.txt" 2>&1
  grep -B 30 "$pattern" "$log" | tail -n 40 > "$out/animation-wait-$stamp-test-log.txt"
done
