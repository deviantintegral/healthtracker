---
id: 2
group: "build"
dependencies: []
status: "completed"
created: 2026-12-06
skills:
  - shell
  - xcodegen
complexity_score: 4
execution_profile: "docs-and-config"
---
# Debug-only stamp script, project.yml phase, run.sh and CI feed

## Objective
Stamp `HTGitCommit` into the built Info.plist of Debug builds, fed by `HEALTHTRACKER_GIT_COMMIT` from `run.sh` and CI, else by git.

## Skills Required
shell, xcodegen (plus a GitHub Actions env line).

## Acceptance Criteria
- [ ] `scripts/stamp-git-commit.sh` is shellcheck-clean and follows the plan's four steps.
- [ ] The `project.yml` app target has a `postBuildScripts` entry with `basedOnDependencyAnalysis: false`, and sets `ENABLE_USER_SCRIPT_SANDBOXING: NO` with a comment.
- [ ] `run.sh` passes the host's commit (with `-dirty`) to the guest job; `ci.yml` passes the PR head SHA to the Apple build jobs; `actionlint` passes.
- [ ] Mac VM: `run.sh build` shows no warnings; the Debug plist has the host's hash and Release has none.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
PlistBuddy, `$TARGET_BUILD_DIR/$INFOPLIST_PATH`, `printf %q`.

## Input Dependencies
None.

## Output Artifacts
`HTGitCommit` in Debug builds.

## Implementation Notes
Executed differently from the original approach: see the plan's Execution Summary. The script is a pre-build phase writing the Info.plist prefix header `GitCommit.h`, not a post-build PlistBuddy edit, and Release has `HTGitCommit = ""`.

<details>
See the plan's "Build Script" and "Feeding the Value" sections. Keep the project.yml change small (plan 51 also edits it). No new test: shell and build config are checked by shellcheck, actionlint and the Mac VM build.
</details>
