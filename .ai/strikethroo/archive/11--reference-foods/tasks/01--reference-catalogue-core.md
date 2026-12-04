---
id: 1
group: "core"
dependencies: []
status: "completed"
created: 2026-12-04
skills:
  - swift
  - unit-testing
complexity_score: 5
---
# Reference food model, catalogue loading, search and region ranking

## Objective
Add the reference-food value types, the catalogue file format and `ReferenceCatalogue` (lazy load from HealthCore's resources, search, region ranking) to HealthCore, tested on Linux.

## Skills Required
Foundation-only Swift; Swift Testing.

## Acceptance Criteria
- [x] `ReferenceFood` (stable ID such as `cnf:1696`, dataset, published name, food group, `NutrientValues` per 100 g, portions as `ServingSize` with grams) and `ReferenceDataset` / `ReferenceSource` with source tags ("Canada", "USDA Foundation", "USDA SR Legacy", "UK").
- [x] A Codable catalogue file (header with each source's citation, licence, link, attribution, no-endorsement text and pinned files; compact food array).
- [x] `ReferenceCatalogue.search(_:region:limit:excluding:)`: case-, accent- and word-order-insensitive word-prefix matching, ordered by match quality, then region source, then name; at most 50 results.
- [x] Tests cover normalisation, matching, region ranking and the limit: `swift test --filter ReferenceCatalogue` in `Packages/HealthCore` passes.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
HealthCore stays Foundation-only. The resource is loaded through `Bundle.module`.

## Input Dependencies
None.

## Output Artifacts
Types used by the generator (task 2), HealthStore (task 3) and the app (task 4).

## Implementation Notes
<details>

- Region mapping: CA → CNF, US → USDA, GB/GG/JE/IM → CoFID, then the default order USDA, CNF, CoFID for the rest.
- Match quality tiers: 0 when every word of the name's first comma segment is matched, 1 when the name's first word is matched, 2 otherwise.
- Test philosophy: write a few tests, mostly integration. Test custom logic (search, ranking); don't test trivial accessors.
</details>
