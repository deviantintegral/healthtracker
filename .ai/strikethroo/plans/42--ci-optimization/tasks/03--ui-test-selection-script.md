---
id: 3
group: "ci"
dependencies: []
status: "completed"
created: 2026-12-05
skills:
  - bash
complexity_score: 4
execution_profile: "docs-and-config"
---
# UI test selection script

## Objective
One script decides which UI tests each job runs, used by CI and by the Mac VM presets.

## Skills Required
Bash, portable to bash 3.2 (the guests) and bash 5.

## Acceptance Criteria
- [ ] `.github/scripts/ui-test-selection.sh JOB SELECTION` (JOB is `macos`, `ios` or `ipad`; SELECTION is `all`, `none`, or space- or newline-separated class names) prints one xcodebuild argument per line.
- [ ] `macos`/`ios`: `-skip-testing:HealthTrackerUITests/<Class>/<test>` for every `testEvidence…` test in classes not selected; nothing for `all`.
- [ ] `ipad`: `-only-testing:` for the iPad list's entries of the selected classes (the list moves here from `ci.yml` as its only copy), the full list for `all`, nothing for `none`.
- [ ] Unknown or deleted classes select nothing. shellcheck-clean.
- [ ] Checked on Linux for each job with: none, one class, a class outside the iPad list, `ReminderTests` (iOS only), a deleted class, and all. The `none` output skips exactly the `testEvidence` tests and gives iPad nothing.

## Technical Requirements
bash, grep, sed. The class is read from `class X: XCTestCase` in each file.

## Input Dependencies
None.

## Output Artifacts
`.github/scripts/ui-test-selection.sh`.

## Implementation Notes
<details>
The script reads source text and doesn't evaluate `#if`; a skip for a test the platform doesn't compile is ignored by xcodebuild. No test suite: the Linux checks above are run by hand and recorded.
</details>
