---
id: 1
group: "sources"
dependencies: []
status: "completed"
created: 2026-12-05
skills:
  - swift
complexity_score: 4
---
# Add the FNDDS dataset, pin, credit and mapper

## Objective
Add `ReferenceDataset.fdcSurvey` (under the `.fdc` source), pin `FoodData_Central_survey_food_json_2024-10-31.zip`, credit it in the FDC `ReferenceSourceInfo`, and map its Survey Foods to reference foods with IDs `fndds:<foodCode>`.

## Skills Required
Swift (HealthCore value types, the generator's mappers, Swift Testing).

## Acceptance Criteria
- [ ] `ReferenceDataset.fdcSurvey` exists, its source is `.fdc`, its tag is "USDA Survey"; `ReferenceFood.source(ofID: "fndds:…")` is `.fdc`.
- [ ] `PinnedSources.fdcSurvey` pins the URL, release ("October 2024") and SHA-256 `dfb06ae7…3eb`; the FDC credit lists it in its files, version and attribution.
- [ ] `FNDDSMapper` maps `foodCode`, `description`, the WWEIA category, nutrients through the FDC nutrient mapping, and portions with a gram weight above 0 named by `portionDescription`, dropping "Quantity not specified" portions and `PortionRules.isDroppedPortion` names. A row without energy maps to `nil`.
- [ ] The generator maps FNDDS and lists skipped rows.
- [ ] The app shows "USDA Survey" as the tag, "USDA FoodData Central, Survey (FNDDS)" as the name, and "… · food code <code>" in the Source row.
- [ ] Fixture tests (a mixed dish, a drink, "Milk, human") pass: `swift test --filter SourceMapperTests` in `Packages/HealthCore`.

## Technical Requirements
`ReferenceFood.swift`, `PinnedSources.swift`, a new `FNDDSMapper.swift`, `FDCMapper.swift` (share the nutrient mapping), `ReferenceFoodsGenerator/main.swift`, `HealthTracker/Foods/ReferenceFoods.swift`, a fixture under `Tests/ReferenceFoodSourcesTests/Fixtures/fdc/`.

## Input Dependencies
Plan 33's generator (on main).

## Output Artifacts
The mapper and pin used by task 2.

## Implementation Notes
<details>
FNDDS portions all have `measureUnit` "undetermined" and a numeric `modifier` code, so the FDC portion naming doesn't apply: use `portionDescription` as the name. Keep source order, skip duplicates by name. The fixture is three rows copied from `surveyDownload.json`, trimmed to the nutrients the mapping reads.

Test philosophy: write a few tests, mostly integration. Test custom logic and critical paths; don't test framework behaviour or trivial code.
</details>
