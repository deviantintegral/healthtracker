---
id: 3
group: "generator"
dependencies: [2]
status: "completed"
created: 2026-12-05
skills:
  - data-processing
complexity_score: 3
---
# Generate and check the bundled US barcode file

## Objective
Commit the generated `Barcodes-US.bin`, bundle it, and check it as the app loads it.

## Skills Required
data-processing

## Acceptance Criteria
- [ ] Two generator runs give byte-identical files; the GTIN count and size are recorded.
- [ ] A script compares five random GTINs with `branded_food.csv` and `food_nutrient.csv`.
- [ ] `BundledBarcodeFileTests` checks the US header credit, index order, sampled integrity and spot products; `swift test` passes.

## Technical Requirements
`Package.swift` resources; ReferenceFoodSourcesTests.

## Input Dependencies
Task 2's generator.

## Output Artifacts
`Packages/HealthCore/Sources/HealthCore/Resources/Barcodes-US.bin`.

## Implementation Notes
<details>
Run with `--zip` pointing at the cached download. Commit directly (no Git LFS): CI clones the repo on every run, and LFS bandwidth on a public repo is limited. Tests: a few meaningful checks, mostly integration, per the test philosophy.
</details>
