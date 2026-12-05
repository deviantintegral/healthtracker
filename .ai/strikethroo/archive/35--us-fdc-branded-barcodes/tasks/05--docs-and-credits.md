---
id: 5
group: "docs"
dependencies: [3]
status: "completed"
created: 2026-12-05
skills:
  - technical-writing
complexity_score: 2
---
# README and CLAUDE.md

## Objective
Document US coverage, the lookup order, the FDC Branded credit and licence, and regeneration; add the CLAUDE.md rules.

## Skills Required
technical-writing

## Acceptance Criteria
- [ ] README's Barcodes section describes both files and the region order; "Data sources and licences" lists Branded Foods (CC0); regenerating describes `--region US`.
- [ ] CLAUDE.md says the lookup order lives in HealthCore's `BarcodeCatalogue` and `Barcodes-US.bin` is generated, never edited by hand.
- [ ] `grep -n "Barcodes-US" README.md CLAUDE.md` finds both.

## Technical Requirements
README.md, CLAUDE.md.

## Input Dependencies
Task 3's counts and size.

## Output Artifacts
Docs.

## Implementation Notes
<details>
Keep the README's existing voice: short, plain sentences.
</details>
