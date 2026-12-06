#!/usr/bin/env bash
# Xcode post-build phase (project.yml, "Stamp Git Commit"): writes the short
# commit hash into the built app's Info.plist as HTGitCommit, so Debug builds
# can show it after the version (plan 50). Release builds are left alone.
#
# The hash comes from HEALTHTRACKER_GIT_COMMIT when set (CI and
# scripts/mac-vm/run.sh, where the build has no usable .git), else from git.
# A "-dirty" suffix means uncommitted changes. Never fails the build.
set -euo pipefail

[ "${CONFIGURATION:-}" = Debug ] || exit 0

commit=""
if [ -n "${HEALTHTRACKER_GIT_COMMIT:-}" ]; then
  value=$HEALTHTRACKER_GIT_COMMIT
  suffix=""
  case "$value" in
    *-dirty) suffix="-dirty"; value=${value%-dirty} ;;
  esac
  commit="${value:0:7}$suffix"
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

if [ -z "$commit" ]; then
  echo "note: no git commit available; HTGitCommit not stamped"
  exit 0
fi

plist="$TARGET_BUILD_DIR/$INFOPLIST_PATH"
/usr/libexec/PlistBuddy -c 'Delete :HTGitCommit' "$plist" 2>/dev/null || true
/usr/libexec/PlistBuddy -c "Add :HTGitCommit string $commit" "$plist"
