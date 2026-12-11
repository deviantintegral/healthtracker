#!/usr/bin/env bash
# Plan 66 measurement script: the bar's arithmetic, so no figure is computed by hand.
#
# One run:   measure.sh BASELINE
# Two runs:  measure.sh BASELINE AFTER     (adds tests retired and the saving)
#
# Each argument is a GitHub Actions run ID (the job logs are downloaded with
# `gh` into a scratch directory) or a directory of already downloaded logs
# whose file names contain "iphone" (one or more shards) or "macos".
# Logs are only read as data, never run.
#
# Per platform it prints, for the pool classes (RecipeImportTests, RecipeTests,
# MealRecipeTests): each gate test's seconds (the longest attempt if a test was
# retried), the pool total, and the whole gate's total. Evidence tests
# (testEvidence...) and tests on .github/scripts/ui-test-quarantine.txt are left
# out of both totals and listed separately. iPhone sums every shard.
#
# Environment: REPO (default deviantintegral/healthtracker), QUARANTINE (path to
# the quarantine list; default: the repository's current file), MEASURE_CACHE
# (where downloaded logs go; default: a new directory under /tmp).
set -euo pipefail

REPO="${REPO:-deviantintegral/healthtracker}"
POOL_CLASSES="RecipeImportTests RecipeTests MealRecipeTests"
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
QUARANTINE="${QUARANTINE:-$here/../../../../.github/scripts/ui-test-quarantine.txt}"

if [ $# -lt 1 ] || [ $# -gt 2 ]; then
  sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'
  exit 2
fi

cache="${MEASURE_CACHE:-$(mktemp -d /tmp/plan66-measure.XXXXXX)}"

# Resolve an argument to a log directory (downloading when it is a run ID).
resolve() {
  local arg="$1"
  if [ -d "$arg" ]; then
    (cd "$arg" && pwd)
    return
  fi
  case "$arg" in
    ''|*[!0-9]*) echo "not a run ID or directory: $arg" >&2; exit 2 ;;
  esac
  local dir="$cache/$arg"
  if [ ! -d "$dir" ]; then
    mkdir -p "$dir"
    gh run view "$arg" -R "$REPO" --json jobs \
      --jq '.jobs[] | select(.name | test("^iOS Simulator \\(iPhone|^macOS$")) | [.databaseId, .name] | @tsv' |
      while IFS=$'\t' read -r id name; do
        case "$name" in
          macOS) file="macos.log" ;;
          *) file="iphone-$(printf '%s' "$name" | tr -c 'A-Za-z0-9' '_').log" ;;
        esac
        gh api --allow-escape-sequences "repos/$REPO/actions/jobs/$id/logs" > "$dir/$file"
      done
    gh run view "$arg" -R "$REPO" --json headSha,createdAt,displayTitle \
      --jq '"\(.headSha[0:7]) \(.createdAt) \(.displayTitle)"' > "$dir/run.txt" || true
  fi
  echo "$dir"
}

# quarantined tests as Class/test, one per line
quarantined() {
  [ -f "$QUARANTINE" ] || return 0
  grep -vE '^(#|[[:space:]]*$)' "$QUARANTINE" | awk '{print $1}'
}

# extract DIR PLATFORM -> "Class/test<TAB>seconds" (longest attempt), sorted
extract() {
  local dir="$1" platform="$2"
  find "$dir" -maxdepth 1 -type f -name "*$platform*.log" -print0 | sort -z | xargs -0 cat |
    sed -nE "s/.*Test Case '-\[[A-Za-z0-9_]+\.([A-Za-z0-9_]+) ([A-Za-z0-9_]+)\]' (passed|failed) \(([0-9.]+) seconds\).*/\1\/\2\t\4/p" |
    awk -F'\t' '{ if (!($1 in m) || $2 + 0 > m[$1] + 0) m[$1] = $2 } END { for (k in m) printf "%s\t%s\n", k, m[k] }' |
    sort
}

# report DIR PLATFORM: writes the table to stdout and a machine summary to $SUMMARY
report() {
  local dir="$1" platform="$2" label="$3" tests q
  tests="$(extract "$dir" "$platform")"
  if [ -z "$tests" ]; then
    echo "  (no test timings found for $label)"
    printf '%s\t0\t0\t0\n' "$platform" >> "$SUMMARY"
    return
  fi
  q="$(quarantined)"
  printf '%s\n' "$tests" | awk -F'\t' -v pool="$POOL_CLASSES" -v quar="$q" -v out="$SUMMARY" -v platform="$platform" '
    BEGIN {
      n = split(pool, p, " "); for (i = 1; i <= n; i++) isPool[p[i]] = 1
      n = split(quar, qq, "\n"); for (i = 1; i <= n; i++) if (qq[i] != "") isQ[qq[i]] = 1
    }
    {
      split($1, a, "/"); class = a[1]; test = a[2]; s = $2 + 0
      if (test ~ /^testEvidence/) { ev[++ne] = $1; evs[ne] = s; evTotal += s; next }
      if ($1 in isQ) { qu[++nq] = $1; qus[nq] = s; if (class in isPool) qPool[nq] = 1; next }
      gate += s; gateN++
      if (class in isPool) { pl[++np] = $1; pls[np] = s; pool_s += s; poolN++ }
    }
    END {
      printf "  Pool tests (gate, not quarantined):\n"
      for (i = 1; i <= np; i++) printf "    %-95s %8.1f s\n", pl[i], pls[i]
      printf "  Pool total:  %.1f s over %d tests\n", pool_s, poolN
      printf "  Pool 25%%:    %.1f s\n", pool_s * 0.25
      printf "  Gate total:  %.1f s over %d tests (pool is %.1f%% of it)\n", gate, gateN, (gate > 0 ? 100 * pool_s / gate : 0)
      printf "  Quarantined tests in the log (in neither total):\n"
      if (nq == 0) printf "    none\n"
      for (i = 1; i <= nq; i++) printf "    %-95s %8.1f s%s\n", qu[i], qus[i], (i in qPool ? "  [pool class]" : "")
      printf "  Evidence tests in the log (in neither total): %d, %.1f s\n", ne, evTotal
      for (i = 1; i <= ne; i++) printf "    %-95s %8.1f s\n", ev[i], evs[i]
      printf "%s\t%.3f\t%.3f\t%.3f\n", platform, pool_s, gate, 0 >> out
    }'
  # per-platform pool test list for the two-run comparison
  printf '%s\n' "$tests" | awk -F'\t' -v pool="$POOL_CLASSES" -v quar="$q" -v platform="$platform" '
    BEGIN {
      n = split(pool, p, " "); for (i = 1; i <= n; i++) isPool[p[i]] = 1
      n = split(quar, qq, "\n"); for (i = 1; i <= n; i++) if (qq[i] != "") isQ[qq[i]] = 1
    }
    { split($1, a, "/"); if ((a[1] in isPool) && a[2] !~ /^testEvidence/ && !($1 in isQ)) print $1 "\t" $2 }' \
    > "$TESTLIST.$platform.$LABEL"
}

TESTLIST="$cache/poollist"
SUMMARY=""

run_one() {
  local arg="$1" dir
  LABEL="$2"
  dir="$(resolve "$arg")"
  SUMMARY="$cache/summary.$LABEL"
  : > "$SUMMARY"
  echo "== $LABEL: $arg"
  [ -f "$dir/run.txt" ] && echo "   run: $(cat "$dir/run.txt")"
  echo " iPhone (all shards):"
  report "$dir" iphone iPhone
  echo " macOS:"
  report "$dir" macos macOS
  echo
}

run_one "$1" before
if [ $# -eq 2 ]; then
  run_one "$2" after
  echo "== Comparison (the bar: at least 2 tests retired and at least 25% of pool seconds saved, per platform)"
  for platform in iphone macos; do
    b="$TESTLIST.$platform.before"; a="$TESTLIST.$platform.after"
    [ -f "$b" ] && [ -f "$a" ] || continue
    retired="$(cut -f1 "$b" | sort | comm -23 - <(cut -f1 "$a" | sort))"
    added="$(cut -f1 "$a" | sort | comm -13 <(cut -f1 "$b" | sort) -)"
    nr="$(printf '%s' "$retired" | grep -c . || true)"
    na="$(printf '%s' "$added" | grep -c . || true)"
    retired_s="$(awk -F'\t' 'NR==FNR { if ($0 != "") r[$0] = 1; next } ($1 in r) { s += $2 } END { printf "%.1f", s + 0 }' <(printf '%s\n' "$retired") "$b")"
    pb="$(awk -F'\t' -v p="$platform" '$1 == p { print $2 }' "$cache/summary.before")"
    pa="$(awk -F'\t' -v p="$platform" '$1 == p { print $2 }' "$cache/summary.after")"
    awk -v p="$platform" -v nr="$nr" -v na="$na" -v rs="$retired_s" -v pb="$pb" -v pa="$pa" 'BEGIN {
      net = nr - na
      saved = pb - pa
      pct = (pb > 0 ? 100 * saved / pb : 0)
      pctRetired = (pb > 0 ? 100 * rs / pb : 0)
      printf " %s\n", p
      printf "   tests retired: %d, added to the pool classes: %d, net: %d  (bar: >= 2)  %s\n", nr, na, net, (net >= 2 ? "PASS" : "MISS")
      printf "   pool seconds before: %.1f, after: %.1f, saved: %.1f = %.1f%%  (bar: >= 25%%)  %s\n", pb, pa, saved, pct, (pct >= 25 ? "PASS" : "MISS")
      printf "   baseline seconds of the retired tests alone: %.1f = %.1f%% of the baseline pool (use the smaller %% if another plan changed the test files or UITestSupport.swift)\n", rs, pctRetired
    }'
    if [ -n "$retired" ]; then printf '   retired:\n'; printf '%s\n' "$retired" | sed 's/^/     /'; fi
    if [ -n "$added" ]; then printf '   added:\n'; printf '%s\n' "$added" | sed 's/^/     /'; fi
  done
fi
