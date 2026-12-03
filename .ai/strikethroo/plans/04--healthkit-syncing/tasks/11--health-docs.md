---
id: 11
group: "docs"
dependencies: [7, 9]
status: "pending"
created: 2026-12-03
skills:
  - technical-writing
complexity_score: 2
---
# Document Health integration, the device checklist and conventions

## Objective
Add a README "Health integration" section with the manual on-device checklist, and add the plan's HealthKit conventions to CLAUDE.md.

## Skills Required
Technical writing.

## Acceptance Criteria
- [ ] README "Health integration": what is read and written, which devices, permissions, the background-delivery flag (if task 7 added one) and the personal-team finding.
- [ ] The checklist covers connect, backfill, weight add both ways, app-weight edit and delete both ways, deleting a Health-sourced weight in Health, food write, edit and delete, and background updates, and says it has not been run.
- [ ] CLAUDE.md: HealthKit code only in HealthSync; every Health write has a sync identifier and version; sync decisions live in HealthCore's rules; Health-origin weights are read-only in the UI; imported samples are upserted by sample UUID; anchors are device-local.
- [ ] Code names in the docs match the code (`grep` each named type).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Markdown only.

## Input Dependencies
Tasks 7 and 9.

## Output Artifacts
Updated README.md and CLAUDE.md.

## Implementation Notes
<details>
Keep statements matched to code names; say what is unverified.
</details>
