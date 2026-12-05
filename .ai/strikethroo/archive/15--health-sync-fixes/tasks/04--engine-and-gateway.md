---
id: 4
group: "engine"
dependencies: [2, 3]
status: "completed"
created: 2026-12-04
skills:
  - healthkit
  - swift-testing
complexity_score: 5
---
# Engine and gateways: clean up leftovers and prune after an invalid anchor

## Objective
Wire the new rules into `HealthSyncEngine`, add a per-type food sample deletion to `HealthGateway`, extend `FakeHealthGateway` (per-nutrient samples, share and read access controls), cover both fixes with engine tests and document them in the README.

## Skills Required
HealthKit sync semantics; Swift Testing against the fake gateway.

## Acceptance Criteria
- [ ] Deleting or editing a food while a remembered dietary type is off records a leftover; on the first pass with the type back, the stale sample is deleted and an edited entry is rewritten with the current value. A never-allowed type creates no leftover. A failed per-type deletion keeps the leftover and is reported in `failedHealthDeletions`.
- [ ] After `invalidAnchor`, an imported weight whose sample is gone is removed and the others stay; with weight reading off nothing is removed; a first pass with no anchor removes nothing.
- [ ] `HealthKitGateway` implements the per-type deletion with the same predicate as `deleteObjects`.
- [ ] README: Apple Health section sentences and an on-device checklist step.
- [ ] `swift test --package-path Packages/HealthSync` passes on the Mac VM.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`Packages/HealthSync/Sources/HealthSync/*`, `Packages/HealthSync/Tests/HealthSyncTests/*`, `README.md`.

## Input Dependencies
Tasks 2 and 3.

## Output Artifacts
The finished fixes.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration. Engine scenarios through the fake gateway, not per-method unit tests, no tests for trivial getters, simple CRUD or third-party functionality.

- Remember allowed types and record or clear leftovers in the deletions section (saved there). After a successful per-type deletion, bump the entry's `healthSyncVersion` when it is already written at its version, so the writes section rewrites it above Health's version. The bump is saved with the leftover's removal, so an interrupted pass still rewrites.
- Writes record leftovers for every revoked type.
- `importWeights` uses `reconcileFullImport` only in its `invalidAnchor` fallback.
</details>
