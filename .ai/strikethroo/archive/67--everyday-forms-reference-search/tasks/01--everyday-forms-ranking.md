---
id: 1
group: "search-ranking"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swift
  - unit-testing
complexity_score: 4
execution_profile: "standard-implementation"
---
# Curated everyday forms and the qualifier tie-break in ReferenceCatalogue

## Objective
Add `EverydayForms` (curated staple → reference IDs, plus the processed-qualifier word set) to HealthCore and use both in `ReferenceCatalogue.search`, with fixture-based unit tests.

## Skills Required
Swift (Foundation-only HealthCore), Swift Testing.

## Acceptance Criteria
- [ ] New `Packages/HealthCore/Sources/HealthCore/ReferenceFoods/EverydayForms.swift` holds the staples (queries + ordered IDs) and the qualifier set, as listed in the plan's Clarifications and Architectural Approach.
- [ ] `ReferenceCatalogue.init(file:everydayForms:)` takes the list, defaulting to the shipped one; `init(data:)` keeps using the default.
- [ ] A whole-query match promotes listed IDs that match the query (not excluded) to a tier above quality 0, ordered by region source rank then list position.
- [ ] Names with a qualifier word not prefixed by any query word sort after plain names, after dataset order and before name.
- [ ] `ReferenceCatalogueTests` cover: curated tier and region order, non-matching/excluded curated IDs not shown, prefixes and longer queries don't trigger, qualifier demotion, qualifier in query not demoted; existing base-ranking expectations kept (using an empty list).
- [ ] `cd Packages/HealthCore && swift test --filter ReferenceCatalogueTests` passes.

## Technical Requirements
No decoding, portion or generator changes (plan 68 runs in parallel). No change to `ReferenceFoods.json`.

## Input Dependencies
None.

## Output Artifacts
`EverydayForms.swift`, updated `ReferenceCatalogue.swift`, updated `ReferenceCatalogueTests.swift`.

## Implementation Notes
<details>
Precompute per entry the qualifier words found in its name (in `init`). In `search`, compute `key = queryWords.joined(separator: " ")`, look up curated IDs, and add `curated` position and `processed` flag to the match tuple. Curated quality = -1. Test philosophy: write a few tests, mostly integration; test custom ranking logic and edge cases only.
</details>
