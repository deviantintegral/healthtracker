---
id: 2
group: "store"
dependencies: []
status: "completed"
created: 2026-12-03
skills:
  - swiftdata
  - unit-testing
complexity_score: 4
---
# SchemaV5 with Food.isFavorite

## Objective
Add the next schema version after plan 5's SchemaV4 with one additive field, `Food.isFavorite: Bool = false`, and a lightweight migration stage.

## Skills Required
SwiftData versioned schemas and migration; Swift Testing.

## Acceptance Criteria
- [x] `SchemaV5.swift` copies SchemaV4's models and adds `isFavorite` to `Food`; the type aliases and every `extension SchemaV4.X` point at V5; `HealthStoreContainer` uses V5.
- [x] `HealthStoreMigrationPlan` lists V2–V5 with a `.lightweight` V4 → V5 stage; no earlier version is removed.
- [x] A migration test opens a V4 store (main plus device-local configuration) with the current container and finds its foods intact and not favourite, then saves a favourite and reads it back after reopening.
- [x] `grep -rnE '@Attribute\(\.unique|deleteRule: \.deny' Packages/HealthStore` finds nothing.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
CloudKit rules from CLAUDE.md: defaulted property, additive only.

## Input Dependencies
Plan 5's SchemaV4 on `feature/05--ai-nutrition-label-scanning`.

## Output Artifacts
`Food.isFavorite` for tasks 3, 5 and 6.

## Implementation Notes
<details>

- Follow how plan 5 added V4 (commit 828cf85): copy the file, bump `versionIdentifier` to 5.0.0, update SchemaV4's doc comment to point at V5.
- Test philosophy: write a few tests, mostly integration. One migration test, modelled on `v3StoreMigratesToV4AndKeepsAFoodThumbnail`.
</details>
