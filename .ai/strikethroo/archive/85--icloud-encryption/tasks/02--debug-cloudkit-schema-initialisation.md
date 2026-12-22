---
id: 2
group: "schema-initialisation"
dependencies: [1]
status: "completed"
created: 2026-12-22
skills:
  - core-data-cloudkit
  - swift
complexity_score: 5
execution_profile: "demanding"
---
# Debug launch argument that creates the CloudKit Development schema

## Objective
Let the user create every record type and field in the CloudKit Development schema with one Debug launch, and prove on a Mac without iCloud that the Core Data model it uses is encrypted.

## Skills Required
Core Data with CloudKit; Swift conditional compilation.

## Acceptance Criteria
- [x] `HealthStoreContainer.initializeCloudKitSchema(containerIdentifier:)` uses a throwaway store, unloads it and deletes its files.
- [x] A test expects the bridged Core Data model to have the same entities, attributes and relationships as `mainSchema`, with `allowsCloudEncryption` true on every attribute.
- [x] `-initialize-cloudkit-schema` runs it before the `ModelContainer` is built, only under `DEBUG && HEALTHTRACKER_CLOUDKIT`, never with `-ui-testing`, and logs the result.
- [x] `scripts/mac-vm/run.sh build` has no warnings, and a Debug build with `HEALTHTRACKER_CLOUDKIT=YES` compiles.

## Technical Requirements
`NSManagedObjectModel.makeManagedObjectModel(for:)`, `NSPersistentCloudKitContainer`, `os.Logger`.

## Input Dependencies
Task 1's `SchemaV16`.

## Output Artifacts
The launch argument that task 3 documents.

## Implementation Notes
<details>
<summary>Details</summary>

- Follow Apple's "Syncing model data across a person's devices": synchronous load, `initializeCloudKitSchema()`, remove the store, inside an autorelease pool.
- `NSAttributeDescription` also lists composite attributes; compare names with `Schema.Entity.attributes`.
- If the bridged model differs from `mainSchema` in a way that matters, stop and report.
- Test only the model: the CloudKit call needs a signed build and an account, so it goes in the manual-testing issue.
</details>
