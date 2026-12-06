---
id: 1
group: "selection-script"
dependencies: []
status: "completed"
created: 2026-12-06
skills:
  - bash-scripting
  - xcodebuild-test-selection
complexity_score: 6
complexity_notes: "One script, but the map is built by reading 20 UI test classes, and the narrow output must stay compatible with plan 42's evidence and iPad rules."
execution_profile: "standard-implementation"
---
# Gate test selection by changed files, with a check mode

## Objective
Extend `.github/scripts/ui-test-selection.sh` so that, given a PR's changed files, the macOS and iPhone jobs run the unit tests, `SmokeTests` and only the gate UI test classes those files reach, falling back to every gate test for shared or unmapped paths. Add a check mode that keeps the hand-kept map honest, and test the mapping with fixtures.

## Skills Required
bash-scripting (bash 3.2 compatible), xcodebuild-test-selection (`-only-testing:`, `-skip-testing:`).

## Acceptance Criteria
- [x] Any changed path in the selection switches the script to narrow mode. `none`, `all` and class names alone behave exactly as today (same output, byte for byte).
- [x] Narrow output for macos and ios: `-only-testing:HealthTrackerTests`, `-only-testing:HealthTrackerUITests/SmokeTests`, one `-only-testing:` per mapped class, and `-skip-testing:` for the evidence tests of run classes not selected for evidence.
- [x] Fallback (every gate test) for unmapped paths, `Packages/HealthStore/`, `HealthTrackerUITests/UITestSupport.swift`, the app shell, `project.yml`, `Config/`, `.github/workflows/`, `.github/actions/` and `.github/scripts/`. Fallback output equals today's output for the same evidence selection.
- [x] Smoke only (no extra class): `Packages/HealthCore/`, `HealthTrackerTests/`, `HealthTrackerWatch/`, `HealthTracker/Watch/`, and the `changes` job's docs-only paths.
- [x] The ipad job's output is unchanged for any input.
- [x] It prints to stderr which rule chose the selection (the path that forced the fallback, or the mapped classes).
- [x] `--check` fails on a map entry naming a missing class or path, warns about app folders without an entry, and passes on the tree.
- [x] A fixture test script covers every Self Validation step 2 case and passes (`bash .github/scripts/test-ui-test-selection.sh` exits 0); `shellcheck` is clean.

## Technical Requirements
bash 3.2 (no associative arrays, no `mapfile`) and tools present on macOS and Ubuntu. Check mode lists tracked paths with `git ls-files`, so it works in CI's sparse checkout.

## Input Dependencies
None.

## Output Artifacts
Updated `ui-test-selection.sh`, and `.github/scripts/test-ui-test-selection.sh`. Tasks 2 and 3 rely on the new interface: selection words may now be any repository path.

## Implementation Notes
<details>
- Map lines are `PREFIX CLASS...`, `PREFIX smoke` or `PREFIX all`. The first match wins, so file entries come before their folder. Build the map by reading each test class (sections visited, seed flags), not from names.
- A deleted UI test file selects nothing for gate or evidence (as today for evidence).
- Renamed files: the caller passes both the old and the new path.
- Test philosophy: write a few tests, mostly integration. Test the mapping and fallback logic; don't test xcodebuild.
</details>
