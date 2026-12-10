---
id: 1
group: "healthcore-rules"
dependencies: []
status: "completed"
created: 2026-12-09
skills:
  - swift
  - swift-testing
complexity_score: 4
execution_profile: "standard-implementation"
---
# Add a serving/package kind to ServingSize and set it at its HealthCore sources

## Objective
Give `ServingSize` an optional `kind` (serving or package) so the amount screen can label presets. Set it wherever HealthCore makes sizes, and leave existing JSON unchanged when the kind is absent.

## Skills Required
Swift (Codable value types in a Foundation-only package) and Swift Testing on Linux.

## Acceptance Criteria
- [ ] `ServingSize` has `public var kind: ServingSize.Kind?`, where `enum Kind: String, Codable, Hashable, Sendable { case serving, package }`. It defaults to `nil` in `init`.
- [ ] Encoding a `ServingSize` whose `kind` is `nil` gives exactly the same JSON keys as before (`name`, `grams`, `milliliters`). With a kind, it adds `"kind": "serving"` or `"kind": "package"`. Old JSON without `kind` decodes with `nil`.
- [ ] `BarcodeProduct.servingSizes` returns the label serving with `kind = .serving` and the package with `kind = .package`. The compact `Barcodes-*.bin` encoding doesn't change: kinds are applied when building `servingSizes`, not stored in the file.
- [ ] `RecipeCalculator`'s recipe serving and `LabelBasisParser`'s parsed basis serving have `kind = .serving`.
- [ ] `LabelCorrection.applied` keeps the `kind` of every size it carries over, both the food's old sizes and the new scanned ones.
- [ ] `cd Packages/HealthCore && swift test` passes. New tests cover:
  - a JSON round trip with and without a kind, with the version-1 and version-2 backup fixtures still passing;
  - barcode kinds;
  - `LabelCorrection` keeping kinds.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Files: `Packages/HealthCore/Sources/HealthCore/Nutrition/Serving.swift`, `Barcodes/BarcodeCatalogue.swift`, `Recipes/RecipeCalculator.swift`, `LabelScanning/LabelBasisParser.swift`, `Barcodes/LabelCorrection.swift`, and tests under `Packages/HealthCore/Tests/HealthCoreTests/`.
- `ServingSize` is `Hashable`, so adding `kind` changes equality. Grep `ServingSize` and `servingSizes ==` across `Packages` and `HealthTracker` for code that compares or dedupes sizes by value, and make sure nothing breaks because it expected equality without a kind. Deduping by `name` is fine.
- No SwiftData schema change: sizes are stored as JSON.

## Input Dependencies
None.

## Output Artifacts
`ServingSize.kind`, and the kinds set on barcode, recipe, scanned and corrected sizes. Task 2 uses them for presets and the default amount, and task 4 for the food form.

## Implementation Notes
<details>
<summary>Guidance</summary>

- Keep the synthesized Codable if you can. Swift's synthesized `encode` uses `encodeIfPresent` for optionals, so a `nil` kind is left out automatically. Check this with a test that encodes `ServingSize(name: "1 cup", grams: 30)` and checks its key set.
- `BarcodeProduct` has `serving` and `package` properties. Change `servingSizes` to map them and set their kinds. Don't change its custom compact Codable for the `.bin` file.
- `LabelCorrection.applied` builds `servings` from `kept + newServingSizes(...)` and dedupes them by name. Make sure each kept or new size keeps its kind (it will if values are copied whole), and that the scanned basis serving is `.serving`. Add a test.
- Test philosophy: write a few tests, mostly integration. Test custom logic, critical paths and edge cases. Don't test framework behaviour, trivial getters and setters, or static configuration. Combine related scenarios in one test where natural.
- Follow PRE_TASK_EXECUTION (RED → GREEN → REFACTOR) for the tests above.
- Run `cd Packages/HealthCore && swift test` and read the result before you mark the task done. Don't commit: the orchestrator commits each phase.
</details>
