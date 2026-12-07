---
id: 2
group: "duplicate-matching"
dependencies: []
status: "completed"
created: 2026-12-07
skills:
  - swift-testing
complexity_score: 2
execution_profile: "standard-implementation"
---
# Duplicate matcher regression tests for everyday names

## Objective
Add `DuplicateMatcherTests` cases proving an everyday name still matches the old printed name.

## Skills Required
Swift Testing in HealthCore (Linux).

## Acceptance Criteria
- [ ] "Doritos Nacho Cheese" (brand Doritos) vs "Nacho Cheese" (brand Doritos), and the reverse: match, with `reasons.brand == .same`.
- [ ] "Doritos Nacho Cheese" (brand Frito-Lay) vs "Nacho Cheese" (brand Frito-Lay): expected to match. If it doesn't, stop and report; don't retune the matcher.
- [ ] Verification: `cd Packages/HealthCore && swift test --filter DuplicateMatcherTests` passes, then the full `swift test`.

## Technical Requirements
`Packages/HealthCore/Tests/HealthCoreTests/DuplicateMatcherTests.swift`. No source change.

## Input Dependencies
None.

## Output Artifacts
Regression tests.

## Implementation Notes
<details>
Use a realistic chips label (28 g serving, about 150 kcal). Combine the Doritos-brand cases into one test.
Test philosophy: write a few tests, mostly integration; test custom logic and critical paths, not third-party framework behaviour or trivial getters.
</details>
