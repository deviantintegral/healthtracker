#!/bin/bash
# Fails on SwiftUI patterns the app must not use outside their one approved
# place. Static, because a unit test can't see them: the bug they cause only
# shows when a person (or a UI test, ScrollingTests) scrolls on an iPhone.
#
#   .inspector(   Only in HealthTracker/Inspector/SectionInspector.swift,
#                 inside `inspectorColumn(isAvailable:isPresented:content:)`.
#                 Even never shown, an inspector hosts the view in a
#                 container the navigation bar can't follow, so on iPhone a
#                 list's or form's large title collapsed on scrolling and
#                 didn't come back (issue #272, then Edit Food). Use
#                 `inspectorColumn`, passing `false` where the column can't
#                 show.
#
# Text after `//` is ignored. Works from any directory; CI's Linux job runs
# it. Prints one line, `UI pattern check: passed` or `... failed`, after any
# offending lines. bash 3.2 compatible.
#
#   bash scripts/check-ui-patterns.sh [ROOT]

set -o pipefail

root="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
cd "$root" || exit 2

# One rule a line, fields separated by @: a pattern (an awk extended
# regex), the allowed file (relative to the root), what to do instead. `.inspector(isPresented:` is SwiftUI's only inspector call,
# with or without the dot; `inspectorColumn(` and `inspector()` don't match.
rules='(^|[^A-Za-z0-9_])inspector[ \t]*\([ \t]*isPresented@HealthTracker/Inspector/SectionInspector.swift@use inspectorColumn(isAvailable:isPresented:content:), off where the column cannot show (see scripts/check-ui-patterns.sh)'

# Prints FILE:LINE:TEXT for each line of the Swift sources of the apps and
# packages matching $1, ignoring whatever follows `//` (comments).
uses() {
  find HealthTracker* Packages -name '*.swift' -not -path '*/.build/*' -print0 2>/dev/null \
    | xargs -0 awk -v pattern="$1" '{ code = $0; sub(/\/\/.*/, "", code); if (code ~ pattern) print FILENAME ":" FNR ":" $0 }'
}

status=0
while IFS='@' read -r pattern allowed advice; do
  [ -n "$pattern" ] || continue
  if ! all=$(uses "$pattern"); then
    echo "UI pattern check: couldn't search the sources"
    exit 2
  fi
  others=$(printf '%s\n' "$all" | grep -v "^$allowed:" | grep -v '^$' || true)
  if [ -n "$others" ]; then
    status=1
    while IFS= read -r match; do
      echo "error: $match: $advice" >&2
    done <<< "$others"
  fi
  # The allowed file keeps one use, the approved helper's.
  count=$(printf '%s\n' "$all" | grep -c "^$allowed:" || true)
  if [ "${count:-0}" -gt 1 ]; then
    status=1
    echo "error: $allowed calls it $count times; only its helper may" >&2
  fi
done <<< "$rules"

if [ "$status" -ne 0 ]; then
  echo "UI pattern check: failed"
  exit 1
fi
echo "UI pattern check: passed"
