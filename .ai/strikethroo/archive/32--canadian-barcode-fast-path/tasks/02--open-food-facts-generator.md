---
id: 2
group: "generator"
dependencies: [1]
status: "completed"
created: 2026-12-05
skills:
  - swift
  - data-pipelines
complexity_score: 6
---
# Open Food Facts Canada generator and bundled file

## Objective
Generate a reproducible Canadian Open Food Facts barcode file (top 25k by unique scans, flagged rows dropped) from a pinned dump, credit it under ODbL, and commit it as a separate HealthCore resource.

## Skills Required
swift, data-pipelines

## Acceptance Criteria
- [ ] The rules (Canada, not obsolete, kcal per 100 g, no data-quality errors, a valid non-restricted GTIN, top 25,000 by unique_scans_n with ties broken by code) are pure functions tested on fixture rows on Linux.
- [ ] Running the generator twice from the cached pin reproduces the committed file byte for byte (`git diff --exit-code`).
- [ ] The credit (Open Food Facts contributors, ODbL 1.0, DbCL, a link, no endorsement) is in the file header and `PinnedSources`.
- [ ] Five known Canadian barcodes spot-check against the dump.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`Packages/HealthCore/Sources/ReferenceFoodSources`, `ReferenceFoodsGenerator` (a new mode), an extraction script for the Parquet dump, and `Sources/HealthCore/Resources`.

## Input Dependencies
Task 1's file format.

## Output Artifacts
The committed Canadian barcode file and its generator.

## Implementation Notes
<details>

Complexity 6: two skills (the Parquet extraction and the Swift mapping). The pin is a Hugging Face dataset revision of openfoodfacts/product-database `food.parquet` with its SHA-256. The Parquet file is read by an extraction script (DuckDB through `uv`, generator-time only, MIT) into a cached JSONL of Canadian rows; every rule and mapping is in Swift. Flag DuckDB as a generator-only tool in the PR. OFF nutriment values are float32: keep their shortest float text.

Test philosophy (copied from task generation): write a few tests, mostly integration. Test custom business logic, critical workflows, data transformations, edge cases in core functionality and integration points. Don't test framework behaviour, trivial getters/setters, static configuration or simple CRUD.
</details>
