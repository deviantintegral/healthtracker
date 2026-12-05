---
id: 9
group: "docs"
dependencies: [2, 3]
status: "completed"
created: 2026-12-05
skills:
  - technical-writing
complexity_score: 3
---
# CLAUDE.md, README and Food Data Sources credit

## Objective
Replace CLAUDE.md's 'No barcode or UPC features' with the barcode rules, mention the new generated file, update the README (scanning, barcodes, privacy of stored panel photos, data sources and licences, regenerating, backup) and show the Open Food Facts credit in Food Data Sources.

## Skills Required
technical-writing

## Acceptance Criteria
- [ ] `grep -rn 'No barcode' CLAUDE.md README.md` returns nothing.
- [ ] The README's privacy text mentions stored panel photos and their deletion on review.
- [ ] Food Data Sources lists Open Food Facts under ODbL.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
CLAUDE.md, README.md, HealthTracker/Foods/ReferenceFoods.swift.

## Input Dependencies
Tasks 2 and 3.

## Output Artifacts
Documentation and credits.

## Implementation Notes
<details>

Don't widen the CLAUDE.md rule beyond the plan's Documentation section.

Test philosophy (copied from task generation): write a few tests, mostly integration. Test custom business logic, critical workflows, data transformations, edge cases in core functionality and integration points. Don't test framework behaviour, trivial getters/setters, static configuration or simple CRUD.
</details>
