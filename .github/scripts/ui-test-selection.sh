#!/bin/bash
# Prints the xcodebuild test selection arguments for one UI test job, one
# per line. CI and scripts/mac-vm/guest-run.sh both use it, so a job picks
# the same tests everywhere.
#
# Usage: ui-test-selection.sh JOB [SELECTION...]
#
#   JOB        macos, ios or ipad
#   SELECTION  all, none, UI test class names (for example SiriTests), or
#              paths of UI test files from the checkout's root (for example
#              HealthTrackerUITests/SiriTests.swift, which selects the class
#              the file declares, or nothing if the file is gone), as
#              separate arguments or separated by spaces or newlines.
#              No selection means none.
#
# A UI test whose name starts with `testEvidence` is an evidence test: it
# only takes screenshots of an appearance or a state (README "CI").
#
#   macos, ios  Every gate test, plus the evidence tests of the selected
#               classes: prints a -skip-testing: for each evidence test in
#               a class that isn't selected. Prints nothing for all.
#   ipad        The iPad list's entries for the selected classes, as
#               -only-testing: arguments. Prints nothing when no entry is
#               selected, which means the job has nothing to run.
#
# The script reads source text and doesn't evaluate #if, so a skip can name
# a test the platform doesn't compile; xcodebuild ignores it. A class with
# no file selects nothing. macOS has bash 3.2, so no bash 4 features.

# No `set -u`: bash 3.2 treats an empty "$@" as unbound.
set -eo pipefail

usage() {
  sed -n '6,14p' "$0" >&2
  exit 2
}

[ $# -ge 1 ] || usage
job="$1"
shift
case "$job" in
  macos|ios|ipad) ;;
  *) usage ;;
esac

root="$(cd "$(dirname "$0")/../.." && pwd)"
tests_dir="$root/HealthTrackerUITests"

# The XCTestCase class a UI test file declares, if any.
class_of() {
  sed -nE 's/^.*class ([A-Za-z0-9_]+) *: *XCTestCase.*$/\1/p' "$1" | head -n 1
}

# The iPad job takes screenshots of iPad-relevant screens: quick logging,
# the backup flow's export, restore and result, Trends, duplicates,
# recipes, Siri's prefilled New Food, reference foods, empty meals and
# reminders. An entry is a class or Class/test.
ipad_list="
QuickLoggingTests
BackupUITests/testExportRestoreAndRestorePreviousData
TrendsTests
DuplicateFoodTests
RecipeTests
RecipeImportTests
RecipeSharingTests/testEvidenceSharingFlow
SiriTests
ReferenceFoodsTests
EmptyMealsTests
InspectorTests
FoodsWeightInspectorTests
ReminderTests
TodayTests/testSummaryStates
TodayInspectorTests
"

# Word-split the selection on spaces and newlines.
# shellcheck disable=SC2048,SC2086
set -- $*
all=false
selected=" "
for word in "$@"; do
  case "$word" in
    all) all=true ;;
    none) ;;
    *.swift)
      if [ -f "$root/$word" ]; then
        selected="$selected$(class_of "$root/$word") "
      fi
      ;;
    *) selected="$selected$word " ;;
  esac
done

is_selected() {
  $all && return 0
  case "$selected" in
    *" $1 "*) return 0 ;;
  esac
  return 1
}

if [ "$job" = ipad ]; then
  for entry in $ipad_list; do
    if is_selected "${entry%%/*}"; then
      echo "-only-testing:HealthTrackerUITests/$entry"
    fi
  done
  exit 0
fi

$all && exit 0
for file in "$tests_dir"/*.swift; do
  [ -f "$file" ] || continue
  class=$(class_of "$file")
  [ -n "$class" ] || continue
  is_selected "$class" && continue
  sed -nE 's/^[[:space:]]*func (testEvidence[A-Za-z0-9_]*)[[:space:]]*\(.*$/\1/p' "$file" |
    while read -r test; do
      echo "-skip-testing:HealthTrackerUITests/$class/$test"
    done
done
