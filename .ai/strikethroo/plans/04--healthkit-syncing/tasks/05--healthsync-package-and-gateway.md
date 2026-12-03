---
id: 5
group: "healthsync"
dependencies: [1, 2]
status: "completed"
created: 2026-12-03
skills:
  - healthkit
  - swift-concurrency
complexity_score: 6
complexity_notes: "The protocol, its fake and the HealthKit implementation are designed together so the fake mirrors real semantics (anchors, sync identifier replacement)."
---
# HealthSync package with the HealthKit gateway protocol, fake and real implementation

## Objective
Create the Apple-only `Packages/HealthSync` package with a gateway protocol over the HealthKit calls the engine needs, an in-memory fake for tests, and the HealthKit-backed implementation.

## Skills Required
HealthKit (authorization, anchored object and statistics collection queries, food correlations, sync identifier metadata, observer queries and background delivery), Swift concurrency.

## Acceptance Criteria
- [x] `Packages/HealthSync/Package.swift` (tools 6.0, iOS/macOS 27) depends on HealthCore and HealthStore and imports HealthKit and SwiftData only (no UI frameworks).
- [x] `HealthGateway` protocol: availability, authorization request and per-type status, anchored changes for body mass and food correlations (added + deleted, new anchor), daily Active Energy statistics since a date, save weight sample, save food correlation, delete by sync identifier, enable background delivery, and an observer stream.
- [x] `FakeHealthGateway` keeps samples in memory and replaces a sample when one with the same sync identifier and a higher version is saved, as HealthKit does.
- [x] `HealthKitGateway` implements the protocol; every save sets `HKMetadataKeySyncIdentifier` and `HKMetadataKeySyncVersion`.
- [ ] `swift build --package-path Packages/HealthSync` succeeds on CI (macOS); `grep -rn "HKMetadataKeySyncIdentifier" Packages/HealthSync` shows it on every save path.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Gateway value types reuse task 1/2's snapshots. Async/await wrappers over HealthKit callbacks; `Sendable` throughout.

## Input Dependencies
Tasks 1 and 2.

## Output Artifacts
`HealthGateway`, `FakeHealthGateway`, `HealthKitGateway` for tasks 6 and 8.

## Implementation Notes
<details>

- Types: body mass `HKQuantityType(.bodyMass)` in kg; Active Energy `.activeEnergyBurned` in kcal via `HKStatisticsCollectionQueryDescriptor` with `.cumulativeSum`, interval 1 day, anchored to the start of day in the current calendar.
- Anchored queries: `HKAnchoredObjectQueryDescriptor` with an optional `HKQueryAnchor`; return the anchor as `Data` via `NSKeyedArchiver` (secure coding) so HealthStore can persist it.
- Food: build `HKCorrelation(type: .food, start: date, end: date, objects: Set(samples), metadata: [HKMetadataKeyFoodType: name, HKMetadataKeySyncIdentifier: id, HKMetadataKeySyncVersion: version])`; each sample `HKQuantitySample` with the nutrient's `HKQuantityTypeIdentifier(rawValue:)` and unit (`.kilocalorie()`, `.gram()`, `.gramUnit(with: .milli)`, `.gramUnit(with: .micro)`), carrying the same sync identifier with a suffix of the nutrient so each sample is unique.
- Delete by sync identifier: `HKQuery.predicateForObjects(withMetadataKey: HKMetadataKeySyncIdentifier, allowedValues: [id])` then `deleteObjects(of:predicate:)` for the correlation and each dietary type.
- Mark own samples: the snapshot's `syncIdentifier` comes from metadata; the engine uses task 1's parser.
- Background delivery: `enableBackgroundDelivery(for:frequency:)` (`.immediate` for body mass, `.hourly` for Active Energy) and `HKObserverQuery`; expose the observer as an `AsyncStream` whose elements carry a completion handler the engine calls after its run.
- macOS: HealthKit is importable; `HKHealthStore.isHealthDataAvailable()` is false there, so the gateway reports unavailable.
</details>
