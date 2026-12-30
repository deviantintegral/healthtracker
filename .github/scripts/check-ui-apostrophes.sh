#!/bin/bash
# Fails when text people read or hear uses a straight apostrophe (') where
# docs/ui-text.md rule 15 wants a curly one (’).
#
# Swift has no character literals, so a straight apostrophe outside a
# comment is inside a string. The check reports every one in:
#
#   - Swift sources of the apps (HealthTracker*/) and of the packages
#     (Packages/*/Sources/), except the developer tools
#     ReferenceFoodsGenerator and ReferenceFoodSources;
#   - the apps' Info.plist files;
#   - project.yml's INFOPLIST_KEY_ lines (not its comments).
#
# Comment lines and whatever follows a `//` outside a string are ignored.
# Text that isn't shown to people and must match other text exactly (model
# prompts, spoken-name data, patterns) stays straight: list it in
# ui-apostrophe-allowlist.txt beside this script, one entry a line:
#
#   path<TAB>fixed text the line contains<TAB># reason
#
# Prints `path:line: text` for each offending line and exits 1, or prints
# "No straight apostrophes in UI text." and exits 0. Run from anywhere; CI's
# Linux job runs it. bash 3.2 compatible.
#
#   bash .github/scripts/check-ui-apostrophes.sh [ROOT]

set -eu
set -o pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
root="${1:-$(cd "$script_dir/../.." && pwd)}"
allowlist="${UI_APOSTROPHE_ALLOWLIST:-$script_dir/ui-apostrophe-allowlist.txt}"
cd "$root"

# The files to scan, NUL-separated.
files() {
  local dir
  for dir in HealthTracker HealthTrackerWidgets HealthTrackerWidgetsShared HealthTrackerWatch HealthTrackerWatchWidgets HealthTrackerWatchShared; do
    [ -d "$dir" ] && find "$dir" -name '*.swift' -print0
  done
  find Packages -path '*/Sources/*' -name '*.swift' \
    -not -path '*/.build/*' \
    -not -path 'Packages/HealthCore/Sources/ReferenceFoodsGenerator/*' \
    -not -path 'Packages/HealthCore/Sources/ReferenceFoodSources/*' -print0
  local file
  for file in HealthTracker/Info.plist HealthTrackerWidgets/Info.plist HealthTrackerWatch/Info.plist HealthTrackerWatchWidgets/Info.plist project.yml; do
    [ -f "$file" ] && printf '%s\0' "$file"
  done
  return 0
}

# Sorted, so the report is in the same order everywhere.
# shellcheck disable=SC2016
report=$(files | sort -z | xargs -0 awk -v allowlist="$allowlist" '
  BEGIN {
    FS = "\t"
    while ((getline entry < allowlist) > 0) {
      if (entry ~ /^[ \t]*(#|$)/) continue
      split(entry, fields, "\t")
      count++
      allowedPath[count] = fields[1]
      allowedText[count] = fields[2]
    }
    close(allowlist)
  }

  # The line without its comment: empty for a comment line, and cut at the
  # first ` //` that has an even number of double quotes before it (so it
  # is outside a string).
  function swiftCode(line,    rest, offset, at, before, quotes) {
    if (line ~ /^[ \t]*\/\//) return ""
    rest = line
    offset = 0
    while ((at = index(rest, " //")) > 0) {
      before = substr(line, 1, offset + at - 1)
      quotes = gsub(/"/, "\"", before)
      if (quotes % 2 == 0) return before
      offset += at + 2
      rest = substr(line, offset + 1)
    }
    return line
  }

  function allowed(path, line,    i) {
    for (i = 1; i <= count; i++) {
      if (allowedPath[i] == path && index(line, allowedText[i]) > 0) return 1
    }
    return 0
  }

  {
    code = $0
    if (FILENAME ~ /\.swift$/) code = swiftCode($0)
    else if (FILENAME == "project.yml" && ($0 !~ /INFOPLIST_KEY_/ || $0 ~ /^[ \t]*#/)) next
    if (index(code, "\047") == 0) next
    if (allowed(FILENAME, $0)) next
    print FILENAME ":" FNR ": " $0
  }
')

if [ -n "$report" ]; then
  printf '%s\n' "$report"
  echo "Straight apostrophes in UI text: use ’ (docs/ui-text.md rule 15), or list text that must stay straight in .github/scripts/ui-apostrophe-allowlist.txt." >&2
  exit 1
fi
echo "No straight apostrophes in UI text."
