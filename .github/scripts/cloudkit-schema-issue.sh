#!/bin/bash
# Opens, updates or closes the one issue that says CloudKit's Production
# schema is behind the committed schema file.
#
# Usage: cloudkit-schema-issue.sh STATUS REPORT
#
#   STATUS  the exit status of `CloudKitSchemaTool compare`: 0 up to date,
#           3 something is missing, 4 something differs. Any other status
#           says nothing about Production, so it is refused.
#   REPORT  the Markdown file `compare --report` wrote (not read for 0).
#
# Reads CONTAINER_ID, GITHUB_REPOSITORY, GITHUB_SERVER_URL and RUN_URL, and
# `gh` needs GH_TOKEN with `issues: write`. A failed `gh` call fails the
# script. It never decides the run's result: cloudkit-schema.yml does.
#
# An open issue's body is always rewritten (that notifies nobody), but it
# gets a comment only when the lists changed. The lists sit between two HTML
# comments in the body, which is how the next run finds them.
#
# It runs on macOS too (bash 3.2). To try it, put a stub `gh` first in PATH.

set -eo pipefail

if [ $# -ne 2 ]; then
  sed -n '5,5p' "$0" >&2
  exit 2
fi
status="$1"
report="$2"
case "$status" in
  0 | 3 | 4) ;;
  *)
    echo "Status $status says nothing about Production; leaving the issue alone." >&2
    exit 2
    ;;
esac

title="CloudKit Production schema is behind"
start="<!-- schema-lists -->"
end="<!-- /schema-lists -->"

# Oldest first. Two runs at once can each open one, so there may be several.
issues=$(gh issue list --repo "$GITHUB_REPOSITORY" --state open --search "in:title \"$title\"" \
  --json number,title --jq "map(select(.title == \"$title\")) | sort_by(.number) | .[].number")
issue=${issues%%$'\n'*}

if [ "$status" = 0 ]; then
  for issue in $issues; do
    gh issue close "$issue" --repo "$GITHUB_REPOSITORY" \
      --comment "Production now has everything in the schema file: $RUN_URL"
  done
  if [ -z "$issues" ]; then echo "Production is up to date and no issue is open."; fi
  exit 0
fi

lists=$(cat "$report")

# A function, because bash 3.2 misreads some quotes inside $( ).
print_body() {
  printf '%s\n\n' "CloudKit's Production environment doesn't match \`Packages/HealthStore/CloudKitSchema.ckdb\`. TestFlight uploads fail until it does."
  printf '%s\n%s\n%s\n' "$start" "$lists" "$end"
  if printf '%s\n' "$lists" | grep -q '^### Missing'; then
    printf '\n### Deploy the schema\n\n'
    printf '%s\n' "1. Open [CloudKit Console](https://icloud.developer.apple.com/) and choose the container \`$CONTAINER_ID\`."
    printf '%s\n' "2. The workflow has put the change in Development. Before you deploy, see [step 9 of the TestFlight page]($GITHUB_SERVER_URL/$GITHUB_REPOSITORY/blob/main/docs/testflight.md#when-the-issue-arrives)."
    printf '%s\n' "3. Choose *Deploy Schema Changes*, check the list against this one, and deploy."
  fi
  if [ "$status" = 4 ]; then
    printf '\n%s\n\n' "### A deploy can't fix the differences"
    printf '%s\n' "CloudKit can't change the type or encryption of a field that is in Production. See [iCloud sync]($GITHUB_SERVER_URL/$GITHUB_REPOSITORY/blob/main/docs/icloud-sync.md)."
  fi
  printf '\n### Check again\n\n'
  printf '%s\n\n' "\`gh workflow run cloudkit-schema.yml --ref main\`, or start *CloudKit schema* from the Actions tab. This issue closes itself when Production has everything."
  printf '%s\n' "Last checked by $RUN_URL"
}
body=$(print_body)

if [ -z "$issue" ]; then
  gh issue create --repo "$GITHUB_REPOSITORY" --title "$title" --body "$body"
  exit 0
fi

# GitHub returns CRLF line endings when the body was edited in a browser.
old=$(gh issue view "$issue" --repo "$GITHUB_REPOSITORY" --json body --jq .body \
  | tr -d '\r' \
  | awk -v start="$start" -v end="$end" '$0 == end { inside = 0 } inside { print } $0 == start { inside = 1 }')
gh issue edit "$issue" --repo "$GITHUB_REPOSITORY" --body "$body"
if [ "$old" = "$lists" ]; then
  echo "Issue #$issue already has these lists; no comment added."
else
  gh issue comment "$issue" --repo "$GITHUB_REPOSITORY" \
    --body "$(printf 'The lists changed:\n\n%s\n\n%s\n' "$lists" "$RUN_URL")"
fi
