#!/bin/bash
# Checks the UI test selection map before a push: runs
# `.github/scripts/ui-test-selection.sh --check` (the map, the duration table
# and the quarantine list; it counts new, unstaged files too) and the fixture
# test, then prints one line, `UI test map check: passed` or `... failed`, and
# exits non-zero on a failure. Works from any directory; CI's `changes` job
# runs it too. On a failure it prints what the two checks said; on success
# only their warnings. bash 3.2 compatible.
#
#   bash scripts/check-ui-test-map.sh

set -o pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
scripts="$root/.github/scripts"
output=$(mktemp)
trap 'rm -f "$output"' EXIT

status=0
{
  bash "$scripts/ui-test-selection.sh" --check || status=1
  bash "$scripts/test-ui-test-selection.sh" || status=1
} > "$output" 2>&1

if [ "$status" -ne 0 ]; then
  cat "$output" >&2
  echo "UI test map check: failed"
  exit 1
fi
grep '^warning:' "$output" >&2 || true
echo "UI test map check: passed"
