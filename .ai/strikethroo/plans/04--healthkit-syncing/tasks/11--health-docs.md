---
id: 11
group: "docs"
dependencies: [7, 9]
status: "completed"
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
- [x] README "Health integration": what is read and written, which devices, permissions, the background-delivery flag (if task 7 added one) and the personal-team finding.
- [x] The checklist covers connect, backfill, weight add both ways, app-weight edit and delete both ways, deleting a Health-sourced weight in Health, food write, edit and delete, and background updates, and says it has not been run.
- [x] CLAUDE.md: HealthKit code only in HealthSync; every Health write has a sync identifier and version; sync decisions live in HealthCore's rules; Health-origin weights are read-only in the UI; imported samples are upserted by sample UUID; anchors are device-local.
- [x] Code names in the docs match the code (`grep` each named type).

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

## Execution Notes (2026-12-03)

- **No new test**: Markdown only, so the TDD hook doesn't apply.
- **README**: new "Health integration" section (what is read and written, read-only Health weights, sync identifiers, devices, permissions, triggers, entitlements and the personal-team finding, code map, CI limits, and a 14-step on-device checklist marked as not run). Fixed the stale `SchemaV2` references to `SchemaV3`, added `PendingHealthDeletion`, `HealthSyncState` and the sync fields to the data model, and added HealthSync and `Health/` to the overview and layout. There is no background-delivery build flag (task 7), so none is documented.
- **CLAUDE.md**: an Apple Health convention group (HealthKit only in HealthSync and `#if os(iOS)` imports, reconcilers own decisions, sync identifier and version on every write, HealthStore edit/delete helpers, read-only Health weights, `WeightEntry.upsertFromHealth` by sample UUID, device-local anchors) and the HealthSync test command.
- **Names checked**: every type and helper named in both files was grepped in `Packages/` and `HealthTracker/`, and the UI strings quoted ("Delete in the Health app", "No data from Health", "Writing turned off in Health", "Connect Apple Health") match the views.
