---
id: 2
group: "reference-data"
dependencies: [1]
status: "completed"
created: 2026-12-16
skills:
  - swift
  - data-generation
complexity_score: 5
execution_profile: "standard-implementation"
---
# Record measured volumes on reference portions

## Objective
Portions named only by a volume carry their millilitres in the bundled catalogue, set by the mappers through `PortionRules`, and the catalogue is regenerated.

## Skills Required
Swift, the reference food generator.

## Acceptance Criteria
- [ ] `PortionRules.milliliters(inName:usCustomary:)` returns ml for "250 ml", "15 ml", and with US units "1 cup", "0.5 cup", "1 fl oz", "1 tbsp", "1 tablespoon", "1 tsp", "1 teaspoon", "1 pint", "1 quart", "1 cup (8 fl oz)"; nil for "250 ml chopped", "1 cup, diced", "1 can (284 ml)", "amount to make 250ml", "Guideline amount per fl oz of beverage". Values rounded to 3 decimals.
- [ ] CNF (ml only), FDC and FNDDS (ml and US units) set `milliliters`.
- [ ] `ReferenceFood` portion coding reads 2 or 3 elements and writes 3 when ml is set.
- [ ] `swift run -c release ReferenceFoodsGenerator` regenerates `ReferenceFoods.json`; a comparison script shows only added volumes.
- [ ] A bundled test: CNF partly skimmed 2% milk offers ml and defaults to 100 ml; `swift test` passes.

## Technical Requirements
`Sources/ReferenceFoodSources/{PortionRules,CNFMapper,FDCMapper,FNDDSMapper}.swift`, `Sources/HealthCore/ReferenceFoods/ReferenceFood.swift`, generator tests.

## Input Dependencies
Task 1 for the bundled default test.

## Output Artifacts
Regenerated `ReferenceFoods.json`.

## Implementation Notes
<details>
Never hand-edit the JSON. Don't touch `ReferenceCatalogue` scoring (plan 67).
</details>
