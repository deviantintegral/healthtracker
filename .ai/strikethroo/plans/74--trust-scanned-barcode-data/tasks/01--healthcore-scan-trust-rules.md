---
id: 1
group: "core-rules"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swift
  - swift-testing
complexity_score: 4
execution_profile: "standard-implementation"
---
# HealthCore rules: name casing, large changes, clearing, flagged fields

## Objective
Add the Linux-tested rules plan 74 needs ("HealthCore rules"): re-casing all-caps product names, case-insensitive `BarcodeCatalogue.origin`, the 20 % large-change threshold on `LabelCorrection`, the "clears by itself" rule, and the distinct flagged fields for the review form's summary.

## Skills Required
Swift (Foundation only) and Swift Testing.

## Acceptance Criteria
- [x] `ProductNameCasing.display(_:)` in `Sources/HealthCore/Barcodes/`: text with letters and no lower-case letter is title-cased word by word ("PEANUT BUTTER" → "Peanut Butter", "CAFÉ" → "Café", "WHOLE-WHEAT" → "Whole-Wheat"); words containing a digit are lowered whole ("1.5KG" → "1.5kg"); mixed-case text ("ONLY PEANUTS Kraft") and empty or whitespace text are returned unchanged.
- [x] `BarcodeCatalogue.origin(of:named:region:in:)` matches names case-insensitively, so "Peanut Butter" finds the product published as "PEANUT BUTTER"; the fallback to the first product is unchanged.
- [x] `LabelCorrection.largeChangeThreshold = 0.2` and `NutrientDifference.isLargeChange`: true only when both values are known and `abs(scanned - current) > 0.2 × max(abs(current), abs(scanned))`. 600 → 781 kcal is large; 600 → 640 is not; nil on either side is not.
- [x] `LabelCorrection.clearsByItself` (documented as To Review's rule) is true exactly when `isEmpty`.
- [x] A helper beside `LabelFlag` returns the distinct flagged `LabelField`s in form order (name, brand, basis, serving weight, nutrients table, then nutrients in `Nutrient` order); repeated flags on one field give one entry.
- [x] `cd Packages/HealthCore && swift test` passes with no new warnings.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Foundation only; no SwiftUI or SwiftData. Public API with doc comments explaining why.

## Input Dependencies
None.

## Output Artifacts
`ProductNameCasing`, `LabelCorrection.isLargeChange`/`clearsByItself`, the flagged-fields helper, for tasks 2, 3, 6, 7 and 8.

## Implementation Notes
<details>
- Files: `Packages/HealthCore/Sources/HealthCore/Barcodes/BarcodeCatalogue.swift` (`origin`, near line 462), `Barcodes/LabelCorrection.swift`, `LabelScanning/LabelChecks.swift` (`LabelField`, `LabelFlag`). Put `ProductNameCasing` in a new `Barcodes/ProductNameCasing.swift`.
- Casing: split on whitespace keeping separators; within a word, capitalise the first letter after the start or after a hyphen/apostrophe-less boundary as you see fit, lower the rest. Use `String.lowercased()`/`uppercased()` on Characters so accents work. Decide "has no lower-case letter" with `Character.isLowercase`, and require at least one `isLetter`.
- `origin`: compare with `caseInsensitiveCompare(_:) == .orderedSame` (or compare both lowercased).
- Tests go in `Packages/HealthCore/Tests/HealthCoreTests/` beside the existing barcode and label correction tests (find them with `ls Tests/HealthCoreTests | grep -i -e barcode -e correction -e label`).

Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases and error conditions in core functionality; do not test framework behaviour, trivial getters/setters or static configuration. Combine related scenarios into one test where it reads well. Use Swift Testing (`@Test`, `#expect`).
</details>
