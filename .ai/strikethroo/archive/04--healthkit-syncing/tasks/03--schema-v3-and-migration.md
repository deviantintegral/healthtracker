---
id: 3
group: "persistence"
dependencies: []
status: "completed"
created: 2026-12-03
skills:
  - swiftdata
  - unit-testing
complexity_score: 6
complexity_notes: "Migration with a custom stage plus a second, non-mirrored configuration in the same container; both are needed together for the V3 container to open."
---
# SchemaV3 with sync identity, tombstones and device-local sync state

## Objective
Add `SchemaV3` with the additive fields and models plan 4 needs, a V2 → V3 migration that assigns UUIDs to existing rows, and a container with a separate non-synced configuration for sync state.

## Skills Required
SwiftData (versioned schemas, migration stages, multiple configurations), unit testing.

## Acceptance Criteria
- [x] `SchemaV3` (version 3.0.0) copies every V2 model and adds:
  - `WeightEntry`: `syncID: UUID`, `healthSyncVersion: Int`, `lastWrittenHealthVersion: Int?`, origin (app or Health), `healthSourceName: String?`, `healthSampleUUID: UUID?`.
  - `FoodEntry`: `syncID: UUID`, `healthSyncVersion: Int`, `lastWrittenHealthVersion: Int?`.
  - `PendingHealthDeletion` (synced): `syncIdentifier`, `kind`, `createdAt`.
  - `HealthSyncState` (device-local): per-type anchor data, connected flag, last sync date.
- [x] Every new field and model follows the CloudKit rules in CLAUDE.md (optional or defaulted, no unique attributes, no `.deny`).
- [x] `HealthStoreMigrationPlan` lists `[SchemaV2.self, SchemaV3.self]` with a custom V2 → V3 stage that gives every existing WeightEntry and FoodEntry a distinct UUID and marks existing weights as app-origin.
- [x] `HealthStoreContainer` puts `HealthSyncState` in its own `ModelConfiguration` with `cloudKitDatabase: .none` in every store configuration, while the other models keep their current configuration.
- [x] Tests (`swift test --package-path Packages/HealthStore`, run on CI): a V2 store with weights and entries migrates to V3 with distinct UUIDs and unchanged data; the sync-state configuration is not CloudKit-mirrored in the `.cloudKit` configuration.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
HealthStore stays free of SwiftUI/UIKit/AppKit/HealthKit imports. Top-level typealiases move to SchemaV3. CLAUDE.md: every schema change adds a VersionedSchema and lists it in the plan.

## Input Dependencies
None (plan 3's SchemaV2).

## Output Artifacts
SchemaV3 models used by tasks 4, 6, 8 and 9.

## Implementation Notes
<details>

- Copy `SchemaV2.swift` to `SchemaV3.swift`, rename the enum, bump `versionIdentifier` to `Schema.Version(3, 0, 0)`, add the fields, and move the `public typealias` lines to V3. Keep V2 intact (it's needed for migration).
- Defaults: `syncID: UUID = UUID()` gives each new row its own UUID, but a lightweight migration would give all migrated rows the same default; hence the custom stage: `MigrationStage.custom(fromVersion: SchemaV2.self, toVersion: SchemaV3.self, willMigrate: nil, didMigrate: { context in for each WeightEntry/FoodEntry set syncID = UUID(); save })`.
- Origin: store as `originRaw: String = "app"` with a computed enum, as plan 3 did for meal type.
- Tombstone `kind` values match task 1's (`weight`, `food`).
- Containers: `ModelContainer(for: schema, migrationPlan:, configurations: [mainConfig, syncStateConfig])` where `syncStateConfig = ModelConfiguration("SyncState", schema: Schema([SchemaV3.HealthSyncState.self]), url: <sibling file>, cloudKitDatabase: .none)` and the main configuration's schema excludes `HealthSyncState`. In-memory: both `isStoredInMemoryOnly: true`.
- Migration test: create a V2 container on a temp URL with `Schema(versionedSchema: SchemaV2.self)`, insert a weight and a meal with an entry, close it, reopen with the V3 schema and migration plan, and assert data and distinct UUIDs.
- Tests per the test philosophy: a few meaningful integration tests; don't test SwiftData itself.
</details>
