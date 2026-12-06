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

# --- One file in each mapped folder ------------------------------------
narrow "SmokeTests DeveloperSettingsUITests TrendsTests" HealthTracker/Trends/TrendsView.swift
narrow "SmokeTests ReminderTests" HealthTracker/Reminders/ReminderScheduler.swift
# Siri's Spotlight indexing and the watch link run on every save, so they
# reach every class that saves foods or entries.
saves="SmokeTests AddFoodTests BarcodeTests DeveloperSettingsUITests DuplicateFoodTests EmptyMealsTests FoodsWeightInspectorTests InspectorTests LoggingFlowTests MealRecipeTests QuickLoggingTests RecipeImportTests RecipeTests ReferenceFoodsTests ReminderTests ScanFlowTests SiriTests TodayTests"
narrow "$saves" HealthTracker/Siri/SiriSupport.swift
narrow "SmokeTests BackupUITests DeveloperSettingsUITests" HealthTracker/Backup/BackupFlow.swift
narrow "SmokeTests FoodsWeightInspectorTests HealthUITests LoggingFlowTests" HealthTracker/Weight/WeightView.swift
narrow "SmokeTests BarcodeTests" HealthTracker/App/UITestSeed+Barcodes.swift
narrow "SmokeTests FoodsWeightInspectorTests TrendsTests" HealthTracker/App/UITestSeed+Trends.swift
narrow "SmokeTests AddFoodTests BarcodeTests DuplicateFoodTests MealRecipeTests RecipeImportTests RecipeTests ScanFlowTests" Packages/LabelScanning/Package.swift
narrow "$saves" Packages/HealthIntents/Package.swift
narrow "SmokeTests SiriTests" Packages/HealthIntents/Tests/HealthIntentsTests/SpotlightIndexerTests.swift
narrow "SmokeTests BackupUITests DeveloperSettingsUITests HealthUITests" Packages/HealthSync/Package.swift
narrow "SmokeTests RecipeImportTests RecipeTests" HealthTracker/RecipeImport/RecipeImportSheet.swift
# Several paths: the union, sorted, each class once.
narrow "SmokeTests DeveloperSettingsUITests ReminderTests TrendsTests" HealthTracker/Trends/TrendsView.swift HealthTracker/Reminders/ReminderRouting.swift HealthTracker/Trends/TrendCards.swift
# A multi-line selection (CI passes one path per line).
narrow "SmokeTests DeveloperSettingsUITests ReminderTests TrendsTests" "HealthTracker/Trends/TrendsView.swift
HealthTracker/Reminders/ReminderRouting.swift"

# --- Deleted and renamed files -----------------------------------------
narrow "SmokeTests DeveloperSettingsUITests TrendsTests" HealthTracker/Trends/DeletedLongAgo.swift
narrow "SmokeTests DeveloperSettingsUITests ReminderTests TrendsTests" HealthTracker/Trends/OldName.swift HealthTracker/Reminders/NewName.swift
# A glob character in a path is never expanded.
narrow "SmokeTests DeveloperSettingsUITests TrendsTests" "HealthTracker/Trends/*.swift"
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
narrow "SmokeTests DeveloperSettingsUITests TrendsTests" LICENSE HealthTracker/Trends/TrendsView.swift
full Makefile

# --- A changed test file: its gate class and its evidence --------------
narrow "SmokeTests SiriTests" HealthTrackerUITests/SiriTests.swift
check "SiriTests evidence runs" "0" "$("$script" macos HealthTrackerUITests/SiriTests.swift 2>/dev/null | grep -c 'SiriTests/')"
check "unselected evidence of a mapped class is skipped" "1" "$("$script" macos HealthTracker/Trends/TrendsView.swift 2>/dev/null | grep -c 'skip-testing:HealthTrackerUITests/TrendsTests/testEvidence')"
check "no skip names a class that isn't run" "0" "$("$script" macos HealthTracker/Trends/TrendsView.swift 2>/dev/null | grep '^-skip-testing:' | grep -vcE 'HealthTrackerUITests/(SmokeTests|TrendsTests|DeveloperSettingsUITests)/')"
check "a test file with the evidence of an app change" "SmokeTests DeveloperSettingsUITests SiriTests TrendsTests" "$(only macos HealthTrackerUITests/SiriTests.swift HealthTracker/Trends/TrendsView.swift | sed 's/^HealthTrackerTests //')"

# --- iPad is unchanged -------------------------------------------------
check "ipad none" "" "$("$script" ipad none)"
check "ipad app path" "" "$("$script" ipad HealthTracker/Trends/TrendsView.swift project.yml)"
check "ipad test file" "-only-testing:HealthTrackerUITests/SiriTests" "$("$script" ipad HealthTrackerUITests/SiriTests.swift)"
check "ipad test file with paths" "-only-testing:HealthTrackerUITests/SiriTests" "$("$script" ipad HealthTrackerUITests/SiriTests.swift HealthTracker/Trends/TrendsView.swift)"
check "ipad class name" "-only-testing:HealthTrackerUITests/TrendsTests" "$("$script" ipad TrendsTests)"
[ "$("$script" ipad all | wc -l)" -ge 10 ] || fail "ipad all should list the iPad entries"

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
