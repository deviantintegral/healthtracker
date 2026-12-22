---
id: 1
group: "encrypted-schema"
dependencies: []
status: "completed"
created: 2026-12-22
skills:
  - swiftdata
  - swift-testing
complexity_score: 5
complexity_notes: "Mechanical copy, but the V15/V16 version checksum and .externalStorage with encryption are only known once run on a Mac."
execution_profile: "demanding"
---
# SchemaV16 with every synced attribute encrypted

## Objective
Mark every main-store attribute `.allowsCloudEncryption` in a new `SchemaV16`, migrate V15 stores to it, and make a test fail when a synced attribute isn't encrypted.

## Skills Required
SwiftData schema versioning and migration; Swift Testing.

## Acceptance Criteria
- [x] `SchemaV16` is the current schema; `HealthStoreMigrationPlan` lists it with a lightweight V15 → V16 stage; `SchemaV15` is frozen (no typealiases).
- [x] The guard test passes over `HealthStoreContainer.mainSchema`, and fails naming the model and attribute when one `.allowsCloudEncryption` is removed (checked by hand on a Mac VM, then restored).
- [x] The V15 → V16 migration test keeps a row of every main-store model, the relationships, a photo and the device-local store.
- [x] `scripts/mac-vm/run.sh packages HealthStore` passes.
- [x] `grep -c "@Attribute(.*allowsCloudEncryption" SchemaV16.swift` equals the guard test's attribute count.

## Technical Requirements
`@Attribute(.allowsCloudEncryption)`; `@Attribute(.externalStorage, .allowsCloudEncryption)` for photos. Relationships and `HealthSyncState` unchanged. Names, types and defaults unchanged.

## Input Dependencies
None.

## Output Artifacts
`SchemaV16.swift`, used by the schema initialisation in task 2.

## Implementation Notes
<details>
<summary>Details</summary>

- Copy `SchemaV15.swift`; annotate stored, non-relationship properties. Move the typealiases; update `HealthStoreContainer`.
- If SwiftData reports duplicate version checksums, add a `hashModifier` to one V16 attribute and record why. Never drop encryption to get past a problem; if SwiftData rejects it with `.externalStorage`, stop and report.
- Tests: write a few, mostly integration. Follow `MigrationTests`' existing pattern.
</details>
