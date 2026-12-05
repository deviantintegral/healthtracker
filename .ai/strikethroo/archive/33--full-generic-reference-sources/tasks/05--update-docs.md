---
id: 5
group: "docs"
dependencies: [2]
status: "completed"
created: 2026-12-04
skills:
  - technical-writing
complexity_score: 2
---
# Update the README and CLAUDE.md

## Objective
The docs describe the full catalogue and no longer mention subset rules.

## Skills Required
Technical writing.

## Acceptance Criteria
- [ ] README "Reference foods" gives the new count and size, says the whole of each source ships (including old manufacturer-supplied and branded rows, tagged with their source), and drops the "Left out" list.
- [ ] README "Regenerating" no longer mentions subset rules.
- [ ] CLAUDE.md's `ReferenceFoods.json` line no longer names `SubsetRules.swift`.
- [ ] `grep -rn SubsetRules README.md CLAUDE.md Packages` prints nothing.

## Technical Requirements
`README.md`, `CLAUDE.md`.

## Input Dependencies
Task 2's counts and size.

## Output Artifacts
Updated docs.

## Implementation Notes
<details>
Keep attribution and licences (CNF OGL-Canada, USDA CC0, CoFID OGL v3) unchanged and accurate.
</details>
