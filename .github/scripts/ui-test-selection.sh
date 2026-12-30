#!/bin/bash
# Prints the xcodebuild test selection arguments for one UI test job, one
# per line. CI and scripts/mac-vm/guest-run.sh both use it, so a job picks
# the same tests everywhere.
#
# Usage: ui-test-selection.sh JOB [SELECTION...]
#        ui-test-selection.sh --shard K/N ios [SELECTION...]
#        ui-test-selection.sh --shard-count [SELECTION...]
#        ui-test-selection.sh --quarantined JOB [SELECTION...]
#        ui-test-selection.sh --evidence JOB [SELECTION...]
#        ui-test-selection.sh --check
#
#   JOB        macos, ios or ipad
#   SELECTION  all, none, gate-only, quarantine-all, UI test class names (for example SiriTests), or
#              paths from the checkout's root (the files a PR changes,
#              including deleted ones, and both names of a renamed one),
#              as separate arguments or separated by spaces or newlines.
#              A word is a class name when it is a plain name ending in
#              Tests; any other word but all and none is a path. No
#              selection means none. `gate-only` (a push to main) selects
#              no class for evidence, so a changed test file runs only its
#              gate tests, and the ipad job gets nothing. `quarantine-all`
#              only matters to --quarantined (below); other runs ignore it.
#
# A UI test whose name starts with `testEvidence` is an evidence test: it
# only takes screenshots of an appearance or a state (docs/ui-tests.md).
# HealthTrackerUITests/<File>.swift selects the class the file declares for
# evidence (nothing if the file is gone), as it always has.
#
#   macos, ios  With no path, with `all`, or when a path resolves to `all`
#               (only HealthTrackerUITests/UITestSupport.swift): every gate
#               test, plus the evidence tests of the selected classes (a
#               -skip-testing: for each evidence test in a class that isn't
#               selected; nothing for all).
#               Otherwise a narrow run (docs/ui-tests.md): -only-testing: for the
#               unit tests (HealthTrackerTests) and these classes, then a
#               -skip-testing: for each evidence test of those classes that
#               isn't selected for evidence:
#                 1. always: SmokeTests, the classes given as words or by a
#                    changed HealthTrackerUITests file, and the core set
#                    (`core_classes` below) when any path resolves to `core`;
#                 2. then the classes the map gives each changed path, in
#                    the paths' order and each line's order, one at a time
#                    while their table seconds fit what is left of
#                    `cap_seconds`. The classes that don't fit are deferred,
#                    named on stderr ("deferred (over the N s cap)"), and
#                    left to the full run on main. The fill goes on past a
#                    class that doesn't fit, to later and smaller ones.
#               The always-run classes count against the cap but are never
#               dropped, so a run can pass it with them alone.
#   ipad        The iPad list's entries for the evidence-selected classes,
#               as -only-testing: arguments. Prints nothing when no entry
#               is selected, which means the job has nothing to run.
#               Paths never change it beyond the class files they name.
#
# Quarantine (docs/ui-tests.md): ui-test-quarantine.txt next to this script lists
# tests known to fail on unchanged main, one `Class/test #ISSUE` per line (a
# line with # in column 0 is a comment and blank lines are ignored; the
# header there gives the entry and exit rules). UI_TEST_QUARANTINE names
# another file, for the fixture test. A missing file is an empty list.
#   Blocking runs  macos, ios and every shard add a -skip-testing: for each
#               listed test whose class the output covers (every class in a
#               full run, the run's classes in a narrow one, the shard's
#               classes in a shard), unless the evidence rule already skips
#               it. The ipad job drops an entry that is a listed test and
#               skips the listed tests of a whole-class entry.
#   --quarantined JOB [SELECTION...]
#               Prints -only-testing:HealthTrackerUITests/Class/test for the
#               quarantined tests a non-blocking step should run: every one
#               for `all` and for `quarantine-all` (the 4-hourly run), else
#               those whose class's test file is a changed path or whose
#               class is named as a word. Nothing otherwise, and nothing for
#               ipad; the step then has nothing to do.
#
# Evidence tests on their own: `--evidence JOB [SELECTION...]` prints
# -only-testing: for each evidence test of the evidence-selected classes
# (every class for `all`), without the quarantined ones, and nothing for
# ipad. The macOS job runs them in a step of their own in a run of everything,
# after `macos none`, which is every gate test: together they are `macos all`.
#
# The map (`gate_map` below, the only copy) takes each path to its first
# matching line: `PREFIX Class...` (those gate classes, most relevant first:
# a folder's own classes lead), `PREFIX smoke` (no UI test beyond
# SmokeTests), `PREFIX core` (the core set) or `PREFIX all` (every gate
# test). A prefix ending in `/` is a folder; otherwise the path starts with
# it; `*.ext` matches by suffix. File entries come before their folder. A
# changed HealthTrackerUITests file that declares a class maps to that class
# (always run), UITestSupport.swift to all, and any other path, mapped by no
# line, to core.
#
# Shards (docs/ui-tests.md): the iPhone job's classes are split
# between runners.
#
#   --shard K/N ios   The same tests as `ios`, as -only-testing: arguments for
#                     shard K of N: the classes `ios` would run (every class
#                     in a full run), split by estimated duration. The unit
#                     tests go in one shard, and every class in exactly one.
#   --shard-count     1 or 2: how many iPhone shards the selection needs. A
#                     narrow run is always 1 (a pull request has one iPhone
#                     job; the cap keeps it short, and the always-run classes
#                     are never split). A run of every gate test is 2 when its
#                     estimate, the duration table's seconds for its classes,
#                     reaches `shard_threshold` seconds (below that, the
#                     extra runner's build, boot and settle time cost more
#                     than they save).
#
# The table is ui-test-durations.txt next to this script (made by
# ui-test-durations.sh from a full run's log). A class it doesn't list takes
# `unknown_seconds` and is dealt out round-robin by name, starting with the
# lighter shard, so a new class is always run and never throws a shard off by
# much. --check fails on a table line naming a class that no longer exists,
# and warns about a declared class the table doesn't list.
#
# stderr says which rule chose the selection; stdout is only the arguments.
#
# --check keeps the map honest: it fails when an entry's prefix matches no
# tracked path (or untracked one that git doesn't ignore, so a new folder
# passes before it is staged) or names a class no HealthTrackerUITests file
# declares, and when a quarantine line names a test its class doesn't declare
# or has no #ISSUE number. It also warns about folders under HealthTracker/ and Packages/ with no entry (a
# change there runs the core set).
#
# The script reads source text and doesn't evaluate #if, so a skip can name
# a test the platform doesn't compile; xcodebuild ignores it. A class with
# no file selects nothing. macOS has bash 3.2, so no bash 4 features.

# No `set -u`: bash 3.2 treats an empty "$@" as unbound.
set -eo pipefail

usage() {
  sed -n '6,11p' "$0" >&2
  exit 2
}

[ $# -ge 1 ] || usage
shard=""
quarantined=false
evidence_only=false
case "$1" in
  --quarantined|--evidence)
    [ $# -ge 2 ] || usage
    if [ "$1" = --evidence ]; then evidence_only=true; else quarantined=true; fi
    shift
    ;;
esac
if ! $quarantined && ! $evidence_only && [ "$1" = --shard ]; then
  [ $# -ge 3 ] || usage
  shard="$2"
  shift 2
  case "$shard" in
    [1-9]/[1-9]) [ "${shard%/*}" -le "${shard#*/}" ] || usage ;;
    *) usage ;;
  esac
  [ "$1" = ios ] || usage
fi
job="$1"
shift
case "$job" in
  macos|ios|ipad|--check|--shard-count) ;;
  *) usage ;;
esac
if $quarantined || $evidence_only; then
  case "$job" in
    macos|ios|ipad) ;;
    *) usage ;;
  esac
fi

root="$(cd "$(dirname "$0")/../.." && pwd)"
tests_dir="$root/HealthTrackerUITests"
quarantine="${UI_TEST_QUARANTINE:-$(cd "$(dirname "$0")" && pwd)/ui-test-quarantine.txt}"

# Sharding (see the header). Seconds: a run is split when its estimate
# reaches the threshold; the unit tests and a class the table doesn't list
# count as the last two. The unit tests ran in 36 s on the iPhone simulator
# (2026-12-24, with the page loader's tests).
durations="$(cd "$(dirname "$0")" && pwd)/ui-test-durations.txt"
shard_threshold=900
unit_seconds=36
unknown_seconds=60
# The time cap on a narrow run (see the header), in the table's seconds. A
# Test step takes about 1.2 to 1.5 times its table seconds, so this is
# around 10 minutes of tests.
cap_seconds=450

# The core set: app launch and every section (SmokeTests), logging a food end
# to end, adding a food from the Log including the scan path, and Today, every
# test's landing screen. It runs when a changed path is shared or unmapped.
core_classes="SmokeTests LoggingFlowTests AddFoodTests TodayTests"

# The XCTestCase class a UI test file declares, if any.
class_of() {
  sed -nE 's/^.*class ([A-Za-z0-9_]+) *: *XCTestCase.*$/\1/p' "$1" | head -n 1
}

# The quarantine list's entries, one `Class/test #ISSUE` line each: no
# comment (# in column 0) and no blank line. A missing file is an empty list.
quarantine_lines() {
  [ -f "$quarantine" ] || return 0
  grep -vE '^(#|[[:space:]]*$)' "$quarantine" || true
}

# The iPad job takes screenshots of iPad-relevant screens: quick logging,
# the backup flow's export, restore and result, Trends, duplicates,
# recipes, Siri's prefilled New Food, reference foods, empty meals and
# reminders, Quick Calories (the inspector's quick fields), and the food
# form (its keyboard bar and the toolbar's More menu). An entry
# is a class or Class/test.
ipad_list="
QuickLoggingTests
BackupUITests/testExportRestoreAndRestorePreviousData
TrendsTests
DuplicateFoodTests
FoodFormTests
FoodDetailTests
RecipeTests
RecipeImportTests
MealRecipeTests
RecipeSharingTests/testEvidenceSharingFlow
SiriTests
ReferenceFoodsTests
EmptyMealsTests
InspectorTests
QuickCaloriesTests
FoodsWeightInspectorTests
ReminderTests
TodayTests/testSummaryStates
TodayTests/testSetGoalFromTheGoalRow
TodayTests/testEvidenceNoGoalScreenshots
TodayInspectorTests
WelcomeTests/testEvidenceWelcomeAndTips
WelcomeTests/testEvidenceWelcomeAppleHealth
WelcomeTests/testEvidenceWelcomeICloud
WelcomeTests/testEvidenceWhatsNew
"

# Classes that reach a feature, found by reading the UI tests: the
# sections each visits and the launch arguments (seeds, stubs) it uses.
# A folder lists the classes that exercise it from anywhere, not only the
# ones named after it; over-selecting is safe, under-selecting isn't.
# Today is every class's landing screen, with seeds SmokeTests doesn't
# use, so it runs the core set. Code that runs on every save in every test
# (Siri's Spotlight indexing, the iPhone's watch link) maps to the classes
# that save foods and entries. Each list is in the order the cap fills it:
# the classes that test the folder directly first, the ones that only pass
# through it last. LogDragTests is macOS-only (0 s on the iPhone), so it
# goes after them and never displaces an iPhone class.
scan="ScanFlowTests BarcodeTests AddFoodTests DuplicateFoodTests RecipeImportTests RecipeTests MealRecipeTests"
health="HealthUITests BackupUITests DeveloperSettingsUITests"
log="LoggingFlowTests QuickLoggingTests EmptyMealsTests LogDayTests AddFoodTests MealRecipeTests ScanFlowTests BarcodeTests ReferenceFoodsTests DuplicateFoodTests RecipeTests InspectorTests TodayTests ReminderTests DeveloperSettingsUITests UndoTests LogDragTests QuickCaloriesTests RestaurantMenuTests"
foods="FoodFormTests FoodDetailTests FoodsWeightInspectorTests DuplicateFoodTests ReferenceFoodsTests RecipeTests MealRecipeTests RecipeImportTests BarcodeTests ScanFlowTests AddFoodTests SiriTests LoggingFlowTests QuickLoggingTests DeveloperSettingsUITests UndoTests RestaurantMenuTests"
recipes="RecipeTests MealRecipeTests RecipeImportTests FoodDetailTests FoodsWeightInspectorTests"

# Changed path to gate classes (see the header). First match wins.
gate_map() {
  cat <<EOF
*.md smoke
.ai/ smoke
.claude/ smoke
scripts/mac-vm/ smoke
scripts/ui-strings.py smoke
scripts/check-ui-patterns.sh smoke
LICENSE smoke
renovate.json smoke
release-please-config.json smoke
.release-please-manifest.json smoke
version.txt smoke
docs/ smoke
LabelScanningEvaluation/ smoke
.github/workflows/pr-title.yml smoke
.github/workflows/release-please.yml smoke
.github/workflows/testflight.yml smoke
.github/workflows/cloudkit-schema.yml smoke
.github/scripts/cloudkit-schema-issue.sh smoke
.github/scripts/ui-test-selection.sh smoke
.github/scripts/test-ui-test-selection.sh smoke
.github/scripts/ui-test-durations.sh smoke
.github/scripts/ui-test-durations.txt smoke
scripts/check-ui-test-map.sh smoke
.github/scripts/ui-test-quarantine.txt smoke
.github/workflows/ core
.github/actions/ core
.github/scripts/ core
project.yml core
Config/ core
HealthTrackerUITests/UITestSupport.swift all
HealthTrackerTests/ smoke
HealthTrackerWatch/ smoke
HealthTrackerWatchWidgets/ smoke
HealthTrackerWatchShared/ smoke
HealthTracker/Watch/ $log $foods
Packages/HealthCore/ smoke
Packages/HealthStore/ core
Packages/LabelScanning/ $scan
Packages/HealthIntents/Tests/ SiriTests
Packages/HealthIntents/ SiriTests $log $foods
Packages/HealthSync/ $health
HealthTracker/App/UITestSeed+Trends.swift TrendsTests FoodsWeightInspectorTests
HealthTracker/App/UITestSeed+Barcodes.swift BarcodeTests
HealthTracker/App/UITestSeed+WeightGoal.swift WeightGoalTests
HealthTracker/App/UITestSeed+Restaurants.swift RestaurantMenuTests
HealthTracker/App/SampleDishPhoto.swift $recipes
HealthTracker/App/ICloudEvents.swift SettingsTests
HealthTracker/App/ICloudSyncMonitor.swift SettingsTests
HealthTracker/App/ core
HealthTracker/Shared/ActionBanner.swift UndoTests AddFoodTests QuickLoggingTests WeightGoalTests
HealthTracker/Shared/DeletedItemAlert.swift UndoTests
HealthTracker/Shared/UndoBanner.swift UndoTests AddFoodTests WeightGoalTests
HealthTracker/Shared/UnsavedChanges.swift UndoTests ScanFlowTests RecipeImportTests RecipeTests MealRecipeTests RecipeSharingTests DuplicateFoodTests ScrollingTests FoodsWeightInspectorTests ReferenceFoodsTests BarcodeTests
HealthTracker/Shared/ core
HealthTracker/Sections/ core
HealthTracker/Inspector/ core
HealthTracker/Settings/ICloudSyncSection.swift SettingsTests BackupUITests
HealthTracker/Settings/ core
HealthTracker/Log/ $log
HealthTracker/Foods/FoodForm.swift FoodFormTests ScrollingTests $foods
HealthTracker/Foods/Restaurant RestaurantMenuTests $foods
HealthTracker/Foods/ $foods
HealthTracker/Today/ core
HealthTracker/Weight/ FoodsWeightInspectorTests HealthUITests LoggingFlowTests ScrollingTests WeightGoalTests TrendsTests ReminderTests UndoTests
HealthTracker/Trends/ TrendsTests DeveloperSettingsUITests SettingsTests
HealthTracker/Backup/OpenedFiles.swift BackupUITests DeveloperSettingsUITests RecipeSharingTests RestaurantMenuTests
HealthTracker/Backup/ BackupUITests DeveloperSettingsUITests
HealthTracker/Health/ $health
HealthTracker/Reminders/ ReminderTests
HealthTracker/Onboarding/ WelcomeTests
HealthTracker/Scanning/ $scan
HealthTracker/Photos/ $foods $scan $recipes
HealthTracker/RecipeImport/ RecipeImportTests RecipeTests
HealthTracker/RestaurantImport/ RestaurantMenuTests
HealthTracker/Sharing/ RecipeSharingTests $recipes
HealthTracker/Siri/ SiriTests $log $foods
HealthTracker/Resources/ smoke
EOF
}

# Prefixes --check doesn't expect to match a tracked file: they mirror the
# docs-only paths the workflow's `changes` job skips, which may not exist.
optional_prefixes=" .claude/ version.txt "

# Does path $1 match map prefix $2?
matches() {
  case "$2" in
    \**)
      # shellcheck disable=SC2254 # a glob on purpose
      case "$1" in $2) return 0 ;; esac
      ;;
    *) case "$1" in "$2"*) return 0 ;; esac ;;
  esac
  return 1
}

# Sets kind (classes, testfile, smoke, core or all), classes and rule for path
# $1. A testfile is a changed HealthTrackerUITests file: its class always runs.
resolve() {
  local path="$1" line prefix rest file class
  kind=core
  classes=""
  rule="$path isn't mapped, so it runs the core set"
  while IFS= read -r line; do
    prefix="${line%% *}"
    rest="${line#* }"
    matches "$path" "$prefix" || continue
    rule="$path matches $prefix"
    case "$rest" in
      all) kind=all ;;
      core) kind=core ;;
      smoke) kind=smoke ;;
      *) kind=classes classes="$rest" ;;
    esac
    return 0
  done <<< "$(gate_map)"
  case "$path" in
    HealthTrackerUITests/*.swift)
      file="$root/$path"
      if [ ! -f "$file" ]; then
        kind=smoke
        rule="$path is gone"
        return 0
      fi
      class=$(class_of "$file")
      if [ -n "$class" ]; then
        kind=testfile
        classes="$class"
        rule="$path declares $class"
      else
        rule="$path declares no test class, so it runs the core set"
      fi
      ;;
  esac
}

if [ "$job" = --check ]; then
  tracked=$(git -C "$root" ls-files --cached --others --exclude-standard)
  declared=" "
  for file in "$tests_dir"/*.swift; do
    [ -f "$file" ] || continue
    declared="$declared$(class_of "$file") "
  done
  status=0
  while IFS= read -r line; do
    prefix="${line%% *}"
    found=false
    case "$optional_prefixes" in
      *" $prefix "*) found=true ;;
    esac
    while IFS= read -r path && ! $found; do
      matches "$path" "$prefix" && found=true
    done <<< "$tracked"
    if ! $found; then
      echo "error: map entry '$prefix' matches no tracked path" >&2
      status=1
    fi
    for word in ${line#* }; do
      case "$word" in
        all|core|smoke) ;;
        *)
          case "$declared" in
            *" $word "*) ;;
            *)
              echo "error: map entry '$prefix' names $word, which no file in HealthTrackerUITests declares" >&2
              status=1
              ;;
          esac
          ;;
      esac
    done
  done <<< "$(gate_map)"
  # The quarantine list: every line is Class/test #N, and the class declares
  # the test (a func of that name in its file).
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    entry="${line%%[[:space:]]*}"
    issue="${line#"$entry"}"
    issue="${issue#"${issue%%[![:space:]]*}"}"
    issue="${issue%%[[:space:]]*}"
    case "$entry" in
      */*) ;;
      *)
        echo "error: ui-test-quarantine.txt line '$line' isn't Class/test #ISSUE" >&2
        status=1
        continue
        ;;
    esac
    case "$issue" in
      \#*[!0-9]*|\#|"")
        echo "error: ui-test-quarantine.txt line '$line' has no issue number (#N)" >&2
        status=1
        ;;
      \#*) ;;
      *)
        echo "error: ui-test-quarantine.txt line '$line' has no issue number (#N)" >&2
        status=1
        ;;
    esac
    found=false
    for file in "$tests_dir"/*.swift; do
      [ -f "$file" ] || continue
      [ "$(class_of "$file")" = "${entry%%/*}" ] || continue
      if grep -qE "func ${entry#*/}[[:space:]]*\(" "$file"; then
        found=true
      fi
    done
    if ! $found; then
      echo "error: ui-test-quarantine.txt lists $entry, which no HealthTrackerUITests file declares" >&2
      status=1
    fi
  done <<< "$(quarantine_lines)"
  # The duration table keeps its classes honest too: a renamed or removed
  # class would otherwise sit in it unnoticed.
  while read -r class _; do
    case "$class" in
      ""|"#"*) continue ;;
    esac
    case "$declared" in
      *" $class "*) ;;
      *)
        echo "error: ui-test-durations.txt lists $class, which no file in HealthTrackerUITests declares" >&2
        status=1
        ;;
    esac
  done < "$durations"
  # A declared class the table lacks costs unknown_seconds in the cap and the
  # shard split: only a warning, as the class still runs.
  for class in $declared; do
    if ! awk -v c="$class" '$1 == c { found = 1 } END { exit !found }' "$durations"; then
      echo "warning: ui-test-durations.txt doesn't list $class, so it counts as $unknown_seconds s" >&2
    fi
  done
  # Folders with no entry fall back to every gate test: safe, but slow.
  for folder in $(echo "$tracked" | sed -nE 's#^((HealthTracker|Packages)/[^/]+)/.*#\1#p' | sort -u); do
    covered=false
    while IFS= read -r line; do
      prefix="${line%% *}"
      case "$prefix" in
        "$folder/"*) covered=true ;;
        \**) ;;
        *) case "$folder/" in "$prefix"*) covered=true ;; esac ;;
      esac
    done <<< "$(gate_map)"
    $covered || echo "warning: $folder/ has no map entry, so a change there runs the core set" >&2
  done
  exit "$status"
fi

# Word-split the selection on spaces and newlines, without expanding a
# path that contains a glob character.
set -f
# shellcheck disable=SC2048,SC2086
set -- $*
set +f
all=false
gate_only=false
quarantine_all=false
selected=" "
named=" "
paths=""
for word in "$@"; do
  case "$word" in
    all) all=true ;;
    none) ;;
    gate-only) gate_only=true ;;
    quarantine-all) quarantine_all=true ;;
    HealthTrackerUITests/*.swift)
      paths="$paths$word "
      if [ -f "$root/$word" ]; then
        selected="$selected$(class_of "$root/$word") "
        named="$named$(class_of "$root/$word") "
      fi
      ;;
    # A class name: every UI test class's name ends in Tests. Any other
    # word (LICENSE, a Makefile, a path) is a changed file.
    *[!A-Za-z0-9_]*) paths="$paths$word " ;;
    *Tests)
      selected="$selected$word "
      named="$named$word "
      ;;
    *) paths="$paths$word " ;;
  esac
done

# gate-only: no evidence class (paths still pick the gate classes).
$gate_only && selected=" "

is_selected() {
  $all && return 0
  case "$selected" in
    *" $1 "*) return 0 ;;
  esac
  return 1
}

# --quarantined: the tests a non-blocking step runs (see the header).
if $quarantined; then
  [ "$job" = ipad ] && exit 0
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    entry="${line%%[[:space:]]*}"
    case "$entry" in */*) ;; *) continue ;; esac
    if $all || $quarantine_all; then
      echo "-only-testing:HealthTrackerUITests/$entry"
      continue
    fi
    case "$named" in
      *" ${entry%%/*} "*) echo "-only-testing:HealthTrackerUITests/$entry" ;;
    esac
  done <<< "$(quarantine_lines)"
  exit 0
fi

# The evidence tests the test file $1 declares, one per line.
evidence_tests() {
  sed -nE 's/^[[:space:]]*func (testEvidence[A-Za-z0-9_]*)[[:space:]]*\(.*$/\1/p' "$1"
}

# --evidence: the evidence tests alone (see the header).
if $evidence_only; then
  [ "$job" = ipad ] && exit 0
  listed=" $(quarantine_lines | awk '{ print $1 }' | tr '\n' ' ')"
  for file in "$tests_dir"/*.swift; do
    [ -f "$file" ] || continue
    class=$(class_of "$file")
    [ -n "$class" ] || continue
    is_selected "$class" || continue
    evidence_tests "$file" | while read -r test; do
      case "$listed" in
        *" $class/$test "*) ;;
        *) echo "-only-testing:HealthTrackerUITests/$class/$test" ;;
      esac
    done
  done
  exit 0
fi

# Skips for the evidence tests of every class that isn't selected for
# evidence. With a run set (narrow mode), only classes in it.
print_skips() {
  local file class
  for file in "$tests_dir"/*.swift; do
    [ -f "$file" ] || continue
    class=$(class_of "$file")
    [ -n "$class" ] || continue
    is_selected "$class" && continue
    case "$1" in
      *" $class "*) ;;
      " "*) continue ;;
    esac
    evidence_tests "$file" |
      while read -r test; do
        echo "-skip-testing:HealthTrackerUITests/$class/$test"
      done
  done
}

# Skips for the quarantined tests of the classes in $1 (every class when it
# is empty, as for print_skips), except the evidence tests print_skips has
# already skipped, so no test is skipped twice.
print_quarantine_skips() {
  local line entry class test
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    entry="${line%%[[:space:]]*}"
    case "$entry" in */*) ;; *) continue ;; esac
    class="${entry%%/*}"
    test="${entry#*/}"
    case "$1" in
      *" $class "*) ;;
      " "*) continue ;;
    esac
    case "$test" in
      testEvidence*) is_selected "$class" || continue ;;
    esac
    echo "-skip-testing:HealthTrackerUITests/$entry"
  done <<< "$(quarantine_lines)"
}

if [ "$job" = ipad ]; then
  # The iPad job feeds the required check too, so quarantined tests are
  # left out: an entry that is one is dropped, and a whole-class entry
  # gets a skip for each of its listed tests.
  quarantined=" $(quarantine_lines | awk '{ print $1 }' | tr '\n' ' ')"
  whole=" "
  for entry in $ipad_list; do
    is_selected "${entry%%/*}" || continue
    case "$quarantined" in
      *" $entry "*) continue ;;
    esac
    echo "-only-testing:HealthTrackerUITests/$entry"
    case "$entry" in
      */*) ;;
      *) whole="$whole$entry " ;;
    esac
  done
  [ "$whole" = " " ] || print_quarantine_skips "$whole"
  exit 0
fi

# Every gate test: the evidence skips only.
every_gate_test() {
  set +f
  echo "ui-test-selection: every gate test: $1" >&2
  $all || print_skips ""
  print_quarantine_skips ""
  exit 0
}

# fill_cap SECONDS: reads `CLASS EVIDENCE` lines (EVIDENCE is 1 when the class
# runs its evidence tests too) in order and prints `RUN CLASS` for each one
# whose table seconds fit what is left of SECONDS, else `DEFER CLASS`. A class
# the table lacks takes unknown_seconds. A class that doesn't fit doesn't stop
# the fill: later, smaller ones can still run.
fill_cap() {
  awk -v table="$durations" -v unknown="$unknown_seconds" -v left="$1" '
    BEGIN {
      while ((getline line < table) > 0) {
        if (line ~ /^[ \t]*(#|$)/) continue
        split(line, f, " ")
        gate[f[1]] = f[2] + 0
        evidence[f[1]] = f[3] + 0
        known[f[1]] = 1
      }
    }
    {
      if ($1 in known) cost = gate[$1] + ($2 ? evidence[$1] : 0)
      else cost = unknown
      if (cost <= left) { left -= cost; print "RUN", $1 }
      else print "DEFER", $1
    }'
}

# Seconds the table gives class $1 (its evidence tests too when $2 is 1).
class_seconds() {
  awk -v table="$durations" -v unknown="$unknown_seconds" -v c="$1" -v ev="$2" '
    BEGIN {
      cost = unknown
      while ((getline line < table) > 0) {
        if (line ~ /^[ \t]*(#|$)/) continue
        split(line, f, " ")
        if (f[1] == c) cost = (f[2] + 0) + (ev ? (f[3] + 0) : 0)
      }
      print cost
    }' < /dev/null
}

# Sets run_mode to full (every gate test) or narrow. A full run's `rule` says
# why (the first path that forces it); a narrow run's `run` lists its classes,
# SmokeTests first, `details` the rule of each path and `deferred` the mapped
# classes the cap left out, in the order they were tried.
run_mode=full
rule=""
run=" "
details=""
deferred=""
compute_run() {
  local path need_core=false always candidates="" class budget used evidence fitted lines
  if $all; then
    rule="all selected"
    return 0
  fi
  if [ -z "$paths" ]; then
    rule="no changed path to narrow by"
    return 0
  fi
  # Each path's class list, in order, or the first path that forces every
  # gate test.
  always=" SmokeTests $selected"
  set -f
  for path in $paths; do
    resolve "$path"
    case "$kind" in
      all)
        set +f
        return 0
        ;;
      core) need_core=true ;;
      testfile) always="$always$classes " ;;
      classes) candidates="$candidates$classes " ;;
    esac
    details="$details  $rule${classes:+ -> $classes}
"
  done
  set +f
  $need_core && always="$always$core_classes "
  # What always runs, once each, and what that costs: the unit tests, then
  # each class with its evidence tests when it is selected for evidence.
  # shellcheck disable=SC2086 # split on purpose
  always=$(printf '%s\n' $always | LC_ALL=C sort -u)
  used=$unit_seconds
  for class in $always; do
    if is_selected "$class"; then evidence=1; else evidence=0; fi
    used=$((used + $(class_seconds "$class" "$evidence")))
  done
  # The mapped classes, first occurrence only and not already run, in order.
  budget=$((cap_seconds - used))
  [ "$budget" -ge 0 ] || budget=0
  # shellcheck disable=SC2086 # split on purpose
  candidates=$(printf '%s\n' $candidates | awk -v always=" $(printf '%s ' $always)" '
    $1 == "" || seen[$1]++ { next }
    index(always, " " $1 " ") { next }
    { print }')
  fitted=""
  lines=""
  for class in $candidates; do
    if is_selected "$class"; then evidence=1; else evidence=0; fi
    lines="$lines$class $evidence
"
  done
  while read -r verdict class; do
    case "$verdict" in
      RUN) fitted="$fitted$class " ;;
      DEFER) deferred="$deferred$class " ;;
    esac
  done <<< "$(printf '%s' "$lines" | fill_cap "$budget")"
  # shellcheck disable=SC2086 # split on purpose
  run=" SmokeTests $(printf '%s\n' $always $fitted | { grep -vx SmokeTests || true; } | LC_ALL=C sort -u | tr '\n' ' ')"
  run_mode=narrow
}

# Every UI test class the HealthTrackerUITests files declare, one per line.
declared_classes() {
  local file class
  for file in "$tests_dir"/*.swift; do
    [ -f "$file" ] || continue
    class=$(class_of "$file")
    if [ -n "$class" ]; then
      echo "$class"
    fi
  done | sort -u
}

# The UI test classes the run includes, one per line: every class for a full
# run, the narrow run's classes otherwise.
run_classes() {
  if [ "$run_mode" = narrow ]; then
    # shellcheck disable=SC2086 # split on purpose
    printf '%s\n' $run
  else
    declared_classes
  fi
}

# shard_plan N: the run split over N shards, as lines of `SHARD NAME SECONDS`
# for the unit tests (HealthTrackerTests) and every class the run includes.
# A class takes its gate seconds from the table, plus its evidence seconds
# when it is selected for evidence. Classes with a time go longest first onto
# the lightest shard (ties to the lowest shard number). The ones without a
# time are dealt out round-robin by name, starting with the lightest shard.
# Nothing is dropped or repeated: every class becomes one line of output.
shard_plan() {
  local class evidence
  {
    for class in $(run_classes); do
      if is_selected "$class"; then evidence=1; else evidence=0; fi
      echo "$class $evidence"
    done | awk -v table="$durations" -v unknown="$unknown_seconds" '
      BEGIN {
        while ((getline line < table) > 0) {
          if (line ~ /^[ \t]*(#|$)/) continue
          split(line, f, " ")
          gate[f[1]] = f[2] + 0
          evidence[f[1]] = f[3] + 0
          known[f[1]] = 1
        }
      }
      {
        if ($1 in known) print "K", gate[$1] + ($2 ? evidence[$1] : 0), $1
        else print "U", unknown, $1
      }'
    echo "K $unit_seconds HealthTrackerTests"
  } | LC_ALL=C sort -k1,1 -k2,2nr -k3,3 | awk -v shards="$1" '
    function lightest(   s, best) {
      best = 1
      for (s = 2; s <= shards; s++) if (load[s] < load[best]) best = s
      return best
    }
    BEGIN { for (s = 1; s <= shards; s++) load[s] = 0 }
    $1 == "K" { s = lightest(); load[s] += $2; print s, $3, $2; next }
    {
      if (!dealt) { turn = lightest(); dealt = 1 }
      load[turn] += $2
      print turn, $3, $2
      turn = turn % shards + 1
    }'
}

compute_run

if [ "$job" = --shard-count ]; then
  total=$(shard_plan 2 | awk '{ sum += $3 } END { print sum + 0 }')
  # Only a run of every gate test is split; a narrow run is one job, however
  # long its always-run classes make it.
  if [ "$run_mode" = full ] && [ "$total" -ge "$shard_threshold" ]; then
    count=2
  else
    count=1
  fi
  echo "ui-test-selection: about $total s of tests ($run_mode run, split from $shard_threshold s only when full): $count iPhone shard(s)" >&2
  echo "$count"
  exit 0
fi

if [ -n "$shard" ]; then
  mine=$(shard_plan "${shard#*/}" | awk -v k="${shard%/*}" '$1 == k { print $2 }' | LC_ALL=C sort)
  # shellcheck disable=SC2086 # split on purpose
  names=" $(printf '%s ' $mine)"
  echo "ui-test-selection: shard $shard:$names" >&2
  for name in $mine; do
    if [ "$name" = HealthTrackerTests ]; then
      echo "-only-testing:HealthTrackerTests"
    fi
  done
  for name in $mine; do
    if [ "$name" != HealthTrackerTests ]; then
      echo "-only-testing:HealthTrackerUITests/$name"
    fi
  done
  print_skips "$names"
  print_quarantine_skips "$names"
  exit 0
fi

[ "$run_mode" = narrow ] || every_gate_test "$rule"
echo "ui-test-selection: narrow:$run" >&2
printf '%s' "$details" >&2
if [ -n "$deferred" ]; then
  echo "ui-test-selection: deferred (over the $cap_seconds s cap): ${deferred% }" >&2
fi

echo "-only-testing:HealthTrackerTests"
for class in $run; do
  echo "-only-testing:HealthTrackerUITests/$class"
done
print_skips "$run"
print_quarantine_skips "$run"
