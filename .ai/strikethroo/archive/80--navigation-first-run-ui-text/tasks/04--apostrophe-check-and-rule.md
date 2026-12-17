---
id: 4
group: "ui-text"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - shell-scripting
  - github-actions
complexity_score: 3
execution_profile: "docs-and-config"
---
# Apostrophe check script, CI step and ui-text rule 15

## Objective
Add `.github/scripts/check-ui-apostrophes.sh` with its allowlist, run it in CI's Linux job, and add rule 15 to `docs/ui-text.md` (plan 80, "Curly Apostrophes and Their Check", items 1 and 2; finding D14).

## Skills Required
POSIX shell; GitHub Actions.

## Acceptance Criteria
- [ ] `.github/scripts/check-ui-apostrophes.sh` (bash, `set -eu`, run from the repo root) scans `.swift` files under `HealthTracker/`, `HealthTrackerWatch/`, `HealthTrackerWatchWidgets/`, `HealthTrackerWatchShared/` and `Packages/*/Sources/`, excluding `Packages/HealthCore/Sources/ReferenceFoodsGenerator/` and `Packages/HealthCore/Sources/ReferenceFoodSources/`; plus `HealthTracker/Info.plist`, `HealthTrackerWatch/Info.plist`, `HealthTrackerWatchWidgets/Info.plist` and `project.yml` lines containing `INFOPLIST_KEY_`.
- [ ] In Swift files it skips lines whose first non-blank characters are `//` and ignores text after a `//` that is outside a string (a simple approach is fine: strip from ` //` onward when the part before has an even number of `"`).
- [ ] It prints each remaining line containing `'` as `path:line: text`, unless the line matches an allowlist entry, and exits 1 if anything was printed, else 0 with a one-line "No straight apostrophes in UI text." message.
- [ ] `.github/scripts/ui-apostrophe-allowlist.txt`: one entry per line, `path<TAB>fixed substring<TAB># reason`; blank lines and lines starting with `#` ignored. It starts with a header comment explaining the format and what belongs there (text not shown to people that must match other text exactly).
- [ ] `.github/workflows/ci.yml`'s `linux` job runs `bash .github/scripts/check-ui-apostrophes.sh` as a step before "Test HealthCore". `actionlint .github/workflows/ci.yml` passes.
- [ ] `docs/ui-text.md` gains rule 15, "Curly apostrophes and quotation marks": shown and spoken text uses ’ and “ ”, never ' or "; Good: "Can’t Import Recipe"; Bad: "Can't Import Recipe"; the check and the allowlist are named.
- [ ] Running the script on a scratch line `Text("Don't")` added to any view reports it and exits 1 (then remove the line). On the unconverted tree it reports lines (task 5 converts them).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
bash, grep, sed/awk available in the `swift:6.4` container; actionlint.

## Input Dependencies
None.

## Output Artifacts
The script, the allowlist file and the CI step, used by task 5.

## Implementation Notes
<details>
- Look at `.github/scripts/check-build-warnings.sh` and `ui-test-selection.sh` for this repo's shell style (comments, `set` options).
- Swift has no character literals, so any `'` outside a comment is inside a string; that is why a plain grep is enough.
- Don't make the CI job conditional on anything new; it already runs when app files change.
- Don't fill the allowlist here beyond the header; task 5 adds the entries it needs.
</details>
