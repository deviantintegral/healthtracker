#!/bin/bash
# Fixture test for ui-test-budget.sh: the table, the budget comparison, the
# warnings and the exit status. Run it from anywhere:
#   bash .github/scripts/test-ui-test-budget.sh
# It reads small log excerpts in fixtures/ui-test-budget/ and a fixture budget
# file, never the repository's own. bash 3.2 compatible.

set -eo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
script="$here/ui-test-budget.sh"
fx="$here/fixtures/ui-test-budget"
export UI_TEST_BUDGET="$fx/budget.txt"
failures=0

fail() {
  echo "FAIL: $1" >&2
  failures=$((failures + 1))
}

# run ARGS...: sets $out and $status.
run() {
  status=0
  out=$("$script" "$@" 2>&1) || status=$?
}

expect_line() { # NAME FIXED_TEXT
  printf '%s\n' "$out" | grep -qF -- "$2" || fail "$1: no line containing '$2' in:
$out"
}

expect_no() { # NAME FIXED_TEXT
  if printf '%s\n' "$out" | grep -qF -- "$2"; then
    fail "$1: unexpected '$2' in:
$out"
  fi
}

expect_status() { # NAME WANT
  [ "$status" -eq "$2" ] || fail "$1: exit $status, want $2"
}

# Under budget: no warnings, gate and evidence kept apart.
run macos "$fx/under.log"
expect_status "under" 0
expect_line "under" "| AlphaTests | 70 | 100 | 2 | 2 | 10 |"
expect_line "under" "| BetaTests | 5 | 20 | 1 | 1 | 0 |"
expect_line "under" "| **Total** | 75 | 120 | 3 | 3 | 10 |"
expect_no "under" "::warning"

# Over budget in seconds and launches, and in total.
run macos "$fx/over.log"
expect_status "over" 0
expect_line "over" "| AlphaTests | 120 over | 100 | 3 over | 2 | 0 |"
expect_line "over" "::warning::AlphaTests used 120 s of UI gate time, over its budget of 100 s"
expect_line "over" "::warning::AlphaTests launched the app 3 times, over its budget of 2"
expect_line "over" "::warning::UI gate time 125 s is over the total budget of 120 s"
expect_line "over" "::warning::App launches 4 is over the total launch budget of 3"
expect_line "over" "| **Total** | 125 over | 120 | 4 over | 3 | 0 |"
expect_no "over" "BetaTests used"

# A retried test: seconds from the passed run, launches from the last run.
run macos "$fx/retried.log"
expect_status "retried" 0
expect_line "retried" "| AlphaTests | 70 | 100 | 2 | 2 | 0 |"
expect_no "retried" "::warning"

# A class with no budget line is shown, not warned about, and left out of the
# total's budget.
run macos "$fx/nobudget.log"
expect_status "nobudget" 0
expect_line "nobudget" "| GammaTests | 10 | no budget | 1 | no budget | 0 |"
expect_line "nobudget" "| **Total** | 15 | 20 | 2 | 1 | 0 |"
expect_no "nobudget" "::warning"

# A class marked '-' has no budget on that platform; the iPhone columns are
# read, not the Mac's.
run iphone "$fx/under.log"
expect_line "iphone" "| AlphaTests | 70 | 100 | 2 | 2 | 10 |"
expect_line "iphone" "| BetaTests | 5 | no budget | 1 | no budget | 0 |"

# iPad has no budgets and no warnings, however long its tests took.
run ipad "$fx/over.log"
expect_status "ipad" 0
expect_line "ipad" "| AlphaTests | 120 | - | 3 | - | 0 |"
expect_no "ipad" "::warning"

# Several logs (the iPhone shards) make one table.
run iphone "$fx/under.log" "$fx/nobudget.log"
expect_line "shards" "| GammaTests | 10 | no budget | 1 | no budget | 0 |"
expect_line "shards" "| **Total** | 85 | 100 | 4 | 2 | 10 |"

# An empty or cut-off log is not an error.
run macos "$fx/empty.log"
expect_status "empty" 0
expect_line "empty" "No UI tests found in the log."
expect_no "empty" "::warning"

# Wrong arguments are the only error.
run
expect_status "no arguments" 2
run tablet "$fx/under.log"
expect_status "bad platform" 2
run macos "$fx/missing.log"
expect_status "missing log" 2

if [ "$failures" -ne 0 ]; then
  echo "$failures failure(s)" >&2
  exit 1
fi
echo "ui-test-budget: all cases passed"
