---
id: 3
group: "search"
dependencies: [2]
status: "completed"
created: 2026-12-04
skills:
  - swift
complexity_score: 5
---
# Keep staples first in search

## Objective
For plain queries ("apple", "milk", "flour", "chicken", "rice", "sugar"), the raw staple still ranks at the top with the full catalogue.

## Skills Required
Swift (ReferenceCatalogue search, Swift Testing).

## Acceptance Criteria
- [ ] A parameterised test in `BundledCatalogueTests` lists the six queries and the expected staple IDs near the top for region CA.
- [ ] If any expectation fails, only the existing ranking rules in `ReferenceCatalogue` (match quality, then region) are adjusted, never the data, and `ReferenceCatalogueTests` still pass.
- [ ] `swift test` in `Packages/HealthCore` passes.

## Technical Requirements
`Packages/HealthCore/Sources/HealthCore/ReferenceFoods/ReferenceCatalogue.swift`, `Tests/ReferenceFoodSourcesTests/BundledCatalogueTests.swift`.

## Input Dependencies
Task 2's catalogue.

## Output Artifacts
Ranking tests.

## Implementation Notes
<details>
First print the top 10 results for each query with the regenerated catalogue and compare with the old one. Choose expected IDs that are the plain raw food from the region's own source (CNF for CA). Keep the assertions to "within the first N" so unrelated ties don't make the test brittle.

Test philosophy: write a few tests, mostly integration. Test custom logic and critical paths; don't test framework behaviour or trivial code.
</details>
