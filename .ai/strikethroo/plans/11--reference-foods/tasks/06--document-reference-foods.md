---
id: 6
group: "docs"
dependencies: [2, 3]
status: "pending"
created: 2026-12-04
skills:
  - technical-writing
complexity_score: 2
---
# Document reference foods, data licences and the rules

## Objective
Document what ships, the data sources and licences, how to regenerate the catalogue, the sync checklist item, and the CLAUDE.md rules.

## Skills Required
Technical writing.

## Acceptance Criteria
- [ ] README: "Reference foods", "Data sources and licences" (separate from the code licence), regeneration steps and the two-device checklist item.
- [ ] CLAUDE.md: `ReferenceFoodStore` is the only writer of copies; Help > Food Data Sources is a recorded shortcut exception; `ReferenceFoods.json` is generated, never hand-edited; CNF values aren't modified; new data sources need a licence check.
- [ ] `docs/backup-format.md` lists `referenceID`.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Markdown only.

## Input Dependencies
Tasks 2 and 3.

## Output Artifacts
Updated README.md, CLAUDE.md and docs.

## Implementation Notes
<details>

- Keep the data licences separate from the GPL code licence.
</details>
