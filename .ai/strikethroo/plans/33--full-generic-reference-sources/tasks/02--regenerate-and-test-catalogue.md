---
id: 2
group: "catalogue"
dependencies: [1]
status: "completed"
created: 2026-12-04
skills:
  - swift
complexity_score: 4
---
# Regenerate the catalogue and update its tests

## Objective
Regenerate `ReferenceFoods.json` with every row, replace the subset assertions with per-source counts, and add a load and search budget test.

## Skills Required
Swift (generator run, Swift Testing).

## Acceptance Criteria
- [ ] `swift run -c release ReferenceFoodsGenerator` writes the new file, and a second run leaves the file unchanged (`git diff --exit-code` clean).
- [ ] `BundledCatalogueTests` checks the per-dataset counts the generator printed, and no longer references subset rules.
- [ ] Spot tests show five previously excluded rows (a CNF manufacturer row, a USDA fast food, a CoFID "weighed with" row, a beer, a breakfast cereal) with values copied from the source files.
- [ ] A test loads the bundled catalogue and runs typical searches within a time budget.
- [ ] `swift test` in `Packages/HealthCore` passes. Record the catalogue size before (4,784,032 bytes) and after.

## Technical Requirements
`Packages/HealthCore/Sources/HealthCore/Resources/ReferenceFoods.json`, `Tests/ReferenceFoodSourcesTests/BundledCatalogueTests.swift`, a timing test in the HealthCore tests.

## Input Dependencies
Task 1's mappers.

## Output Artifacts
The regenerated catalogue, used by tasks 3 to 5.

## Implementation Notes
<details>
Run the generator with `--cache` pointing at a directory whose `ReferenceFoodsGenerator/` holds the pinned files (symlinks to `~/data/healthtracker-food-dumps`, named by each pin's URL last path component). Read spot values for previously excluded rows straight from the unzipped source files with a short script, never from the generated JSON. The timing budget must be generous enough not to flake on CI runners but catch an order-of-magnitude slowdown; measure first on Linux and on a Mac VM.

Test philosophy: write a few tests, mostly integration. Test custom logic and critical paths; don't test framework behaviour or trivial code.
</details>
