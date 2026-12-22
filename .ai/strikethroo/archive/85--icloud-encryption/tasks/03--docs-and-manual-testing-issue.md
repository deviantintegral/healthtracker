---
id: 3
group: "documentation"
dependencies: [1, 2]
status: "completed"
created: 2026-12-22
skills:
  - technical-writing
complexity_score: 3
execution_profile: "docs-and-config"
---
# Documentation and the manual-testing issue

## Objective
Record the encryption rule, its limits and the checks the user must do before the Production schema deploy.

## Skills Required
Technical writing.

## Acceptance Criteria
- [x] README: `SchemaV16`; what is encrypted and what stays readable; keychain reset; the initialisation step; the open Guideline 5.1.3(ii) question; a Console check in the two-device checklist.
- [x] CLAUDE.md: the encryption rule on the SwiftData/CloudKit bullet and the launch argument's exception beside Sample Data's.
- [x] `docs/testflight.md` step 9 names `-initialize-cloudkit-schema` and says to reset the Development environment first when it already has plain fields.
- [x] `gh issue view` shows the `manual testing` issue with every check in the plan and the reset step.
- [x] `grep -rn "SchemaV15" README.md` finds only the migration range.

## Technical Requirements
README.md, CLAUDE.md, docs/testflight.md, `gh issue create`.

## Input Dependencies
The names from tasks 1 and 2.

## Output Artifacts
Docs and an issue number for the PR's `Refs:`.

## Implementation Notes
<details>
<summary>Details</summary>

- A plain field in Development can't be converted. Only the user resets an environment or deploys to Production.
- Docs and issue only: no test.
</details>
