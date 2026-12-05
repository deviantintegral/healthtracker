---
id: 3
group: "healthintents"
dependencies: [1]
status: "completed"
created: 2026-12-04
skills:
  - app-intents
  - swiftdata
complexity_score: 6
complexity_notes: "Package scaffolding, entities and the Spotlight indexer share the entity identity scheme, so they are one task; the intents are task 4."
---
# HealthIntents package: entities, queries, write helpers and Spotlight indexing

## Objective
Create `Packages/HealthIntents` (AppIntents and CoreSpotlight, no UI frameworks or HealthKit) with `FoodEntity`, `FoodEntryEntity` and `WeightEntryEntity`, their queries, the shared dependency the app registers, and `SpotlightIndexer`; add the HealthStore helpers the intents write through.

## Skills Required
App Intents entities and queries; SwiftData.

## Acceptance Criteria
- [x] `Packages/HealthIntents/Package.swift` follows `LabelScanning`'s layout (iOS 27, macOS 27, depends on HealthCore and HealthStore, a test target) and conforms a type to `AppIntentsPackage`.
- [x] Entity IDs are the model's `PersistentIdentifier` encoded as a string; a test round-trips one through a saved in-memory store.
- [x] `FoodEntity` and `FoodEntryEntity` are `IndexedEntity`s; `FoodEntity`'s string query ranks with `SpokenFoodMatcher.ranked`; `FoodEntryEntity`'s suggested entities are today's entries, newest first; `WeightEntryEntity` is not indexed and shows its origin.
- [x] HealthStore gains `FoodEntry.log(_:into:in:)` (snapshots via `FoodEntry.make` and inserts into a target meal, creating it if needed) and `WeightEntry.log(kilograms:at:in:)`, so HealthIntents never calls `context.insert`/`context.delete` itself.
- [x] `SpotlightIndexer` indexes and removes Foods and food entries, and reindexes everything when its stored index version changes; a save-notification handler maps inserted, updated and deleted identifiers to index and remove calls.
- [x] `grep -rE "import (SwiftUI|UIKit|AppKit|HealthKit)" Packages/HealthIntents` prints nothing.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
AppIntents, CoreSpotlight, SwiftData through HealthStore. Swift 6 language mode. API names come from WWDC26 notes and are checked by CI's macOS compile.

## Input Dependencies
Task 1's `SpokenFoodMatcher` and `SpokenFoodCandidate`.

## Output Artifacts
The package, entities, `HealthIntentsEnvironment` dependency and `SpotlightIndexer`, used by task 4's intents and task 5's app wiring.

## Implementation Notes
<details>

- `HealthIntentsEnvironment` (final class, `Sendable`): the `ModelContainer`, a `@Sendable` closure for the user's `SiriAnswers.Units`, and a `@MainActor @Sendable (String) -> Void` that opens New Food prefilled. The app registers it with `AppDependencyManager.shared.add(dependency:)`; intents read it with `@Dependency`.
- Entity identity: `EntityID.string(for: PersistentIdentifier)` (JSON-encoded, base64url) and `EntityID.identifier(from: String)`.
- Indexer: `indexAppEntities` / `deleteAppEntities(identifiedBy:ofType:)` on `CSSearchableIndex.default()`; a `UserDefaults` integer version; `reindexAll(in:)` deletes the app's entities and indexes every Food and entry.
- Health-origin weights stay read-only: `WeightEntryEntity` exposes `isFromHealth`.
- Tests (in this task only the identity round trip and the HealthStore helpers): test philosophy — "write a few tests, mostly integration"; test custom logic and critical paths, not framework behaviour.
</details>
