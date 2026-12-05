---
id: 2
group: "generator"
dependencies: [1]
status: "completed"
created: 2026-12-05
skills:
  - swift
  - data-processing
complexity_score: 5
---
# FDC Branded mapper and generator mode

## Objective
Generate `Barcodes-US.bin` reproducibly from the pinned FDC Branded CSV zip: one row per normalised GTIN (latest `available_date`, then highest `fdc_id`), mapped with the existing FDC nutrient mapping.

## Skills Required
swift, data-processing

## Acceptance Criteria
- [ ] `PinnedSources.fdcBrandedFile` pins the October 2026 CSV zip by SHA-256; `PinnedSources.fdcBranded` credits it (CC0, USDA).
- [ ] A streaming CSV reader parses the 1.5 GB `food_nutrient.csv` without loading it whole (reads `unzip -p` output in chunks).
- [ ] `FDCBrandedMapper` fixture tests cover: latest row wins (date, then fdc_id), GTIN normalisation (leading zeros, hyphens, bad check digits, in-store codes dropped), brand fallback, g/ml basis from the serving unit (GRM, MLT), serving and package names, nutrients through `FDCMapper`'s mapping, rows without a name or energy dropped.
- [ ] `swift run -c release ReferenceFoodsGenerator --barcodes --region US` writes the file and prints counts.

## Technical Requirements
ReferenceFoodSources and ReferenceFoodsGenerator targets. Generator-only; not in CI.

## Input Dependencies
Task 1's `BarcodeFileWriter.writeBlocks`.

## Output Artifacts
`FDCBrandedMapper.swift`, `CSVStream.swift`, generator mode, pins.

## Implementation Notes
<details>
Read order: nutrient.csv (id → number, unit), branded_food.csv (best row per GTIN), food.csv (descriptions for the kept fdc_ids), food_nutrient.csv (values for kept fdc_ids and mapped nutrient ids). Values as published (no IU conversions). Tests: a few fixture-driven tests, mostly integration, per the test philosophy.
</details>
