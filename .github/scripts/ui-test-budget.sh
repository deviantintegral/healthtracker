#!/bin/bash
# Prints, as a Markdown table, the gate seconds and app launches per UI test
# class from xcodebuild test logs, next to the class's line in
# ui-test-budget.txt. Report only: it exits 0 whatever the log holds.
#
# Usage: ui-test-budget.sh PLATFORM LOG...      (PLATFORM: macos, iphone, ipad)
#
# Columns: class, gate seconds, budget seconds, launches, launch budget,
# evidence seconds; then a total row. Seconds come from ui-test-durations.sh
# (so they always agree with the durations table). Launches are the
# `Launch ca.furrypaws.healthtracker.app.dev` activity lines (CI builds Debug)
# inside gate test cases (testEvidence tests don't count); a test that ran twice (a retry) counts the
# launches of its last run. A class over its seconds or launch budget is
# marked `over` and gets a `::warning::` line, and so does the total (over the
# classes that have a budget). A class with no budget line (or `-` for this
# platform) shows `no budget`. iPad has no budgets: its columns show `-`. A
# log with no UI tests says so. The output has the table first, then the
# warnings, so a caller can split them (the table goes to the job summary,
# the warnings stay on stdout, where Actions reads them).
#
# UI_TEST_BUDGET names another budget file (the self-test does). sed and awk
# only, so it runs on macOS too (bash 3.2).

set -eo pipefail

usage() {
  sed -n '6,6p' "$0" >&2
  exit 2
}

[ $# -ge 2 ] || usage
platform="$1"
shift
case "$platform" in
  macos) column=2 ;;
  iphone) column=4 ;;
  ipad) column=0 ;;
  *) usage ;;
esac
for log in "$@"; do
  [ -f "$log" ] || {
    echo "ui-test-budget: no such log: $log" >&2
    exit 2
  }
done

here="$(cd "$(dirname "$0")" && pwd)"
budget_file="${UI_TEST_BUDGET:-$here/ui-test-budget.txt}"
esc=$(printf '\033')
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

"$here/ui-test-durations.sh" "$@" > "$work/seconds"

# Launches per class: `Class count`, from each gate test's last run.
sed -e "s/${esc}\\[[0-9;]*m//g" "$@" |
  awk '
    /Test Case .-\[HealthTrackerUITests\.[A-Za-z0-9_]+ [A-Za-z0-9_]+\]. started[ .]/ {
      s = $0
      sub(/^.*HealthTrackerUITests\./, "", s)
      sub(/\]. started.*$/, "", s)
      current = s
      launches = 0
      next
    }
    current != "" && /t = +[0-9.]+s +Launch ca\.furrypaws\.healthtracker\.app\.dev *$/ { launches++; next }
    current != "" && /Test Case .-\[HealthTrackerUITests\.[A-Za-z0-9_]+ [A-Za-z0-9_]+\]. (passed|failed|skipped|exceeded)/ {
      split(current, parts, " ")
      if (parts[2] !~ /^testEvidence/) last[current] = launches
      current = ""
    }
    END {
      for (key in last) {
        split(key, parts, " ")
        total[parts[1]] += last[key]
      }
      for (class in total) print class, total[class]
    }' | sort > "$work/launches"

if [ ! -s "$work/seconds" ]; then
  echo "No UI tests found in the log."
  exit 0
fi

sed -e 's/#.*//' "$budget_file" | awk -v column="$column" '
  NF >= 5 {
    if (column == 0) next
    seconds = $(column); launches = $(column + 1)
    if (seconds != "-") print $1, seconds, launches
  }' > "$work/budget"

awk -v ipad="$([ "$column" -eq 0 ] && echo 1 || echo 0)" -v dir="$work" '
  function show(value, budget, over) {
    return value (over ? " over" : "")
  }
  BEGIN {
    while ((getline line < (dir "/budget")) > 0) {
      split(line, f, " ")
      budget_seconds[f[1]] = f[2]
      budget_launches[f[1]] = f[3]
      budgeted[f[1]] = 1
    }
    while ((getline line < (dir "/launches")) > 0) {
      split(line, f, " ")
      launch[f[1]] = f[2]
    }
    print "| Class | Gate s | Budget s | Launches | Launch budget | Evidence s |"
    print "|---|---:|---:|---:|---:|---:|"
  }
  {
    class = $1
    gate = $2 + 0
    evidence = $3 + 0
    count = launch[class] + 0
    if (ipad) {
      bs = "-"; bl = "-"; over_s = 0; over_l = 0
    } else if (class in budgeted) {
      bs = budget_seconds[class]; bl = budget_launches[class]
      over_s = (gate > bs + 0); over_l = (count > bl + 0)
      ran_budget_seconds += bs; ran_budget_launches += bl
      ran_gate += gate
      ran_launches += count
      if (over_s) warn[++warnings] = class " used " gate " s of UI gate time, over its budget of " bs " s"
      if (over_l) warn[++warnings] = class " launched the app " count " times, over its budget of " bl
    } else {
      bs = "no budget"; bl = "no budget"; over_s = 0; over_l = 0
    }
    printf "| %s | %s | %s | %s | %s | %d |\n", class, show(gate, bs, over_s), bs, show(count, bl, over_l), bl, evidence
    total_gate += gate
    total_launches += count
    total_evidence += evidence
  }
  END {
    if (ipad) {
      tbs = "-"; tbl = "-"; over_s = 0; over_l = 0
    } else {
      tbs = ran_budget_seconds + 0; tbl = ran_budget_launches + 0
      over_s = (ran_gate > tbs); over_l = (ran_launches > tbl)
      if (over_s) warn[++warnings] = "UI gate time " ran_gate " s is over the total budget of " tbs " s"
      if (over_l) warn[++warnings] = "App launches " ran_launches " is over the total launch budget of " tbl
    }
    printf "| **Total** | %s | %s | %s | %s | %d |\n", show(total_gate, tbs, over_s), tbs, show(total_launches, tbl, over_l), tbl, total_evidence
    for (i = 1; i <= warnings; i++) print "::warning::" warn[i]
  }' "$work/seconds"
