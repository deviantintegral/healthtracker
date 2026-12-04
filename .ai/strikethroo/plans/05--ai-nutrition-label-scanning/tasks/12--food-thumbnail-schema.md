---
id: 12
group: "healthstore"
dependencies: [6, 9, 11]
status: "pending"
created: 2026-12-03
skills:
  - swiftdata
  - swiftui
complexity_score: 5
---
# Food thumbnail: new schema version, stored front image, Foods list thumbnails

**Blocked until plan 4 (#23) merges; then rebase on main and add SchemaV4 after SchemaV3.**

## Objective
Store the scanned product front on the Food as a downscaled thumbnail, synced as a CloudKit asset, and show thumbnails in the Foods list.

## Skills Required
swiftdata, swiftui.

## Acceptance Criteria
- [ ] `SchemaV4` (after plan 4's `SchemaV3`) adds `@Attribute(.externalStorage) var thumbnailData: Data?` to `Food`, CloudKit-safe (optional, additive), listed in `HealthStoreMigrationPlan` with a lightweight stage from V3; type aliases point to V4.
- [ ] Saving a scan stores the front image downscaled to a longest side of about 512 px as JPEG (in HealthStore or LabelScanning, not UI code); the panel image is dropped.
- [ ] The Foods list shows the thumbnail where present.
- [ ] HealthStore tests cover the migration from V3 with a Food and the thumbnail round trip; the scan UI test (task 9) asserts the saved Food shows a thumbnail.
- [ ] README privacy text says only the front thumbnail is kept and synced.
- [ ] CI passes.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftData `VersionedSchema`, `MigrationStage.lightweight`, CoreGraphics/ImageIO downscaling.

## Input Dependencies
Plan 4's `SchemaV3` on `main`; tasks 6, 9 and 11.

## Output Artifacts
Food thumbnails.

## Implementation Notes
<details>
Test philosophy, "write a few tests, mostly integration": test custom logic, critical transformations and edge cases; skip trivial getters and framework behaviour; combine related scenarios.

- Follow CLAUDE.md: keep old schema versions, add a migration stage, no `@Attribute(.unique)`.
- Until this lands, the scan review keeps the front image in memory only.
</details>
