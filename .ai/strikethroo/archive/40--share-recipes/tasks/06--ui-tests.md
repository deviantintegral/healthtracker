---
id: 6
group: "ui-tests"
dependencies: [5]
status: "completed"
created: 2026-12-06
skills:
  - xcuitest
complexity_score: 4
execution_profile: "standard-implementation"
---
# UI tests and screenshots for sharing recipes

## Objective
UI tests that share a seeded nested recipe, delete it, import the file back and check its per-serving energy, then Undo; plus screenshot evidence for the review sheet and the refused-file alert.

## Skills Required
xcuitest

## Acceptance Criteria
- [ ] The round-trip test passes on macOS and iOS (Mac VM, then CI).
- [ ] `testEvidence…` screenshots: the review sheet (all new; exact matches and a suggestion), the refused-file alert, the imported recipe.
- [ ] Uses the shared wait helpers; no `swipeUp`, no predicate expectations.

## Technical Requirements
`-ui-testing -ui-test-backups YES -seed-recipes YES`, `UITestSupport.swift` helpers.

## Input Dependencies
Task 5.

## Output Artifacts
`HealthTrackerUITests/RecipeSharingTests.swift`.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration; critical user workflows only, not framework behaviour.
</details>
