---
id: 2
group: "data"
dependencies: [1]
status: "completed"
created: 2026-12-04
skills:
  - swift
  - data-processing
complexity_score: 7
complexity_notes: "Three source formats, but each mapper is a pure function with fixture tests; the generator is a thin download-and-write shell."
---
# Source mappers, subset rules, generator and the committed catalogue

## Objective
Map USDA FoodData Central (Foundation Foods and SR Legacy), CNF 2026 and CoFID 2021 rows into reference foods with committed subset rules, add the `ReferenceFoodsGenerator` executable that fetches pinned, hash-checked files, and commit the generated `ReferenceFoods.json`.

## Skills Required
Swift parsing (CSV, JSON, spreadsheet XML); food composition data.

## Acceptance Criteria
- [x] Mapper tests on committed fixture excerpts cover nutrient codes, units, energy fallback (1008 → 2048 → 2047), "Tr"/"N", portions (RACC and 100 g dropped) and the subset rules (groups, brands, "weighed with").
- [x] The generator downloads pinned URLs, checks SHA-256, prints per-source, per-group counts and writes the resource deterministically; re-running reproduces it byte for byte.
- [x] A resource test checks headers, unique IDs, names, energy, known nutrient keys, no excluded groups or deny-listed brands, the expected staples and spot values against the source rows.
- [x] `swift test` in `Packages/HealthCore` passes on Linux.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Foundation only, plus `FoundationNetworking`/`FoundationXML` where needed and the system `unzip`. No new dependencies. Values are written as published (shortest round-trip decimal), never rounded or merged.

## Input Dependencies
Task 1's types and file format.

## Output Artifacts
`Packages/HealthCore/Sources/HealthCore/Resources/ReferenceFoods.json`.

## Implementation Notes
<details>

- Mapping and parsing live in a `ReferenceFoodSources` library target inside the HealthCore package; the executable only downloads, verifies, unzips and writes.
- Test philosophy: write a few tests, mostly integration. Fixture excerpts, not full files.
</details>
