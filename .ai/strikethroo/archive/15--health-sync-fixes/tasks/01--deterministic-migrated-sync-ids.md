---
id: 1
group: "migration"
dependencies: []
status: "completed"
created: 2026-12-04
skills:
  - swiftdata
  - swift-testing
complexity_score: 4
---
# Deterministic sync identifiers in the V2→V3 migration (#46)

## Objective
Make `HealthStoreMigrationPlan.migrateV2toV3` give each pre-Health `WeightEntry` and `FoodEntry` a `syncID` derived from values every device shares, so two devices migrating the same rows pick the same identifiers.

## Skills Required
SwiftData migration stages; Swift Testing on macOS.

## Acceptance Criteria
- [ ] A name-based UUID (version 5, RFC 9562) helper in HealthStore uses CryptoKit's `Insecure.SHA1` and matches the RFC's `www.example.com` / DNS-namespace vector.
- [ ] The V2→V3 stage derives food entry IDs from `createdAt` (rounded to whole milliseconds) and `name`, and weight IDs from `timestamp` (rounded) and `kilograms`, numbering identical rows in turn.
- [ ] A new HealthStore test migrates the same V2 data in two stores (the second with millisecond-rounded dates, both with two identical weights) and gets the same set of `syncID`s, every row distinct.
- [ ] `v2StoreMigratesToV3WithDistinctSyncIDsAndUnchangedData` still passes: `swift test --package-path Packages/HealthStore --filter MigrationTests` on the Mac VM.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`Packages/HealthStore/Sources/HealthStore/MigrationPlan.swift`, a new `MigrationSyncID.swift` beside it, `Packages/HealthStore/Tests/HealthStoreTests/MigrationTests.swift`. CryptoKit is an Apple system framework (no package dependency). HealthCore is not touched.

## Input Dependencies
None.

## Output Artifacts
Deterministic migration; the helper is internal to HealthStore.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration. Test custom logic and edge cases (identical rows, rounded dates), not framework behaviour. Do not write tests for trivial getters, simple CRUD or third-party functionality.

- UUIDv5: SHA-1 over namespace bytes + UTF-8 name; take 16 bytes; byte 6 = (b & 0x0F) | 0x50; byte 8 = (b & 0x3F) | 0x80.
- Canonical strings: `"food|<ms>|<name>"`, `"weight|<ms>|<kilograms description>"`; ms = `Int64((date.timeIntervalSince1970 * 1000).rounded())`. Append `|<n>` where n counts earlier rows with the same string. Sort rows inside a group by secondary values (weight note, food amount) so numbering is as stable as possible; identical rows are interchangeable anyway.
- Weights stay `origin = .app`.
</details>
