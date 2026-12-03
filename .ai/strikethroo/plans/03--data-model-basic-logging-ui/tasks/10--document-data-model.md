---
id: 10
group: "docs"
dependencies: [4, 8]
status: "completed"
created: 2026-12-03
skills:
  - technical-writing
complexity_score: 2
---
# Document the data model and new conventions

## Objective
Add a "Data model" section to README.md, update the two-device sync checklist, and add the plan's conventions to CLAUDE.md.

## Skills Required
technical-writing.

## Acceptance Criteria
- [x] README "Data model" section: entities, snapshot behaviour, computed (never stored) totals, the remaining-calories formula, unit preferences per device.
- [x] Two-device checklist uses real data (add a Food, log it, check it appears with nutrient fields intact on the other device) instead of probe records.
- [x] CLAUDE.md: V1→V2 replacement was a one-time exception; nutrition maths in HealthCore, totals never stored; add nutrients by extending the catalogue; upsert helpers are the only way to write per-day records.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Markdown only.

## Input Dependencies
Tasks 04, 08.

## Output Artifacts
Updated docs.

## Implementation Notes
<details>
Keep statements matched to code names.
</details>
