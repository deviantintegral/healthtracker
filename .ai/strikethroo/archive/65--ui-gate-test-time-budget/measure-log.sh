#!/bin/bash
# Measures UI test time from the logs of iPhone or macOS Test steps (the
# xcodebuild output, as `gh api repos/OWNER/REPO/actions/jobs/JOB_ID/logs
# --allow-escape-sequences` downloads it). One-time measurement for plan 65.
#
# Usage: measure-log.sh LOG...                    per-class table
#        measure-log.sh --tests PLATFORM LOG...   per-test TSV rows
#
# Per-class output, one line per class and a TOTAL line:
#   class gate_s evidence_s gate_launches gate_longread_s
# gate_s / evidence_s: summed test durations (a test's longest passed or
# skipped run across the logs, as ui-test-durations.sh does). gate_launches:
# top-level `Open ca.furrypaws.healthtracker` activities in the gate tests.
# gate_longread_s: seconds inside runs of 15 or more consecutive top-level read
# activities (Checking existence, Find the, Get number of matches, Requesting
# snapshot, Waiting N s for ...) with no other activity between them, summed
# over gate tests (last read's `t =` minus the first's).
#
# --tests prints: class<TAB>test<TAB>PLATFORM<TAB>seconds<TAB>launches<TAB>longread_s
# Launches and long-read time come from the run that gave the longest passed
# or skipped time. sed and awk only.

set -eo pipefail
mode=class
platform=""
if [ "$1" = "--tests" ]; then
  mode=tests
  platform=$2
  shift 2 || true
fi
[ $# -ge 1 ] || {
  sed -n '6,7p' "$0" >&2
  exit 2
}

esc=$(printf '\033')

for log in "$@"; do
  sed -e "s/${esc}\\[[0-9;]*m//g" -e 's/^\xef\xbb\xbf//' -e 's/^[0-9T:.-]*Z //' "$log" |
    awk '
      function flush() {
        if (runlen >= 15) longread += runlast - runfirst
        runlen = 0
      }
      /^Test Case .-\[HealthTrackerUITests\./ {
        line = $0
        id = line
        sub(/^Test Case .-\[HealthTrackerUITests\./, "", id)
        sub(/\].*$/, "", id)
        if (line ~ /\]. started/) {
          cur = id
          launches = 0; longread = 0; runlen = 0
          next
        }
        if (line ~ /\]. (passed|skipped) \(/) {
          secs = line
          sub(/^.*\]. (passed|skipped) \(/, "", secs)
          sub(/ seconds.*$/, "", secs)
          flush()
          split(id, p, " ")
          printf "%s\t%s\t%s\t%d\t%.1f\n", p[1], p[2], secs, launches, longread
          cur = ""
        }
        next
      }
      cur != "" && /^    t = +[0-9.]+s [^ ]/ {
        t = $3; sub(/s$/, "", t); t += 0
        text = $0
        sub(/^    t = +[0-9.]+s /, "", text)
        if (text ~ /^(Checking existence|Find the|Get number of matches|Requesting snapshot|Waiting [0-9.]+s for)/) {
          if (runlen == 0) runfirst = t
          runlen++; runlast = t
        } else {
          flush()
          if (text ~ /^Open ca\.furrypaws\.healthtracker$/) launches++
        }
      }'
done |
  awk -F'\t' -v mode="$mode" -v platform="$platform" '
    {
      key = $1 "\t" $2; secs = $3 + 0
      if (!(key in best) || secs > best[key]) {
        best[key] = secs; launch[key] = $4; lr[key] = $5
      }
    }
    END {
      for (key in best) {
        split(key, p, "\t")
        class = p[1]; test = p[2]
        if (mode == "tests") {
          printf "%s\t%s\t%s\t%.0f\t%d\t%.0f\n", class, test, platform, best[key], launch[key], lr[key]
          continue
        }
        seen[class] = 1
        if (test ~ /^testEvidence/) ev[class] += best[key]
        else { gate[class] += best[key]; gl[class] += launch[key]; glr[class] += lr[key] }
      }
      if (mode == "class") {
        for (c in seen) {
          printf "%s %d %d %d %d\n", c, gate[c] + 0.5, ev[c] + 0.5, gl[c], glr[c] + 0.5
          tg += gate[c]; te += ev[c]; tl += gl[c]; tr += glr[c]
        }
        printf "TOTAL %d %d %d %d\n", tg + 0.5, te + 0.5, tl, tr + 0.5
      }
    }' | LC_ALL=C sort
