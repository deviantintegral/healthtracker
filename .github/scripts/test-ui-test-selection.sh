#!/bin/bash
# Fixture test for ui-test-selection.sh: the map, the fallback, the
# evidence rule and --check. Run it from anywhere:
#   bash .github/scripts/test-ui-test-selection.sh
# It reads the repository's own HealthTrackerUITests, so a renamed class
# fails here too. bash 3.2 compatible.

set -eo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
script="$here/ui-test-selection.sh"
failures=0

fail() {
  echo "FAIL: $1" >&2
  failures=$((failures + 1))
}

# check NAME EXPECTED ACTUAL
check() {
  [ "$2" = "$3" ] || fail "$1: expected [$2], got [$3]"
}

# The -only-testing: lines for JOB and a selection, on one line, without
# the common prefix.
only() {
  "$script" "$@" 2>/dev/null | { grep '^-only-testing:' || true; } |
    sed -e 's/^-only-testing://' -e 's#^HealthTrackerUITests/##' | tr '\n' ' ' | sed 's/ $//'
}

skips() {
  "$script" "$@" 2>/dev/null | { grep -c '^-skip-testing:' || true; }
}

# narrow PATHS...: macOS and iPhone agree, and the run is EXPECTED.
narrow() {
  local expected="$1"
  shift
  check "macos $*" "HealthTrackerTests $expected" "$(only macos "$@")"
  check "ios $*" "HealthTrackerTests $expected" "$(only ios "$@")"
}

# full PATHS...: the fallback prints what the same evidence selection
# printed before paths existed, here the evidence classes of the test
# files in the list.
full() {
  local classes="" word
  for word in "$@"; do
    case "$word" in
      HealthTrackerUITests/*.swift)
        [ -f "$root/$word" ] && classes="$classes $(sed -nE 's/^.*class ([A-Za-z0-9_]+) *: *XCTestCase.*$/\1/p' "$root/$word" | head -n 1)"
        ;;
    esac
  done
  for job in macos ios; do
    # shellcheck disable=SC2086
    check "$job fallback $*" "$("$script" $job $classes 2>/dev/null)" "$("$script" $job "$@" 2>/dev/null)"
  done
  check "fallback $* has no -only-testing" "" "$(only macos "$@")"
}

# stderr names the rule.
reason() {
  case "$("$script" macos "$2" 2>&1 >/dev/null)" in
    *"$1"*) ;;
    *) fail "stderr for $2 doesn't mention '$1'" ;;
  esac
}

# --- Nothing changed, and the old selections ---------------------------
none_output=$("$script" macos none 2>/dev/null)
check "no selection is none" "$none_output" "$("$script" macos 2>/dev/null)"
check "empty string is none" "$none_output" "$("$script" macos "" 2>/dev/null)"
full none
check "all prints nothing" "" "$("$script" macos all 2>/dev/null)"
check "ios all prints nothing" "" "$("$script" ios all 2>/dev/null)"
check "all with paths" "" "$("$script" macos all HealthTracker/Trends/TrendsView.swift 2>/dev/null)"
check "a class name keeps its evidence" "0" "$("$script" macos SiriTests | grep -c 'SiriTests/')"
[ "$("$script" macos SiriTests | wc -l)" -lt "$(echo "$none_output" | wc -l)" ] || fail "SiriTests should skip fewer evidence tests than none"
check "class names alone are a fallback" "" "$(only macos SiriTests)"

# --- gate-only (a push to main) ---------------------------------------
# A changed test file still runs its gate class, but none of its evidence
# tests, and the iPad job gets nothing.
narrow "SmokeTests SiriTests" gate-only HealthTrackerUITests/SiriTests.swift
check "gate-only skips the changed class's evidence" "$("$script" macos none 2>/dev/null | grep -c 'SiriTests/')" "$("$script" macos gate-only HealthTrackerUITests/SiriTests.swift 2>/dev/null | grep -c 'SiriTests/' || true)"
check "gate-only gives the iPad job nothing" "" "$("$script" ipad gate-only HealthTrackerUITests/SiriTests.swift 2>/dev/null)"
check "gate-only alone is none" "$none_output" "$("$script" macos gate-only 2>/dev/null)"
narrow "SmokeTests DeveloperSettingsUITests SettingsTests TrendsTests" gate-only HealthTracker/Trends/TrendsView.swift
full gate-only project.yml

# --- One file in each mapped folder ------------------------------------
narrow "SmokeTests DeveloperSettingsUITests SettingsTests TrendsTests" HealthTracker/Trends/TrendsView.swift
narrow "SmokeTests ReminderTests" HealthTracker/Reminders/ReminderScheduler.swift
# Siri's Spotlight indexing and the watch link run on every save, so they
# reach every class that saves foods or entries.
saves="SmokeTests AddFoodTests BarcodeTests DeveloperSettingsUITests DuplicateFoodTests EmptyMealsTests FoodsWeightInspectorTests InspectorTests LogDragTests LoggingFlowTests MealRecipeTests QuickLoggingTests RecipeImportTests RecipeTests ReferenceFoodsTests ReminderTests ScanFlowTests SiriTests TodayTests"
narrow "$saves" HealthTracker/Siri/SiriSupport.swift
narrow "SmokeTests BackupUITests DeveloperSettingsUITests" HealthTracker/Backup/BackupFlow.swift
narrow "SmokeTests FoodsWeightInspectorTests HealthUITests LoggingFlowTests ScrollingTests" HealthTracker/Weight/WeightView.swift
narrow "SmokeTests BarcodeTests" HealthTracker/App/UITestSeed+Barcodes.swift
narrow "SmokeTests FoodsWeightInspectorTests TrendsTests" HealthTracker/App/UITestSeed+Trends.swift
narrow "SmokeTests AddFoodTests BarcodeTests DuplicateFoodTests MealRecipeTests RecipeImportTests RecipeTests ScanFlowTests" Packages/LabelScanning/Package.swift
narrow "$saves" Packages/HealthIntents/Package.swift
narrow "SmokeTests SiriTests" Packages/HealthIntents/Tests/HealthIntentsTests/SpotlightIndexerTests.swift
narrow "SmokeTests BackupUITests DeveloperSettingsUITests HealthUITests" Packages/HealthSync/Package.swift
narrow "SmokeTests RecipeImportTests RecipeTests" HealthTracker/RecipeImport/RecipeImportSheet.swift
# Several paths: the union, sorted, each class once.
narrow "SmokeTests DeveloperSettingsUITests ReminderTests SettingsTests TrendsTests" HealthTracker/Trends/TrendsView.swift HealthTracker/Reminders/ReminderRouting.swift HealthTracker/Trends/TrendCards.swift
# A multi-line selection (CI passes one path per line).
narrow "SmokeTests DeveloperSettingsUITests ReminderTests SettingsTests TrendsTests" "HealthTracker/Trends/TrendsView.swift
HealthTracker/Reminders/ReminderRouting.swift"

# --- Deleted and renamed files -----------------------------------------
narrow "SmokeTests DeveloperSettingsUITests SettingsTests TrendsTests" HealthTracker/Trends/DeletedLongAgo.swift
narrow "SmokeTests DeveloperSettingsUITests ReminderTests SettingsTests TrendsTests" HealthTracker/Trends/OldName.swift HealthTracker/Reminders/NewName.swift
# A glob character in a path is never expanded.
narrow "SmokeTests DeveloperSettingsUITests SettingsTests TrendsTests" "HealthTracker/Trends/*.swift"
narrow "SmokeTests" HealthTrackerUITests/NoSuchTests.swift

# --- Unmapped and fallback paths ---------------------------------------
full HealthTracker/NewThing/X.swift
full HealthTracker/Info.plist
full skills-lock.json
full Packages/NewPackage/Package.swift
full Packages/HealthStore/Sources/HealthStore/Anything.swift
full HealthTrackerUITests/UITestSupport.swift
full HealthTracker/App/RootView.swift
full HealthTracker/App/UITestSeed.swift
full HealthTracker/Shared/Units.swift
full HealthTracker/Today/TodayView.swift
full HealthTracker/Sections/SectionView.swift
full HealthTracker/Inspector/InspectorPane.swift
full project.yml
full Config/HealthTracker.xcconfig
full .github/workflows/ci.yml
full .github/actions/setup-xcode/action.yml
full .github/scripts/ui-test-selection.sh
# One fallback path among mapped ones makes the whole run a fallback.
full HealthTracker/Trends/TrendsView.swift project.yml
reason "project.yml matches project.yml" project.yml
reason "isn't mapped to a subset" HealthTracker/NewThing/X.swift
reason "narrow" HealthTracker/Trends/TrendsView.swift
reason "all selected" all

# --- Smoke only --------------------------------------------------------
narrow "SmokeTests" HealthTrackerWatch/ContentView.swift
narrow "$saves" HealthTracker/Watch/WatchLink.swift
narrow "SmokeTests" HealthTrackerTests/AppStoreTests.swift
narrow "SmokeTests" Packages/HealthCore/Sources/HealthCore/Nutrient.swift
narrow "SmokeTests" README.md docs/mac-vm.md CLAUDE.md
narrow "SmokeTests" .ai/strikethroo/plans/x.md LICENSE-EXCEPTION.md version.txt renovate.json
# A top-level file with no extension is a path, not a class name.
narrow "SmokeTests DeveloperSettingsUITests SettingsTests TrendsTests" LICENSE HealthTracker/Trends/TrendsView.swift
full Makefile

# --- A changed test file: its gate class and its evidence --------------
narrow "SmokeTests SiriTests" HealthTrackerUITests/SiriTests.swift
check "SiriTests evidence runs" "0" "$("$script" macos HealthTrackerUITests/SiriTests.swift 2>/dev/null | grep -c 'SiriTests/')"
check "unselected evidence of a mapped class is skipped" "1" "$("$script" macos HealthTracker/Trends/TrendsView.swift 2>/dev/null | grep -c 'skip-testing:HealthTrackerUITests/TrendsTests/testEvidence')"
check "no skip names a class that isn't run" "0" "$("$script" macos HealthTracker/Trends/TrendsView.swift 2>/dev/null | grep '^-skip-testing:' | grep -vcE 'HealthTrackerUITests/(SmokeTests|TrendsTests|DeveloperSettingsUITests|SettingsTests)/')"
check "a test file with the evidence of an app change" "SmokeTests DeveloperSettingsUITests SettingsTests SiriTests TrendsTests" "$(only macos HealthTrackerUITests/SiriTests.swift HealthTracker/Trends/TrendsView.swift | sed 's/^HealthTrackerTests //')"

# --- iPad is unchanged -------------------------------------------------
check "ipad none" "" "$("$script" ipad none)"
check "ipad app path" "" "$("$script" ipad HealthTracker/Trends/TrendsView.swift project.yml)"
check "ipad test file" "-only-testing:HealthTrackerUITests/SiriTests" "$("$script" ipad HealthTrackerUITests/SiriTests.swift)"
check "ipad test file with paths" "-only-testing:HealthTrackerUITests/SiriTests" "$("$script" ipad HealthTrackerUITests/SiriTests.swift HealthTracker/Trends/TrendsView.swift)"
check "ipad class name" "-only-testing:HealthTrackerUITests/TrendsTests" "$("$script" ipad TrendsTests)"
[ "$("$script" ipad all | wc -l)" -ge 10 ] || fail "ipad all should list the iPad entries"

# --- iPhone shards -------------------------------------------------------
# Every selected class lands in exactly one shard, the unit tests in one,
# and the shards together run what the single job runs.
shard_lines() {
  # shard_lines SCRIPT K N SELECTION...: one sorted argument per line.
  local s="$1" k="$2" n="$3"
  shift 3
  "$s" --shard "$k/$n" ios "$@" 2>/dev/null | LC_ALL=C sort
}
declared=$(for f in "$root"/HealthTrackerUITests/*.swift; do
  sed -nE 's/^.*class ([A-Za-z0-9_]+) *: *XCTestCase.*$/\1/p' "$f" | head -n 1
done | LC_ALL=C sort)
every="-only-testing:HealthTrackerTests
$(printf '%s\n' "$declared" | sed 's#^#-only-testing:HealthTrackerUITests/#')"
every=$(printf '%s\n' "$every" | LC_ALL=C sort)

# union_check NAME SCRIPT EXPECTED_ONLY_TESTING_LINES SELECTION...
union_check() {
  local name="$1" s="$2" expected="$3" a b
  shift 3
  a=$(shard_lines "$s" 1 2 "$@")
  b=$(shard_lines "$s" 2 2 "$@")
  check "$name: the shards together run the expected classes" "$expected" "$(printf '%s\n%s\n' "$a" "$b" | grep '^-only-testing:' | LC_ALL=C sort)"
  check "$name: no class in both shards" "" "$(printf '%s\n%s\n' "$a" "$b" | grep '^-only-testing:' | LC_ALL=C sort | uniq -d)"
  grep -q '^-only-testing:HealthTrackerUITests' <<< "$a" || fail "$name: shard 1 is empty"
  grep -q '^-only-testing:HealthTrackerUITests' <<< "$b" || fail "$name: shard 2 is empty"
  # The evidence skips are the single job's, split between the shards.
  check "$name: the shards' skips are the single job's" \
    "$("$s" ios "$@" 2>/dev/null | grep '^-skip-testing:' | LC_ALL=C sort)" \
    "$(printf '%s\n%s\n' "$a" "$b" | grep '^-skip-testing:' | LC_ALL=C sort)"
}
single_only() {
  "$script" ios "$@" 2>/dev/null | grep '^-only-testing:' | LC_ALL=C sort
}
# A full run has no -only-testing: arguments, so its expectation is every
# declared class. The skips of a full run are the single job's, too.
union_check "none" "$script" "$every" none
union_check "all" "$script" "$every" all
union_check "fallback" "$script" "$every" project.yml
union_check "evidence of a fallback" "$script" "$every" project.yml HealthTrackerUITests/SiriTests.swift
narrow_expected=$(single_only HealthTracker/Trends/TrendsView.swift HealthTracker/Reminders/ReminderRouting.swift)
union_check "narrow" "$script" "$narrow_expected" HealthTracker/Trends/TrendsView.swift HealthTracker/Reminders/ReminderRouting.swift
union_check "narrow with a test file" "$script" "$(single_only HealthTracker/Siri/SiriSupport.swift HealthTrackerUITests/SiriTests.swift)" HealthTracker/Siri/SiriSupport.swift HealthTrackerUITests/SiriTests.swift
check "the same split every time" "$(shard_lines "$script" 1 2 all)" "$(shard_lines "$script" 1 2 all)"
# Balanced by the table: neither shard of a full run is more than a fifth
# longer than the other.
load() {
  local total=0 class seconds
  for class in $("$script" --shard "$1/2" ios all 2>/dev/null | sed -nE 's#^-only-testing:HealthTrackerUITests/##p'); do
    seconds=$(awk -v c="$class" '$1 == c { print $2 + $3 }' "$here/ui-test-durations.txt")
    total=$((total + ${seconds:-60}))
  done
  echo "$total"
}
a=$(load 1)
b=$(load 2)
if [ $((a * 5)) -gt $((b * 6)) ] || [ $((b * 5)) -gt $((a * 6)) ]; then
  fail "unbalanced shards: $a s and $b s"
fi
# The count: a full run splits, a small one doesn't (the second runner would
# cost more than it saves).
check "shards for all" "2" "$("$script" --shard-count all 2>/dev/null)"
check "shards for a fallback" "2" "$("$script" --shard-count project.yml 2>/dev/null)"
check "shards for none" "2" "$("$script" --shard-count none 2>/dev/null)"
check "shards for smoke only" "1" "$("$script" --shard-count README.md 2>/dev/null)"
check "shards for a small narrow run" "1" "$("$script" --shard-count HealthTracker/Trends/TrendsView.swift 2>/dev/null)"
# A class name alone is a fallback run too (see above).
check "shards for a class name" "2" "$("$script" --shard-count SiriTests 2>/dev/null)"
# Bad arguments.
"$script" --shard 3/2 ios all >/dev/null 2>&1 && fail "--shard 3/2 should be refused"
"$script" --shard 1/2 macos all >/dev/null 2>&1 && fail "--shard on macos should be refused"
"$script" --shard 1/2 >/dev/null 2>&1 && fail "--shard without a job should be refused"

# --- --check ------------------------------------------------------------
"$script" --check 2>/dev/null || fail "--check fails on the tree"
check "--check is quiet on the tree" "" "$("$script" --check 2>&1)"

# A broken map, on a copy of the repository's file names and test files.
fake=$(mktemp -d)
trap 'rm -rf "$fake"' EXIT
mkdir -p "$fake/.github/scripts"
(
  cd "$fake"
  git -C "$root" ls-files | sed -n 's#/[^/]*$##p' | sort -u | tr '\n' '\0' | xargs -0 mkdir -p
  git -C "$root" ls-files | tr '\n' '\0' | xargs -0 touch
)
cp "$root"/HealthTrackerUITests/*.swift "$fake/HealthTrackerUITests/"
# An empty duration table: every class is unknown.
: > "$fake/.github/scripts/ui-test-durations.txt"
git -C "$fake" init -q
git -C "$fake" add -A
broken_check() {
  # broken_check NAME SED_EXPRESSION EXPECTED_MESSAGE
  sed "$2" "$script" > "$fake/.github/scripts/ui-test-selection.sh"
  chmod +x "$fake/.github/scripts/ui-test-selection.sh"
  git -C "$fake" add -A
  local out
  if out=$("$fake/.github/scripts/ui-test-selection.sh" --check 2>&1); then
    fail "$1: --check passed"
  fi
  case "$out" in
    *"$3"*) ;;
    *) fail "$1: expected '$3' in [$out]" ;;
  esac
}
cp "$script" "$fake/.github/scripts/ui-test-selection.sh"
chmod +x "$fake/.github/scripts/ui-test-selection.sh"
git -C "$fake" add -A
"$fake/.github/scripts/ui-test-selection.sh" --check 2>/dev/null || fail "--check fails on the fake tree"
# Classes the table doesn't list are dealt out by name, and none is dropped.
union_check "unknown classes" "$fake/.github/scripts/ui-test-selection.sh" "$every" all
unknown_a=$(shard_lines "$fake/.github/scripts/ui-test-selection.sh" 1 2 all | grep -c '^-only-testing:HealthTrackerUITests/')
unknown_b=$(shard_lines "$fake/.github/scripts/ui-test-selection.sh" 2 2 all | grep -c '^-only-testing:HealthTrackerUITests/')
if [ $((unknown_a - unknown_b)) -gt 1 ] || [ $((unknown_b - unknown_a)) -gt 1 ]; then
  fail "round-robin split $unknown_a and $unknown_b classes"
fi
# A table line for a class that's gone fails --check.
echo "GoneTests 10 0" > "$fake/.github/scripts/ui-test-durations.txt"
if out=$("$fake/.github/scripts/ui-test-selection.sh" --check 2>&1); then
  fail "--check passed with a stale table line"
fi
case "$out" in
  *"lists GoneTests"*) ;;
  *) fail "stale table line: [$out]" ;;
esac
: > "$fake/.github/scripts/ui-test-durations.txt"
broken_check "missing class" 's#^HealthTracker/Trends/ .*#HealthTracker/Trends/ NoSuchTests#' "names NoSuchTests"
broken_check "missing folder" 's#^HealthTracker/Reminders/ #HealthTracker/Gone/ #' "'HealthTracker/Gone/' matches no tracked path"

# A new folder only warns: the check passes, and a change there falls back.
mkdir -p "$fake/HealthTracker/NewThing"
: > "$fake/HealthTracker/NewThing/X.swift"
git -C "$fake" add -A
cp "$script" "$fake/.github/scripts/ui-test-selection.sh"
chmod +x "$fake/.github/scripts/ui-test-selection.sh"
warned=$("$fake/.github/scripts/ui-test-selection.sh" --check 2>&1) || fail "--check failed on a new folder"
case "$warned" in
  *"warning: HealthTracker/NewThing/ has no map entry"*) ;;
  *) fail "no warning for a new folder: [$warned]" ;;
esac

if [ "$failures" -gt 0 ]; then
  echo "$failures failure(s)" >&2
  exit 1
fi
echo "ui-test-selection: all cases passed"
