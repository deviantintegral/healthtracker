#!/bin/bash
# Coverage inventory for plan 65: what the UI tests assert, look up and
# screenshot, so the "after" state can be compared with the "before". A one-time
# proof for this plan, not a CI check. Precision matters more than generality:
# it over-reports rather than under-reports.
#
# Usage: inventory.sh sources DIR           rows from the Swift sources in DIR
#        inventory.sh run LOG...            rows from XCTest run logs
#        inventory.sh compare BEFORE AFTER LEDGER
#
# Rows are sorted: platform<TAB>class<TAB>kind<TAB>value
#   platform  all, macos or ios (sources: from the enclosing #if os(...) blocks;
#             run: from the log's file name, macos or iphone/ipad, else $PLATFORM)
#   class     the test class; evidence tests (testEvidence...) are kept apart as
#             `Class:evidence`; helpers outside a class use the file's name
#   kind      assert (message of XCTAssert*/XCTFail/XCTUnwrap/expectQuickLook,
#             else the call text), id (element identifiers and labels looked up
#             or pressed; interpolations become *), screenshot (attachment name)
#
# compare prints every BEFORE row that AFTER lacks and the ledger doesn't excuse,
# and exits 1 if there are any. An `all` row is met by an `all` row or by both a
# macos and an ios row; a macos or ios row is also met by an `all` row. An
# assert row is excused when its value appears on a line of the ledger.

set -eo pipefail

usage() {
  sed -n '8,10p' "$0" >&2
  exit 2
}

sources() {
  dir=$1
  [ -d "$dir" ] || usage
  for f in "$dir"/*.swift; do
    awk -v file="$(basename "$f" .swift)" '
      function lits(s, out,    n, m, l) {
        n = 0
        while (match(s, /"([^"\\]|\\.)*"/)) {
          l = substr(s, RSTART + 1, RLENGTH - 2)
          out[++n] = l
          s = substr(s, RSTART + RLENGTH)
        }
        return n
      }
      function norm(l) {
        gsub(/\\\([^)]*\)/, "*", l)
        gsub(/\*+/, "*", l)
        return l
      }
      function emit(kind, value) {
        gsub(/\t/, " ", value)
        if (value == "") return
        printf "%s\t%s\t%s\t%s\n", plat[depth], bucket(), kind, value
      }
      function bucket() {
        return (inEvidence ? cls ":evidence" : cls)
      }
      function parens(s,    t, o, c) {
        t = s
        gsub(/"([^"\\]|\\.)*"/, "", t)
        o = gsub(/\(/, "(", t)
        c = gsub(/\)/, ")", t)
        return o - c
      }
      function ids(line,    s, m, t, l, n, arr, i) {
        # literal passed to a helper or used as a subscript
        s = line
        while (match(s, /(press|element|displayedText|exists|waitForCount|reveal|scroll|waitToExist|waitToDisappear|pressToolbarButton|type|select|openSettings|chooseUnit|pressPreset|setAmount|tabButton|quickLook|search|identifier:|identifier ==)[ ]*\(?[ ]*"([^"\\]|\\.)*"/)) {
          t = substr(s, RSTART, RLENGTH); e = RSTART + RLENGTH
          n = lits(t, arr)
          if (n >= 1) emit("id", norm(arr[1]))
          s = substr(s, e)
        }
        s = line
        while (match(s, /\[[ ]*"([^"\\]|\\.)*"[ ]*\]/)) {
          t = substr(s, RSTART, RLENGTH); e = RSTART + RLENGTH
          n = lits(t, arr)
          if (n >= 1) emit("id", norm(arr[1]))
          s = substr(s, e)
        }
        # any identifier-shaped literal (kebab-case) anywhere
        n = lits(line, arr)
        for (i = 1; i <= n; i++) {
          l = norm(arr[i])
          if (l ~ /^[a-z][A-Za-z0-9_.*]*(-[A-Za-z0-9_.*]*)+$/) emit("id", l)
        }
      }
      function finish(    n, arr, value, text) {
        n = lits(stmt, arr)
        if (stmtkind == "screenshot") {
          # first literal after named:
          if (match(stmt, /named:[ ]*"([^"\\]|\\.)*"/)) {
            text = substr(stmt, RSTART, RLENGTH)
            n = lits(text, arr)
            emit("screenshot", norm(arr[1]))
          }
        } else {
          if (n >= 1) value = norm(arr[n])
          else {
            value = stmt
            gsub(/[ \t]+/, " ", value)
            sub(/^ /, "", value)
            gsub(/, file: [^,)]*/, "", value)
            gsub(/, line: [^,)]*/, "", value)
          }
          emit("assert", value)
        }
        stmt = ""; collecting = 0
      }
      BEGIN { depth = 0; plat[0] = "all"; cls = file; inEvidence = 0; collecting = 0 }
      /^[ \t]*\/\// { next }
      /^[ \t]*#if / {
        depth++
        cond[depth] = ""
        if ($0 ~ /!os\(macOS\)/) cond[depth] = "ios"
        else if ($0 ~ /os\(macOS\)/) cond[depth] = "macos"
        else if ($0 ~ /!os\(iOS\)/) cond[depth] = "macos"
        else if ($0 ~ /os\(iOS\)/) cond[depth] = "ios"
        plat[depth] = (cond[depth] == "" ? plat[depth - 1] : cond[depth])
        next
      }
      /^[ \t]*#else/ {
        if (cond[depth] == "macos") plat[depth] = "ios"
        else if (cond[depth] == "ios") plat[depth] = "macos"
        else plat[depth] = plat[depth - 1]
        next
      }
      /^[ \t]*#endif/ { if (depth > 0) depth--; next }
      /^(final |public |private |fileprivate )*(class|extension|struct|enum) [A-Za-z0-9_]+/ {
        t = $0
        sub(/^(final |public |private |fileprivate )*(class|extension|struct|enum) /, "", t)
        sub(/[^A-Za-z0-9_].*$/, "", t)
        cls = t; inEvidence = 0
      }
      /^ {0,4}(@discardableResult )?(private |fileprivate |static |override |public )*func [A-Za-z0-9_]+/ {
        t = $0
        sub(/^ *(@discardableResult )?(private |fileprivate |static |override |public )*func /, "", t)
        sub(/[^A-Za-z0-9_].*$/, "", t)
        inEvidence = (t ~ /^testEvidence/)
      }
      {
        line = $0
        if (collecting) {
          stmt = stmt " " line
          bal += parens(line)
          ids(line)
          if (bal <= 0) finish()
          next
        }
        if (line ~ /(XCTAssert[A-Za-z]*|XCTFail|XCTUnwrap|expectQuickLook)\(/) {
          stmtkind = "assert"
        } else if (line ~ /(attachScreenshot|attachFullScreenshot)\(/ && line !~ /func (attachScreenshot|attachFullScreenshot)/) {
          stmtkind = "screenshot"
        } else {
          stmtkind = ""
        }
        if (stmtkind != "" && line !~ /func /) {
          stmt = line
          sub(/^[ \t]*/, "", stmt)
          bal = parens(line)
          ids(line)
          collecting = 1
          if (bal <= 0) finish()
          next
        }
        ids(line)
      }' "$f"
  done | LC_ALL=C sort -u
}

run() {
  [ $# -ge 1 ] || usage
  esc=$(printf '\033')
  for log in "$@"; do
    case "$(basename "$log")" in
      *macos*) p=macos ;;
      *iphone* | *ipad*) p=ios ;;
      *) p=${PLATFORM:-all} ;;
    esac
    sed -e "s/${esc}\\[[0-9;]*m//g" -e 's/^\xef\xbb\xbf//' -e 's/^[0-9T:.-]*Z //' "$log" |
      awk -v plat="$p" '
        function emit(kind, value) {
          if (value == "") return
          printf "%s\t%s\t%s\t%s\n", plat, bucket, kind, value
        }
        /^Test Case .-\[HealthTrackerUITests\./ {
          id = $0
          sub(/^Test Case .-\[HealthTrackerUITests\./, "", id)
          sub(/\].*$/, "", id)
          if ($0 ~ /\]. started/) {
            split(id, parts, " ")
            bucket = parts[1] (parts[2] ~ /^testEvidence/ ? ":evidence" : "")
            cur = 1
          } else cur = 0
          next
        }
        !cur { next }
        /^ +t = +[0-9.]+s +Added attachment named / {
          v = $0
          sub(/^.*Added attachment named .?/, "", v)
          sub(/.$/, "", v)
          emit("screenshot", v)
          next
        }
        /^ +t = +[0-9.]+s +(Find the|Checking existence of|Tap|Click|Double Click|Right Click|Press|Swipe|Scroll|Check for interrupting elements affecting) / {
          v = $0
          if (match(v, /"([^"\\]|\\.)*"/)) emit("id", substr(v, RSTART + 1, RLENGTH - 2))
        }'
  done | LC_ALL=C sort -u
}

compare() {
  [ $# -eq 3 ] || usage
  before=$1
  after=$2
  ledger=$3
  missing=$(awk -F'\t' -v ledger="$ledger" '
    BEGIN {
      while ((getline line < ledger) > 0) ledgerlines[++nl] = line
    }
    NR == FNR { have[$0] = 1; next }
    {
      row = $0
      if (row in have) next
      p = $1; rest = $2 "\t" $3 "\t" $4
      if (p == "all") {
        if (("macos\t" rest) in have && ("ios\t" rest) in have) next
      } else if (("all\t" rest) in have) next
      if ($3 == "assert") {
        for (i = 1; i <= nl; i++) if (index(ledgerlines[i], $4) > 0) next
      }
      print row
    }' "$after" "$before")
  if [ -n "$missing" ]; then
    printf '%s\n' "$missing"
    exit 1
  fi
}

case "$1" in
  sources) [ $# -eq 2 ] || usage; sources "$2" ;;
  run) shift; run "$@" ;;
  compare) shift; compare "$@" ;;
  *) usage ;;
esac
