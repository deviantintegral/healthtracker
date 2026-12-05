---
id: 2
group: "ci-gate"
dependencies: [1]
status: "completed"
created: 2026-12-04
skills:
  - github-actions
  - bash
complexity_score: 4
---
# Gate CI on build warnings and document it

## Objective
Fail the `linux`, `macos` and `simulator` jobs on any build warning, naming file and line, with no new job; document the gate.

## Skills Required
GitHub Actions, bash with `jq` and `xcresulttool`.

## Acceptance Criteria
- [ ] `.github/scripts/check-build-warnings.sh <xcresult> <label>` prints each warning as `::warning file=…,line=…::`, prints the count, fails on any warning, and fails loudly when `warningCount` is missing.
- [ ] The macOS job runs it on `build/results/macos.xcresult` even when tests failed (skipped when no bundle exists).
- [ ] The simulator job's `build-for-testing` writes a result bundle outside `build/results`, and the script runs on it.
- [ ] Package `swift test` steps (Linux HealthCore; macOS HealthStore, HealthSync, LabelScanning, HealthIntents) and `scripts/mac-vm/guest-run.sh`'s `packages` preset pass `-Xswiftc -warnings-as-errors`.
- [ ] `actionlint` passes on `ci.yml`.
- [ ] A deliberate warning in app code and in HealthCore fails CI with annotations on those lines; reverted before the final run.
- [ ] README CI section, CLAUDE.md and `docs/mac-vm.md` describe the gate.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`xcrun xcresulttool get build-results --path <bundle>` JSON (`warningCount`, `warnings[].message`, `warnings[].sourceURL`).

## Input Dependencies
Task 1 (a warning-free tree, so the gate passes).

## Output Artifacts
The CI gate and its docs.

## Implementation Notes
<details>
Read the script's JSON shape from a real bundle on the Mac VM before writing the jq. Keep `build/results` for test bundles only, so the build bundle isn't uploaded.
</details>
