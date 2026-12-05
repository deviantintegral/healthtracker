---
id: 1
group: "healthcore"
dependencies: []
status: "completed"
created: 2026-12-05
skills:
  - swift
  - swift-testing
complexity_score: 5
---
# Barcode rules in HealthCore

## Objective
Add Foundation-only barcode logic to HealthCore: GTIN normalisation and check digits, the bundled barcode file's format and lookup, the scan-versus-food comparison that lists corrections worth offering, and a Codable stored scan result.

## Skills Required
swift, swift-testing

## Acceptance Criteria
- [ ] `GTIN` normalises UPC-A, UPC-E (given the symbology), EAN-8, EAN-13 and GTIN-14 to 14 digits, returns nil for a bad check digit or another length, and marks restricted-circulation prefixes as not looked up.
- [ ] `BarcodeCatalogue` decodes the generated file's header and finds one product by GTIN without decoding every record.
- [ ] `LabelCorrection.differences` lists nutrient, basis and serving differences between a food and a scanned label, using `DuplicateMatcher`'s per-100 g tolerances.
- [ ] `cd Packages/HealthCore && swift test` passes with the new tests.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`Packages/HealthCore/Sources/HealthCore/Barcodes/`. Foundation only (builds and tests on Linux).

## Input Dependencies
None.

## Output Artifacts
GTIN, BarcodeProduct, BarcodeCatalogue(File), BarcodeSourceInfo, LabelCorrection and StoredScanResult, used by tasks 2, 3 and 5-7.

## Implementation Notes
<details>

One JSON line per product sorted by GTIN, short keys as in ReferenceFoods.json. The lookup indexes line offsets once and decodes only the matched line. Keep the types general for plan 35 (a US FDC Branded file): each file carries its region and source credit, and the bundled catalogues are a list searched region first.

Test philosophy (copied from task generation): write a few tests, mostly integration. Test custom business logic, critical workflows, data transformations, edge cases in core functionality and integration points. Don't test framework behaviour, trivial getters/setters, static configuration or simple CRUD.
</details>
