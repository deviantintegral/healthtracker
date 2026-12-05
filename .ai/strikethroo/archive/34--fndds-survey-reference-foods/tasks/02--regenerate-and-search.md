---
id: 2
group: "catalogue"
dependencies: [1]
status: "completed"
created: 2026-12-05
skills:
  - swift
complexity_score: 5
complexity_notes: "Regeneration is mechanical; the ranking check may need a search change because no FNDDS name says 'stir fry'."
---
# Regenerate the catalogue and check dish searches

## Objective
Regenerate `ReferenceFoods.json` with FNDDS, extend `BundledCatalogueTests` with the FNDDS count, spot values and dish-query ranking tests ("chicken stir fry", "cheeseburger", "latte"), and re-measure load and search times.

## Skills Required
Swift (generator run, search ranking, Swift Testing).

## Acceptance Criteria
- [ ] The generator reports 5,431 of 5,432 FNDDS rows and a second run is byte-identical (`git diff --exit-code`).
- [ ] `BundledCatalogueTests` checks the FNDDS count and three FNDDS spot rows whose values a script read from `surveyDownload.json`.
- [ ] "chicken stir fry" returns an FNDDS row in the US and in Canada; "cheeseburger" and "latte" lead with FNDDS rows in the US.
- [ ] Plan 33's staple ranking tests still pass, or any change is explained.
- [ ] `swift test` in `Packages/HealthCore` passes; size and timings before and after are recorded.

## Technical Requirements
`ReferenceFoods.json`, `BundledCatalogueTests.swift`, `ReferenceCatalogue.swift` if ranking needs it, `ReferenceCataloguePerformanceTests.swift` comments.

## Input Dependencies
Task 1.

## Output Artifacts
The regenerated catalogue and IDs the UI test uses.

## Implementation Notes
<details>
Run the generator with `--cache` pointing at a directory whose `ReferenceFoodsGenerator/` holds symlinks to `~/data/healthtracker-food-dumps`. No FNDDS description contains "stir fry"; the WWEIA category "Stir-fry and soy-based sauce mixtures" does. If the query finds nothing, match FNDDS category words at a new lowest quality, so name matches keep their order.

Test philosophy: write a few tests, mostly integration. Test custom logic and critical paths; don't test framework behaviour or trivial code.
</details>
