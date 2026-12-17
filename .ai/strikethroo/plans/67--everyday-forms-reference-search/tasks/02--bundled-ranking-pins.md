---
id: 2
group: "search-ranking"
dependencies: [1]
status: "completed"
created: 2026-12-16
skills:
  - unit-testing
complexity_score: 3
execution_profile: "standard-implementation"
---
# Pin the staples' ranking against the bundled catalogue

## Objective
Check every curated ID against the real catalogue and pin the new order per region in `BundledCatalogueTests`.

## Skills Required
Swift Testing.

## Acceptance Criteria
- [ ] A test fails when a curated ID is missing from the bundled catalogue or doesn't match its staple's first query.
- [ ] For every staple, in CA, US and GB, the first result is the region source's first listed ID.
- [ ] The milk pin shows fluid milk; no condensed/dry/powder/evaporated milk in CA's first ten.
- [ ] The "first ten start with the query" check skips curated rows; other ranking pins updated only where the new rules change them.
- [ ] `cd Packages/HealthCore && swift test` passes in full (including performance budget and recipe import tests).

## Technical Requirements
Tests live in `Packages/HealthCore/Tests/ReferenceFoodSourcesTests/BundledCatalogueTests.swift`.

## Input Dependencies
Task 1.

## Output Artifacts
Updated `BundledCatalogueTests.swift`.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration; don't test framework behaviour or static configuration beyond the ID check. Parameterise over staples × regions.
</details>
