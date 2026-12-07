---
id: 3
group: "fixtures"
dependencies: [1]
status: "completed"
created: 2026-12-07
skills:
  - documentation
complexity_score: 2
execution_profile: "docs-and-config"
---
# Everyday names for the existing fixtures

## Objective
Propose an everyday name for each fixture in `LabelScanningEvaluation/Fixtures/` and update the fixtures README step 6.

## Skills Required
Documentation and test data editing.

## Acceptance Criteria
- [ ] Each `expected.json` `name` changes only where the everyday name differs from the printed name; `status` stays `draft`; only words printed on the package are used (check `front.jpg`).
- [ ] Every change is recorded (old → new) for the PR's "Decisions for the user".
- [ ] Fixtures README step 6 says `name` is the everyday name (product line, then variety; brand repeated when it is the product line); every other value is still as printed.
- [ ] Verification: the LabelScanning fixture tests (`expected.json` shape) pass on a Mac VM or CI.

## Technical Requirements
`LabelScanningEvaluation/Fixtures/*/expected.json`, `LabelScanningEvaluation/Fixtures/README.md`.

## Input Dependencies
Task 1's naming rule.

## Output Artifacts
Fixture names the evaluation scores against.

## Implementation Notes
<details>
Look at each front photo before proposing. Don't change any other value.
</details>
