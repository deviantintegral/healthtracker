---
id: 2
group: "schema-generator"
dependencies: [1]
status: "completed"
created: 2026-12-26
skills:
  - swiftdata
  - core-data
complexity_score: 5
execution_profile: "demanding"
---
# Generator, committed schema file and the up-to-date test

## Objective
Describe the synced store's Core Data model as `CloudKitModel`, write the schema file from it with a documented command, commit the file, and fail a HealthStore test when the file is out of date.

## Skills Required
SwiftData and Core Data models, on a Mac VM.

## Acceptance Criteria
- [x] `Packages/HealthStore/CloudKitSchema.ckdb` is committed, generated from the newest schema, never written by hand.
- [x] `swift run --package-path Packages/HealthStore CloudKitSchemaGenerator` writes that file on a Mac, and `… CloudKitSchemaGenerator --print` writes it to standard output between two marker lines, so it can be captured from a Mac VM.
- [x] A test in `HealthStoreTests` fails when the committed file differs from the generator's output, with a message that names the command. Proved on a Mac VM: it passes, then fails with a scratch stored property on a synced model, and after regenerating the file has that field as an encrypted type. The scratch change is discarded.
- [x] `HealthStore` itself doesn't link `CloudKitSchema`, so the app's code is unchanged apart from access levels.
- [x] An attribute type or relationship the generator can't derive (many-to-many, an inherited entity, a type not in `CloudKitModel`) throws an error that names it.
- [x] `swift run CloudKitSchemaTool check ../HealthStore/CloudKitSchema.ckdb` in `Packages/HealthCore` exits 0.
- [x] `scripts/mac-vm/run.sh packages HealthStore` passes (warnings are errors there).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Task 1's `CloudKitSchema` product. macOS 27. The Mac VMs aren't signed in to iCloud; nothing here needs it.

## Input Dependencies
Task 1.

## Output Artifacts
`Packages/HealthStore/CloudKitSchema.ckdb` (task 3 reads it), the generator command (task 4 documents it).

## Implementation Notes
<details>

Read `AGENTS.md` ("Schema and storage", "Mac VMs") and the plan's "The generator".

- In `Packages/HealthStore/Package.swift` add a target `CloudKitSchemaRendering` (depends on `HealthStore` and HealthCore's `CloudKitSchema` product), an executable target `CloudKitSchemaGenerator` that depends on it, and let `HealthStoreTests` depend on it. Don't add them to the `HealthStore` product.
- `HealthStoreContainer.mainManagedObjectModel()` in `CloudKitSchema.swift` becomes `package`. Its error enum may need `package` too. Don't create a second place that names `SchemaV17`.
- Read the `NSManagedObjectModel`: skip transient attributes; map `attributeType`; `allowsCloudEncryption`; relationships with `isToMany == false` are fields; a to-many relationship is skipped when its inverse is to-one and throws when both are to-many or there is no inverse. Expected to-one fields: RecipeIngredient recipe and food, FoodEntry food and meal, PendingScan food. There are 92 attributes in 12 entities, and SwiftData gives string, data, integer, double, boolean, date and UUID.
- Header lines in the file: that it is generated, the command, and that CloudKit's Development environment is imported from it.
- The file sits at the package root, not under `Sources/`, so SwiftPM doesn't warn about an unhandled file. Find it with `#filePath` in the generator and the test.
- From Linux: `scripts/mac-vm/run.sh` syncs one way, so capture with `scripts/mac-vm/run.sh sh swift run --package-path Packages/HealthStore CloudKitSchemaGenerator --print` and cut between the markers with `sed`. Put the exact, tested pipeline in the generator's header comment and in the test's failure message (or refer to `docs/development.md`, which task 4 writes). `sh CMD…` runs its arguments as a command, not a shell string. `sh` takes the whole guest, so use `run.sh packages HealthStore --filter …` for tests.
- If the Mac VM is off (status 75), stop and report it: the file can't be generated without a Mac.
- Never `git stash`. Revert the scratch property with `git checkout -- <file>` only on files whose other changes you have committed or saved.
- Test the up-to-date rule and the unsupported cases. `CloudEncryptionTests` already covers encryption.
</details>
