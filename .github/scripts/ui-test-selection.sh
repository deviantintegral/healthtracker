#!/bin/bash
# Prints the xcodebuild test selection arguments for one UI test job, one
# per line. CI and scripts/mac-vm/guest-run.sh both use it, so a job picks
# the same tests everywhere.
#
# Usage: ui-test-selection.sh JOB [SELECTION...]
#        ui-test-selection.sh --shard K/N ios [SELECTION...]
#        ui-test-selection.sh --shard-count [SELECTION...]
#        ui-test-selection.sh --check
#
#   JOB        macos, ios or ipad
#   SELECTION  all, none, gate-only, UI test class names (for example SiriTests), or
#              paths from the checkout's root (the files a PR changes,
#              including deleted ones, and both names of a renamed one),
#              as separate arguments or separated by spaces or newlines.
#              A word is a class name when it is a plain name ending in
#              Tests; any other word but all and none is a path. No
#              selection means none. `gate-only` (a push to main) selects
#              no class for evidence, so a changed test file runs only its
#              gate tests, and the ipad job gets nothing.
#
# A UI test whose name starts with `testEvidence` is an evidence test: it
# only takes screenshots of an appearance or a state (README "CI").
# HealthTrackerUITests/<File>.swift selects the class the file declares for
# evidence (nothing if the file is gone), as it always has.
#
#   macos, ios  With no path, with `all`, or when any path forces the
#               fallback: every gate test, plus the evidence tests of the
#               selected classes (a -skip-testing: for each evidence test
#               in a class that isn't selected; nothing for all).
#               With paths that all resolve through the map (below), a
#               narrow run: -only-testing: for the unit tests
#               (HealthTrackerTests), SmokeTests and the mapped gate
#               classes, then a -skip-testing: for each evidence test of
#               those classes that isn't selected for evidence.
#   ipad        The iPad list's entries for the evidence-selected classes,
#               as -only-testing: arguments. Prints nothing when no entry
#               is selected, which means the job has nothing to run.
#               Paths never change it beyond the class files they name.
#
# The map (`gate_map` below, the only copy) takes each path to its first
# matching line: `PREFIX Class...` (those gate classes), `PREFIX smoke` (no
# UI test beyond SmokeTests) or `PREFIX all` (every gate test). A prefix
# ending in `/` is a folder; otherwise the path starts with it; `*.ext`
# matches by suffix. File entries come before their folder. A changed
# HealthTrackerUITests file that declares a class maps to that class, any
# other one (and UITestSupport.swift) to all, and a path no line matches
# to all, so a gap costs time, never coverage.
#
# Shards (README "UI test shards"): the iPhone job's classes are split
# between runners.
#
#   --shard K/N ios   The same tests as `ios`, as -only-testing: arguments for
#                     shard K of N: the classes `ios` would run (every class
#                     in a full run), split by estimated duration. The unit
#                     tests go in one shard, and every class in exactly one.
#   --shard-count     1 or 2: how many iPhone shards the selection needs. The
#                     estimate is the duration table's seconds for the
#                     classes the run includes, and the run is split when it
#                     reaches `shard_threshold` seconds (below that, the
#                     extra runner's build, boot and settle time cost more
#                     than they save).
#
# The table is ui-test-durations.txt next to this script (made by
# ui-test-durations.sh from a full run's log). A class it doesn't list takes
# `unknown_seconds` and is dealt out round-robin by name, starting with the
# lighter shard, so a new class is always run and never throws a shard off by
# much. --check fails on a table line naming a class that no longer exists.
#
# stderr says which rule chose the selection; stdout is only the arguments.
#
# --check keeps the map honest: it fails when an entry's prefix matches no
# tracked path or names a class no HealthTrackerUITests file declares, and
# warns about folders under HealthTracker/ and Packages/ with no entry.
#
# The script reads source text and doesn't evaluate #if, so a skip can name
# a test the platform doesn't compile; xcodebuild ignores it. A class with
# no file selects nothing. macOS has bash 3.2, so no bash 4 features.

# No `set -u`: bash 3.2 treats an empty "$@" as unbound.
set -eo pipefail

usage() {
  sed -n '6,8p' "$0" >&2
  exit 2
}

[ $# -ge 1 ] || usage
shard=""
if [ "$1" = --shard ]; then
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

root="$(cd "$(dirname "$0")/../.." && pwd)"
tests_dir="$root/HealthTrackerUITests"

# Sharding (see the header). Seconds: a run is split when its estimate
# reaches the threshold; the unit tests and a class the table doesn't list
# count as the last two. The unit tests ran in about a second on iPhone.
durations="$(cd "$(dirname "$0")" && pwd)/ui-test-durations.txt"
shard_threshold=900
unit_seconds=10
unknown_seconds=60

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
MealRecipeTests
RecipeSharingTests/testEvidenceSharingFlow
SiriTests
ReferenceFoodsTests
EmptyMealsTests
InspectorTests
FoodsWeightInspectorTests
ReminderTests
TodayTests/testSummaryStates
TodayTests/testSetGoalFromTheGoalRow
TodayTests/testEvidenceNoGoalScreenshots
TodayInspectorTests
WelcomeTests/testEvidenceWelcomeAndTips
"

# Classes that reach a feature, found by reading the UI tests: the
# sections each visits and the launch arguments (seeds, stubs) it uses.
# A folder lists the classes that exercise it from anywhere, not only the
# ones named after it; over-selecting is safe, under-selecting isn't.
# Today is every class's landing screen, with seeds SmokeTests doesn't
# use, so it runs everything. Code that runs on every save in every test
# (Siri's Spotlight indexing, the iPhone's watch link) maps to the classes
# that save foods and entries.
scan="ScanFlowTests BarcodeTests AddFoodTests DuplicateFoodTests RecipeImportTests RecipeTests MealRecipeTests"
health="HealthUITests BackupUITests DeveloperSettingsUITests"
log="AddFoodTests MealRecipeTests BarcodeTests DeveloperSettingsUITests DuplicateFoodTests EmptyMealsTests InspectorTests LogDragTests LoggingFlowTests QuickLoggingTests RecipeTests ReferenceFoodsTests ReminderTests ScanFlowTests TodayTests"
foods="AddFoodTests MealRecipeTests BarcodeTests DeveloperSettingsUITests DuplicateFoodTests FoodsWeightInspectorTests LoggingFlowTests QuickLoggingTests RecipeImportTests RecipeTests ReferenceFoodsTests ScanFlowTests SiriTests"
recipes="RecipeTests MealRecipeTests RecipeImportTests FoodsWeightInspectorTests"

# Changed path to gate classes (see the header). First match wins.
gate_map() {
  cat <<EOF
*.md smoke
.ai/ smoke
.claude/ smoke
scripts/mac-vm/ smoke
scripts/ui-strings.py smoke
LICENSE smoke
renovate.json smoke
release-please-config.json smoke
.release-please-manifest.json smoke
version.txt smoke
docs/ smoke
LabelScanningEvaluation/ smoke
.github/workflows/ all
.github/actions/ all
.github/scripts/ all
project.yml all
Config/ all
HealthTrackerUITests/UITestSupport.swift all
HealthTrackerTests/ smoke
HealthTrackerWatch/ smoke
HealthTrackerWatchWidgets/ smoke
HealthTrackerWatchShared/ smoke
HealthTracker/Watch/ $log $foods
Packages/HealthCore/ smoke
Packages/HealthStore/ all
Packages/LabelScanning/ $scan
Packages/HealthIntents/Tests/ SiriTests
Packages/HealthIntents/ SiriTests $log $foods
Packages/HealthSync/ $health
HealthTracker/App/UITestSeed+Trends.swift TrendsTests FoodsWeightInspectorTests
HealthTracker/App/UITestSeed+Barcodes.swift BarcodeTests
HealthTracker/App/UITestSeed+WeightGoal.swift WeightGoalTests
HealthTracker/App/SampleDishPhoto.swift $recipes
HealthTracker/App/ all
HealthTracker/Shared/ all
HealthTracker/Sections/ all
HealthTracker/Inspector/ all
HealthTracker/Settings/ all
HealthTracker/Log/ $log
HealthTracker/Foods/ $foods
HealthTracker/Today/ all
HealthTracker/Weight/ FoodsWeightInspectorTests HealthUITests LoggingFlowTests ScrollingTests
HealthTracker/Trends/ TrendsTests DeveloperSettingsUITests SettingsTests
HealthTracker/Backup/ BackupUITests DeveloperSettingsUITests
HealthTracker/Health/ $health
HealthTracker/Reminders/ ReminderTests
HealthTracker/Onboarding/ WelcomeTests
HealthTracker/Scanning/ $scan
HealthTracker/Photos/ $foods $scan $recipes
HealthTracker/RecipeImport/ RecipeImportTests RecipeTests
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

# Sets kind (classes, smoke or all), classes and rule for path $1.
resolve() {
  local path="$1" line prefix rest file class
  kind=all
  classes=""
  rule="$path isn't mapped to a subset"
  while IFS= read -r line; do
    prefix="${line%% *}"
    rest="${line#* }"
    matches "$path" "$prefix" || continue
    rule="$path matches $prefix"
    case "$rest" in
      all) kind=all ;;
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
        kind=classes
        classes="$class"
        rule="$path declares $class"
      else
        rule="$path declares no test class"
      fi
      ;;
  esac
}

if [ "$job" = --check ]; then
  tracked=$(git -C "$root" ls-files)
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
        all|smoke) ;;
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
    $covered || echo "warning: $folder/ has no map entry, so a change there runs every gate test" >&2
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
selected=" "
paths=""
for word in "$@"; do
  case "$word" in
    all) all=true ;;
    none) ;;
    gate-only) gate_only=true ;;
    HealthTrackerUITests/*.swift)
      paths="$paths$word "
      if [ -f "$root/$word" ]; then
        selected="$selected$(class_of "$root/$word") "
      fi
      ;;
    # A class name: every UI test class's name ends in Tests. Any other
    # word (LICENSE, a Makefile, a path) is a changed file.
    *[!A-Za-z0-9_]*) paths="$paths$word " ;;
    *Tests) selected="$selected$word " ;;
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

if [ "$job" = ipad ]; then
  for entry in $ipad_list; do
    if is_selected "${entry%%/*}"; then
      echo "-only-testing:HealthTrackerUITests/$entry"
    fi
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
    sed -nE 's/^[[:space:]]*func (testEvidence[A-Za-z0-9_]*)[[:space:]]*\(.*$/\1/p' "$file" |
      while read -r test; do
        echo "-skip-testing:HealthTrackerUITests/$class/$test"
      done
  done
}

# Every gate test: the evidence skips only.
every_gate_test() {
  set +f
  echo "ui-test-selection: every gate test: $1" >&2
  $all || print_skips ""
  exit 0
}

# Sets run_mode to full (every gate test) or narrow. A full run's `rule` says
# why (the first path that forces it); a narrow run's `run` lists its classes,
# SmokeTests first, and `details` the rule of each path.
run_mode=full
rule=""
run=" "
details=""
compute_run() {
  local path
  if $all; then
    rule="all selected"
    return 0
  fi
  if [ -z "$paths" ]; then
    rule="no changed path to narrow by"
    return 0
  fi
  # The classes of every path, or the first path that forces the fallback.
  set -f
  for path in $paths; do
    resolve "$path"
    if [ "$kind" = all ]; then
      set +f
      return 0
    fi
    details="$details  $rule${classes:+ -> $classes}
"
    run="$run$classes "
  done
  set +f
  # Class names given as words run too.
  run="$run$selected"
  # shellcheck disable=SC2086 # split on purpose
  run=" SmokeTests $(printf '%s\n' $run | grep -vx SmokeTests | sort -u | tr '\n' ' ')"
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
  if [ "$total" -ge "$shard_threshold" ]; then
    count=2
  else
    count=1
  fi
  echo "ui-test-selection: about $total s of tests (split from $shard_threshold s): $count iPhone shard(s)" >&2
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
  exit 0
fi

[ "$run_mode" = narrow ] || every_gate_test "$rule"
echo "ui-test-selection: narrow:$run" >&2
printf '%s' "$details" >&2

echo "-only-testing:HealthTrackerTests"
for class in $run; do
  echo "-only-testing:HealthTrackerUITests/$class"
done
print_skips "$run"
