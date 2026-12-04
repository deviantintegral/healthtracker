---
id: 1
group: "healthcore-format"
dependencies: []
status: "completed"
created: 2026-12-03
skills:
  - swift-codable
complexity_score: 5
---
# Backup document format and tolerant codec

## Objective
Define the versioned `healthtracker-backup` JSON document as Foundation-only value types in HealthCore, with an encoder (stable key order, pretty-printed, ISO 8601 UTC dates) and a tolerant decoder that reports the file's format version and whether it is newer than the app's.

## Skills Required
Swift Codable with custom, lenient decoding.

## Acceptance Criteria
- [ ] `HealthBackup` (marker `healthtracker-backup`, `formatVersion` 1, `exportedAt`, `appVersion`, and arrays of foods, meals with nested entries, weights, calorie goals and daily activity) mirrors every stored field of the SchemaV3 synced models, reusing `LabelBasis`, `ServingSize`, `NutrientValues` and `EntryAmount`.
- [ ] Only the marker, the version and the record arrays are required; every record field decodes leniently (missing or undecodable values become `nil`), and unknown keys are ignored.
- [ ] Decoding returns the document, the file's format version and `isNewerThanApp`; non-JSON and marker-less files throw distinct typed errors.
- [ ] A committed version-1 fixture decodes to the expected document, and the round trip, missing-field, unknown-field, newer-version and wrong-file cases are tested.
- [ ] `cd Packages/HealthCore && swift test` exits 0.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Foundation only (no SwiftUI, SwiftData or HealthKit). Dates encode as ISO 8601 with fractional seconds in UTC and decode with or without fractional seconds. A document summary (record counts, export date, app version) is provided for the restore confirmation.

## Input Dependencies
None.

## Output Artifacts
`Packages/HealthCore/Sources/HealthCore/Backup/` types and codec; fixture under `Packages/HealthCore/Tests/HealthCoreTests/Fixtures/`.

## Implementation Notes
<details>

- Test philosophy: write a few tests, mostly integration. Test custom logic, data transformations, edge cases and error conditions; don't test framework behaviour, trivial getters or static configuration. Combine related scenarios.
- Food entries refer to foods by a file-local `id` string (`foodID`), generated at export time.
- Plan 4's `syncID`, `healthSyncVersion`, weight `origin`, `healthSourceName` and `healthSampleUUID` are separate optional fields. Plan 5's thumbnail and later plans' fields are added as new optional fields without bumping `formatVersion`.
- Keep enum-like model values (meal type, weight origin) as strings in the file so a newer value still decodes.
- Use `.sortedKeys` and `.prettyPrinted`; decode dates through a custom strategy.
- Resources in a SwiftPM test target need `resources: [.copy("Fixtures")]` and `Bundle.module`.
</details>
