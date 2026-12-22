#!/usr/bin/env bash
# Xcode build phase (project.yml, "Stamp Git Commit"): writes the Info.plist
# prefix header GitCommit.h. In Debug builds it defines HT_GIT_COMMIT as the
# short commit hash, so HealthTracker/Info.plist gets HTGitCommit and the app
# can show it after the version (plan 50). Release builds, and builds with
# no commit available, define it as empty, so HTGitCommit is "" and the app
# shows the build number instead. (The source Info.plist must stay a valid plist,
# because Xcode also reads it unprocessed, so the key can't be left out.)
#
# The hash comes from HEALTHTRACKER_GIT_COMMIT when set (CI and
# scripts/mac-vm/run.sh, where the build has no usable .git), else from git.
# A "-dirty" suffix means uncommitted changes. Never fails the build for a
# missing commit.
#
# The header is only rewritten when its contents change, so an unchanged
# commit doesn't reprocess the Info.plist or re-sign the app.
set -euo pipefail

header="${SCRIPT_OUTPUT_FILE_0:?run this as an Xcode build phase with GitCommit.h as its output}"

commit=""
if [ "${CONFIGURATION:-}" = Debug ]; then
  if [ -n "${HEALTHTRACKER_GIT_COMMIT:-}" ]; then
    value=$HEALTHTRACKER_GIT_COMMIT
    suffix=""
    case "$value" in
      *-dirty) suffix="-dirty"; value=${value%-dirty} ;;
    esac
    # Only a hex hash reaches the preprocessed plist.
    if [[ $value =~ ^[0-9a-f]{7,64}$ ]]; then
      commit="${value:0:7}$suffix"
    fi
  elif command -v git >/dev/null 2>&1; then
    # The full hash cut to 7 characters: --short can return more when 7
    # would be ambiguous, and the app shows exactly 7 (BuildVersion).
    if hash=$(git -C "$SRCROOT" rev-parse HEAD 2>/dev/null); then
      commit=${hash:0:7}
      if [ -n "$(git -C "$SRCROOT" status --porcelain 2>/dev/null || true)" ]; then
        commit="$commit-dirty"
      fi
    fi
  fi
  [ -n "$commit" ] || echo "note: no git commit available; HTGitCommit left empty"
fi

if [ -n "$commit" ]; then
  contents="#define HT_GIT_COMMIT $commit"
else
  contents="#define HT_GIT_COMMIT"
fi

if [ ! -f "$header" ] || [ "$(cat "$header")" != "$contents" ]; then
  mkdir -p "$(dirname "$header")"
  printf '%s\n' "$contents" > "$header"
fi
