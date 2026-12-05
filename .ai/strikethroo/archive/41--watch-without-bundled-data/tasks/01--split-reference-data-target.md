---
id: 1
group: "healthcore"
dependencies: []
status: "completed"
created: 2026-12-05
skills:
  - swift-package-manager
  - swift
complexity_score: 4
execution_profile: "standard-implementation"
---
# Split the bundled data into HealthCoreReferenceData

## Objective
Move HealthCore's three data files and the four members that load them into a new `HealthCoreReferenceData` target and library product, so HealthCore has no resources.

## Skills Required
swift-package-manager, swift

## Acceptance Criteria
- [x] `Package.swift` declares a `HealthCoreReferenceData` target (depends on `HealthCore`) and product, owning the three `.copy` resources; HealthCore's target has no `resources:`.
- [x] The three files are moved with `git mv` to `Sources/HealthCoreReferenceData/Resources/`.
- [x] `ReferenceCatalogue.bundled`/`loadBundled()` and `BarcodeCatalogue.bundled`/`bundledResources` live as extensions in the new target; `product`, `products` and `origin` lose their `= bundled` default.
- [x] The generator's default outputs and the ODbL copy's URL in `PinnedSources.swift` point at the new path.
- [x] `HealthCoreTests` and `ReferenceFoodSourcesTests` depend on the new target; the bundled-data tests import it.
- [x] `grep -rn "Bundle.module" Sources/HealthCore` prints nothing, and `swift test -Xswiftc -warnings-as-errors` passes on Linux, including `BundledCatalogueTests`, `BundledBarcodeFileTests` and `ReferenceCataloguePerformanceTests`.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftPM 6 targets, products and resources; Foundation only.

## Input Dependencies
None.

## Output Artifacts
The `HealthCoreReferenceData` product for HealthStore and the app.

## Implementation Notes
<details>
Move the members unchanged (same lazy `static let`, same "missing or corrupt is left out"). `loadBundled()` stays internal; the performance test uses `@testable import HealthCoreReferenceData`. The ODbL terms text is embedded in `Barcodes-CA.jsonl`'s header and `BundledBarcodeFileTests` compares it with `PinnedSources.openFoodFacts`, so changing the URL means regenerating that file with `ReferenceFoodsGenerator --barcodes` (never hand-edit it).
</details>
