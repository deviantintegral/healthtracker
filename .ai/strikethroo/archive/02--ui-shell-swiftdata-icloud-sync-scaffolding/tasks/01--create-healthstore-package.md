---
id: 1
group: "storage"
dependencies: []
status: "completed"
created: 2026-12-03
skills:
  - swiftdata
  - swift-testing
complexity_score: 5
---
# Create the HealthStore package (schema v1, migration plan, container factory)

## Objective
Add `Packages/HealthStore`, an Apple-only SwiftPM package that owns the SwiftData schema, migration plan and `ModelContainer` creation for in-memory, local and CloudKit store configurations, with tests.

## Skills Required
swiftdata (VersionedSchema, SchemaMigrationPlan, ModelConfiguration), swift-testing.

## Acceptance Criteria
- [ ] `Packages/HealthStore/Package.swift` declares platforms iOS 27 / macOS 27, library `HealthStore`, test target `HealthStoreTests`, and a local path dependency on `../HealthCore`. No `url:` dependencies.
- [ ] `grep -rnE 'import (SwiftUI|UIKit|AppKit)' Packages/HealthStore` prints nothing.
- [ ] `SchemaV1` (a `VersionedSchema`, version 1.0.0) contains one model, `ProbeRecord`, documented as temporary and following the CloudKit rules (no unique attributes, every property defaulted or optional).
- [ ] `HealthStoreMigrationPlan` lists `SchemaV1` and has no stages.
- [ ] A single factory builds a `ModelContainer` for `.inMemory`, `.local(url:)` and `.cloudKit(containerIdentifier:url:)`; local uses `cloudKitDatabase: .none`, CloudKit uses `.private(id)`.
- [ ] Swift Testing tests cover: in-memory and temporary-directory local containers (including reopening a local store); insert, fetch and delete of probe records; undo and redo of an insert through the context's undo manager; the CloudKit `ModelConfiguration` targets `iCloud.ca.furrypaws.healthtracker` (configuration only, no CloudKit container built).
- [ ] Tests pass on CI (`swift test --package-path Packages/HealthStore` on the macOS runner). They cannot run on Linux; SwiftData is Apple-only.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Swift tools 6.0, Swift 6 language mode.
- Public API:
  - `public enum StoreConfiguration: Sendable, Equatable { case inMemory; case local(url: URL? = nil); case cloudKit(containerIdentifier: String, url: URL? = nil) }`
  - `public enum HealthStoreContainer { public static let cloudKitContainerIdentifier = "iCloud.ca.furrypaws.healthtracker"; public static func modelConfiguration(for: StoreConfiguration) -> ModelConfiguration; public static func make(_ configuration: StoreConfiguration) throws -> ModelContainer }`
  - `make` uses `Schema(versionedSchema: SchemaV1.self)` and `migrationPlan: HealthStoreMigrationPlan.self`.
  - `public typealias ProbeRecord = SchemaV1.ProbeRecord`.
- `ProbeRecord`: `var createdAt: Date = Date.now`, `var label: String = ""`, an initializer taking both.

## Input Dependencies
None. `Packages/HealthCore` already exists.

## Output Artifacts
The `HealthStore` library, used by the app (tasks 3 and 4) and by CI (task 5).

## Implementation Notes
<details>
Test philosophy, "write a few tests, mostly integration":
- Write tests for custom business logic, critical workflows and data transformations, edge cases, integration points.
- Do not test framework functionality, trivial getters/setters or static configuration.
- Combine related scenarios; favour critical-path coverage over per-method unit tests.

1. Layout: `Packages/HealthStore/Package.swift`, `Sources/HealthStore/{SchemaV1.swift,MigrationPlan.swift,HealthStoreContainer.swift}`, `Tests/HealthStoreTests/HealthStoreContainerTests.swift`.
2. Declare `.package(path: "../HealthCore")` and add `HealthCore` to the target's dependencies (the plan's architecture), even before sources use it.
3. `modelConfiguration(for:)`: `.inMemory` → `isStoredInMemoryOnly: true, cloudKitDatabase: .none`; `.local(url)` → `url:` when given, else default location, `cloudKitDatabase: .none`; `.cloudKit(id, url)` → same with `.private(id)`. Assert the identifier through `ModelConfiguration.cloudKitContainerIdentifier`.
4. Undo test: in-memory container, `ModelContext(container)` with `undoManager = UndoManager()`, insert, save, undo → count 0, redo → count 1. Group explicitly if needed. Mark tests `@MainActor` if required.
5. Local test: unique temp directory, insert + save, open a second container at the same URL, fetch the record back, then remove the directory.
6. You can't compile this on Linux; CI is the compiler.
</details>
