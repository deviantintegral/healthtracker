#!/bin/bash
# Prints the per-class duration table that ui-test-durations.txt holds, from the
# logs of iPhone Test steps (the xcodebuild output, as `gh api
# repos/OWNER/REPO/actions/jobs/JOB_ID/logs --allow-escape-sequences`
# downloads it).
#
# Usage: ui-test-durations.sh LOG...
#
# Each line is `Class gate evidence`: the seconds the class's gate tests and
# its evidence tests (names starting with testEvidence) took. A test's
# duration is the longest one any log shows for a passed or skipped run, so a
# retry or a slow runner raises it a little rather than hiding it. A class
# whose tests all skip on iPhone gets a line of its (tiny) skip times. Whole
# seconds; a class no log ran has no line. sed and awk only, so it runs on macOS too.
#
# To refresh the table, take the logs of a recent full run (nightly, manual or
# the ui-evidence label: every class and every evidence test) and replace the
# data lines of ui-test-durations.txt with this output.

set -eo pipefail
[ $# -ge 1 ] || {
  sed -n '6,6p' "$0" >&2
  exit 2
}

esc=$(printf '\033')

sed -e "s/${esc}\\[[0-9;]*m//g" "$@" |
  sed -nE "s/^.*Test Case '-\[HealthTrackerUITests\.([A-Za-z0-9_]+) ([A-Za-z0-9_]+)\]' (passed|skipped) \(([0-9.]+) seconds\).*\$/\1 \2 \4/p" |
  awk '
    {
      key = $1 " " $2
      if (!(key in seconds) || $3 + 0 > seconds[key] + 0) seconds[key] = $3
    }
    END {
      for (key in seconds) {
        split(key, parts, " ")
        if (parts[2] ~ /^testEvidence/) evidence[parts[1]] += seconds[key]
        else gate[parts[1]] += seconds[key]
        seen[parts[1]] = 1
      }
      for (class in seen) printf "%s %d %d\n", class, gate[class] + 0.5, evidence[class] + 0.5
    }' | sort
