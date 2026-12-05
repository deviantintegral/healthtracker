#!/bin/bash
# Fails when an Xcode build reported any warning.
#
# Usage: check-build-warnings.sh RESULT_BUNDLE LABEL
#
# Reads the build's issues from RESULT_BUNDLE (an .xcresult written by
# xcodebuild -resultBundlePath), the same list Xcode's Issue navigator shows.
# Prints each warning as a GitHub annotation on its file and line, then the
# count, and exits 1 if there is any. LABEL names the build in the messages
# (for example "macOS" or "iPhone").
#
# Runtime log lines ("CoreData: warning: ...") and tool log lines that Xcode
# doesn't count aren't in the bundle's build results, so they don't fail it.

set -euo pipefail

bundle="$1"
label="$2"

json=$(xcrun xcresulttool get build-results --path "$bundle")

# Fail loudly rather than pass if xcresulttool's output changes shape.
count=$(jq -r '.warningCount // empty' <<< "$json")
if ! [[ "$count" =~ ^[0-9]+$ ]]; then
  echo "::error::$label: couldn't read warningCount from $bundle; has xcresulttool's output changed?"
  exit 1
fi

# sourceURL looks like
# file:///path/File.swift#EndingColumnNumber=…&StartingLineNumber=24&…
# with zero-based line numbers. Paths are made relative to the checkout so
# the annotation lands on the PR's Files tab.
root="${GITHUB_WORKSPACE:-$PWD}/"
jq -r --arg root "$root" '
  def esc: gsub("%"; "%25") | gsub("\r"; "%0D") | gsub("\n"; "%0A");
  def prop: gsub("%"; "%25") | gsub("\r"; "%0D") | gsub("\n"; "%0A") | gsub(":"; "%3A") | gsub(","; "%2C");
  .warnings[]?
  | (.sourceURL // "") as $url
  | ($url | sub("^file://"; "") | sub("#.*$"; "") | ltrimstr($root)) as $file
  | ($url | capture("StartingLineNumber=(?<n>[0-9]+)").n? // null) as $line
  | (if $line then $line | tonumber + 1 else null end) as $n
  | (if $file == "" then "" else " file=\($file | prop)" + (if $n then ",line=\($n)" else "" end) end) as $where
  | (if $file == "" then "" else $file + (if $n then ":\($n)" else "" end) + ": " end) as $prefix
  | "::warning\($where)::\($prefix)\(.message | esc)"
' <<< "$json"

if [ "$count" -ne 0 ]; then
  echo "::error::$label build has $count warning(s). CI fails on any build warning; fix each one listed above (file and line are in each warning)."
  exit 1
fi
echo "$label build: no warnings."
