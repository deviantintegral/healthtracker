---
id: 1
group: "generator"
dependencies: []
status: "completed"
created: 2026-12-04
skills:
  - swift
complexity_score: 4
---
# Remove the row subset rules

## Objective
Every source row the mappers can express ships: delete the row rules, keep the portion rule next to the mappers, and report skipped rows in the generator's output.

## Skills Required
Swift (ReferenceFoodSources target and its Swift Testing tests).

## Acceptance Criteria
- [ ] `SubsetRules.swift` is deleted; no `SubsetRules` reference remains in `Packages/HealthCore`.
- [ ] `isDroppedPortion` lives with the mappers' portion code (a `PortionRules` enum in `ReferenceFoodSources`), with its tests kept.
- [ ] `FDCMapper`, `CNFMapper` and `CoFIDMapper` skip a row only when it can't be expressed (no energy, missing name or code, duplicate CoFID code), and the generator prints how many rows each source skipped.
- [ ] `SourceMapperTests` expect the previously excluded fixture rows (candy, brand, beer, baby food, CNF manufacturer row, branded cereal) to ship.
- [ ] `swift test --filter SourceMapperTests` in `Packages/HealthCore` passes.

## Technical Requirements
`Packages/HealthCore/Sources/ReferenceFoodSources/*Mapper.swift`, `Sources/ReferenceFoodsGenerator/main.swift`, `Tests/ReferenceFoodSourcesTests/SourceMapperTests.swift`.

## Input Dependencies
None.

## Output Artifacts
Mappers without row rules, used by task 2 to regenerate the catalogue.

## Implementation Notes
<details>
Remove the `includesFDC`, `includesCNF` and `includesCoFID` guards from the mappers. Keep `values[.energy] != nil`. For the skipped-row report, the generator compares the number of source rows with the number mapped per dataset (FDC: decoded foods vs mapped; CNF: Food_Name rows vs mapped; CoFID: proximates rows after headers vs mapped). Update the fixture expectations to the new IDs, reading the fixture files to list them in order.
</details>
