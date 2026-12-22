---
id: 85
summary: "Encrypt every synced SwiftData attribute in iCloud with CloudKit's encrypted fields (SchemaV16), and add a Debug launch argument that creates the encrypted CloudKit Development schema for checking before plan 84 deploys it"
created: 2026-12-19
---

# Plan: iCloud Encryption

## Original Work Order

> Encrypting the data makes sense to me. Let's do that as a new plan?

(Said in reply to App Review Guideline 5.1.3(ii), "Apps … may not store personal health information in iCloud", raised while planning TestFlight distribution in plan 84. The intent is to encrypt the app's synced data in iCloud.)

## Plan Clarifications

| Question | Answer |
| --- | --- |
| Is backwards compatibility needed for existing local stores? | User: **yes**. Add `SchemaV16` with a lightweight `V15 → V16` stage, keeping every old version as CLAUDE.md requires. If V15 and V16 turn out to have the same version checksum, the implementer uses SwiftData's `hashModifier` (see Risks). |
| When is this plan executed, given there's no paid Apple Developer account? | User: **now**. The local migration and the schema test that checks every main-store attribute is encrypted are verified on the Mac VMs and CI. The CloudKit end-to-end checks go into a GitHub issue labelled `manual testing`, which must pass before plan 84 deploys the schema to Production. |
| What happens if a user resets their iCloud Keychain? | User: **rely on SwiftData's mirroring and document it**. Test it by hand once the account exists, and open an issue if the data isn't uploaded again. No recovery code. |
| Is encryption mentioned in the app's UI? | User: **docs only** (README and `docs/`). No claim in the app yet. |
| What about App Review Guideline 5.1.3(ii)? | User: **proceed**, and record it as an open risk to settle with Apple (an App Review consultation) before any external TestFlight or App Store submission. |
| Does this plan change plan 84? | User: **no**. A separate refinement of plan 84 adds the "plan 85 before the schema deploy" prerequisite. This plan doesn't edit plan 84. |
| How is the encrypted schema checked before it reaches Production? | User (decided in plan 84's refinement): **this plan adds a Debug-only launch argument** that runs CloudKit schema initialisation once, creating every record type and field in the Development schema. The user then checks in CloudKit Console that every field exists with an encrypted type. Plan 84's setup guide runs it before deploying to Production. |
| Which attributes are encrypted? | Every attribute of every main-store model (the models that mirror to CloudKit). Relationships can't be encrypted. The device-local `HealthSyncState` never mirrors and is unchanged. This follows from the work order ("encrypt the app's synced data") and the research below: no attribute is needed in a server-side query or index. |

## Executive Summary

HealthTracker syncs its SwiftData store to the user's private CloudKit database when iCloud sync is built in (`HEALTHTRACKER_CLOUDKIT`). Today every value would sit in CloudKit as an ordinary field, which Apple's servers can read. This plan marks every synced attribute with SwiftData's `@Attribute(.allowsCloudEncryption)`. CloudKit then stores each value in an encrypted field, with keys in the user's iCloud Keychain. Food, nutrients, meals, weights, goals, the profile, Active Energy and scan data become unreadable to anyone but the user's own devices. Photos are already encrypted CloudKit assets.

The timing matters. Apple only allows encryption on attributes that are new to the CloudKit schema, and an attribute's encryption can't change after it's promoted to Production. No HealthTracker build has ever synced (there's no paid account), so no CloudKit schema exists yet and every attribute still counts as new. Plan 84 will create and deploy that schema, so this plan has to land first. Then the first schema anyone deploys is the encrypted one, with no renames, no new fields and no CloudKit reset.

On the device, nothing changes in how data is stored or queried: encryption applies only to the CloudKit copy. A new `SchemaV16` with a lightweight migration carries existing local stores forward, and a schema test stops any future attribute from skipping encryption. A Debug-only launch argument creates the encrypted Development schema, so the user can check it in CloudKit Console before plan 84 deploys it to Production.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| `SchemaV15` attributes are plain; with iCloud on, CloudKit would store them in readable fields. | `SchemaV16` marks every main-store attribute `.allowsCloudEncryption`; CloudKit stores them as encrypted fields. | Keep personal health data unreadable on Apple's servers (Guideline 5.1.3(ii) concern). |
| Stores open as `SchemaV15`. | `HealthStoreMigrationPlan` lists `SchemaV16` with a lightweight `V15 → V16` stage; `HealthStoreContainer` builds `SchemaV16`. | Existing local data must survive (CLAUDE.md: every schema change adds a `VersionedSchema`). |
| Nothing stops a new attribute from being added unencrypted. | A HealthStore test fails if any main-store attribute isn't encrypted, both in SwiftData's `Schema` and in the Core Data model built from it. | Once the schema is deployed to Production, an unencrypted attribute can never be made encrypted. |
| SwiftData creates the CloudKit schema lazily, as records sync. | A Debug launch argument runs `initializeCloudKitSchema()` once, creating every record type and field in the Development environment. | The user can check every field is encrypted in CloudKit Console before plan 84 deploys to Production. |
| README and CLAUDE.md say nothing about encryption. | They describe it, the keychain-reset behaviour, the new rule for attributes and the schema initialisation step. | Future schema changes must keep the rule. Users and reviewers need the facts. |

### Background

**Apple's rules (researched 2026-12-19)**
- SwiftData's `Schema.Attribute.Option.allowsCloudEncryption` (iOS 17, macOS 14, watchOS 10) maps to Core Data's `NSAttributeDescription.allowsCloudEncryption`.
- Core Data's documentation says: "Only use this property with new attributes. Core Data doesn't support encrypting attributes that already exist in your CloudKit schema, or attributes that represent relationships between entities." It also says: "Attributes can't change their encryption state after you promote them to your production CloudKit schema."
- CloudKit's "Encrypting User Data" says encrypted fields can't be indexed, and existing unencrypted fields can't be converted. `CKAsset`s are always encrypted, with their asset key in an encrypted field, so the user's iCloud Keychain protects them.
- If the user resets their iCloud Keychain, CloudKit can't decrypt the data. It returns `zoneNotFound` with `CKErrorUserDidResetEncryptedDataKey`, and the app has to delete, recreate and upload the zone again from local data. SwiftData mirroring (`NSPersistentCloudKitContainer`) is expected to do this itself, but that hasn't been confirmed.
- SwiftData has no schema-initialisation API. Apple's article "Syncing model data across a person's devices" builds a Core Data `NSPersistentCloudKitContainer` with `NSManagedObjectModel.makeManagedObjectModel(for:)`, calls `initializeCloudKitSchema()` in a `DEBUG` build, and unloads the store before creating the `ModelContainer`.

**What stays readable:** record types (`CD_Food` and so on), record names, CloudKit's own created and modified times, and relationship references between records. These show the shape of the data and when it changes, but none of its values.

**Local behaviour is unchanged:** the SQLite store keeps plain columns. Local predicates and sorts (on `timestamp`, `day`, `syncID`, `barcode`, `referenceID` and others) keep working. The app runs no CloudKit queries: mirroring fetches by zone changes, so the lack of indexes doesn't matter.

**Main-store models and their attributes** (as listed in `BackupTests.theBackupCoversEveryStoredProperty`; relationships excluded):
- `Food`: name, brand, notes, labelBasisData, servingSizesData, nutrientsData, createdAt, modifiedAt, thumbnailData, panelPhotoData, isFavorite, recipeServings, recipeCookedWeightGrams, incompleteNutrientsData, referenceID, barcode, rating, recipeMethod, recipeSourceURL.
- `RecipeIngredient`: amountData, position, name, brand, basisData, servingSizesData, nutrientsData, incompleteNutrientsData, createdAt.
- `Meal`: timestamp, timeZoneIdentifier, mealTypeRaw, note.
- `FoodEntry`: amountData, name, brand, basisData, servingSizesData, labelNutrientsData, incompleteNutrientsData, createdAt, syncID, healthSyncVersion, isQuickCalories.
- `WeightEntry`: timestamp, kilograms, note, syncID, healthSyncVersion, originRaw, healthSourceName, healthSampleUUID.
- `CalorieGoal`: effectiveFrom, timeZoneIdentifier, kilocalories, createdAt, sourceRaw.
- `DailyActivity`: day, timeZoneIdentifier, activeKilocalories, updatedAt.
- `PendingHealthDeletion`: syncIdentifier, kindRaw, createdAt.
- `PendingScan`: createdAt, modifiedAt, deviceID, barcode, isCorrection, frontPhotoData, panelPhotoData, stateRaw, resultData.
- `WeightGoal`: goalKilograms, startKilograms, targetDay, timeZoneIdentifier, createdAt, updatedAt.
- `UserProfile`: birthDate, sexRaw, heightCentimetres, createdAt, updatedAt.

**Relationships, which can't be encrypted:** `Food.entries`, `Food.ingredients`, `Food.usedIn`, `Food.pendingScans`, `RecipeIngredient.recipe`, `RecipeIngredient.food`, `Meal.entries`, `FoodEntry.food`, `FoodEntry.meal`, `PendingScan.food`.

**Out of scope:**
- iCloud key-value storage (`PreferenceMirror`) holds only the weight and energy units, which aren't health data, and key-value storage has no encryption option.
- Backups a user saves to iCloud Drive are their own choice of location.
- Apple Watch: it keeps no store.

## Architectural Approach

```mermaid
flowchart TD
  V15[SchemaV15 store on device] -- lightweight stage --> V16[SchemaV16: every main-store attribute .allowsCloudEncryption]
  V16 --> Local[(Local SQLite: plain columns, queries unchanged)]
  V16 -- SwiftData mirroring --> CK[(CloudKit private DB: encrypted fields, keys in iCloud Keychain)]
  Arg[Debug launch argument] --> Init[Core Data NSPersistentCloudKitContainer over the main-store model: initializeCloudKitSchema]
  Init --> Dev[(CloudKit Development schema)]
  Dev -- user checks in Console, then plan 84 deploys --> Prod[(Production schema)]
  Test[HealthStore schema test] -. fails if any attribute unencrypted .-> V16
```

### SchemaV16 and migration
**Objective**: Mark every synced attribute for CloudKit encryption without losing local data.

Add `SchemaV16.swift` as a copy of `SchemaV15`:
- Every attribute of every main-store model gets `.allowsCloudEncryption`. Attributes that already have options keep them, for example `@Attribute(.externalStorage, .allowsCloudEncryption)`.
- Relationships stay unchanged, and so does the device-local `HealthSyncState`.
- Attribute names, types, defaults and model names stay exactly the same, so the backup, undo and recipe-share mappings need no change.
- Typealiases and model references move to `SchemaV16`, as earlier versions did. `HealthStoreContainer` builds `SchemaV16` (`schema`, `mainSchema`, `syncStateSchema`).
- `HealthStoreMigrationPlan` lists `SchemaV16` and adds a lightweight `migrateV15toV16` stage. Its doc comment says the change only marks attributes for CloudKit encryption, so local data is untouched.
- `SchemaV16`'s doc comment records why: Guideline 5.1.3(ii), and the fact that no CloudKit schema existed before this version.

If SwiftData reports duplicate version checksums for V15 and V16, the encryption flag doesn't change the model hash. The implementer then adds a `hashModifier` to one attribute in V16, records why in the doc comment, and keeps the lightweight stage.

### Encryption guard test
**Objective**: Make it impossible to add an unencrypted synced attribute by accident.

A HealthStore test, run in the macOS packages job, walks `HealthStoreContainer.mainSchema`'s entities and expects every attribute's options to include `.allowsCloudEncryption`. A failure names the attribute and model.

A second check builds the Core Data model the schema-initialisation path uses (`NSManagedObjectModel.makeManagedObjectModel(for:)` over the main-store models). It expects `allowsCloudEncryption == true` on every `NSAttributeDescription`, so the bridge to Core Data is proven without iCloud.

A migration test in `MigrationTests` follows the existing pattern:
- create an on-disk V15 store with a row in each main-store model, including a food with a thumbnail;
- open it with the current container;
- check that values, relationships and the device-local store survive.

### Debug schema initialisation
**Objective**: Let the user create the full encrypted Development schema on demand, to check it in CloudKit Console before plan 84 deploys to Production.

- **HealthStore helper:** `HealthStoreContainer.initializeCloudKitSchema(containerIdentifier:)` imports Core Data, which HealthStore may do because it's Apple-only and not UI. It builds the main-store Core Data model from SwiftData and points an `NSPersistentCloudKitContainer` at a throwaway store file in a temporary directory, with `NSPersistentCloudKitContainerOptions` for the iCloud container. It loads the store synchronously and calls `initializeCloudKitSchema()`. Then it removes the store and deletes the temporary files. Using a throwaway store keeps the user's real store out of it and avoids two stacks mirroring the same file. The implementer confirms this against Apple's guidance; if Apple requires the real store, the helper runs before the `ModelContainer` is created, as in Apple's example.
- **App:** a launch argument, `-initialize-cloudkit-schema`, is read in `AppStore`. It's compiled only when both `DEBUG` and `HEALTHTRACKER_CLOUDKIT` are set, runs the helper once before the app's `ModelContainer` is built, logs the result with `os.Logger`, and carries on launching normally. It's ignored under `-ui-testing`. Release builds don't compile it, and nothing is stored, so it runs only on launches that pass the argument.
- **No UI:** there is no menu command or setting. Like Sample Data, this is a developer tool outside the app's features, and it gets a recorded exception in CLAUDE.md beside Sample Data's.

Only signed CloudKit builds can run the helper, so CI and the Mac VMs only build it: the default build doesn't compile the app side, and the HealthStore helper compiles everywhere. Its real run is a step in the manual-testing issue.

### Documentation and manual-testing issue
**Objective**: Record the rule, its limits and the checks that need a paid account.

- **Docs:** README, CLAUDE.md and `docs/` changes (see Documentation).
- **Issue:** open one GitHub issue labelled `manual testing`, titled for checking iCloud encryption before the Production schema deploy. It lists:
  - run a Debug CloudKit build with `-initialize-cloudkit-schema`, then check in CloudKit Console (Development) that every main-store record type exists and every non-relationship field shows an "Encrypted …" type, apart from asset fields, which CloudKit always encrypts;
  - run the README two-device sync checklist and confirm data syncs;
  - reset the test account's iCloud Keychain (or follow Apple's documented reset path), then confirm the app uploads its local data again. If it doesn't, open a bug issue;
  - only then let plan 84 deploy the schema to Production.

  The PR body links the issue with `Refs: #N`.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Duplicate version checksum**: if `.allowsCloudEncryption` isn't part of the model's version hash, V15 and V16 look identical and SwiftData refuses the migration plan.
    - **Mitigation**: the migration test shows this on the Mac VM. The fallback is a `hashModifier` on one V16 attribute, documented in the schema's comment.
- **SwiftData mirroring and encrypted fields end to end**: Apple documents the option, but whether SwiftData's mirroring writes, reads and syncs encrypted fields correctly hasn't been confirmed for this app.
    - **Mitigation**: the Core Data model test proves the flag reaches Core Data. The manual-testing issue checks CloudKit Console and two-device sync before Production.
- **`.externalStorage` with encryption**: the photo attributes combine both options. CloudKit always encrypts assets, but small values may sync inline as ordinary fields.
    - **Mitigation**: mark them encrypted too. The Console check covers both the inline field and the asset field. If SwiftData rejects the combination, the implementer stops and reports it rather than dropping encryption.
- **Schema initialisation from SwiftData is unclear**: SwiftData has no API for it. `makeManagedObjectModel(for:)` must produce the same model as `ModelContainer` (the two configurations, `SchemaV16`'s main-store models only), and it may not carry every option across.
    - **Mitigation**: the Core Data model test checks the encryption flag, and the implementer compares entity and attribute names with `mainSchema`. If the bridged model differs in a way that matters, stop and report it before plan 84's deploy step depends on it.
- **Keychain reset loses data in CloudKit**: if mirroring doesn't upload local data again after a reset, other devices lose sync until something writes. Data on each device is untouched.
    - **Mitigation**: documented in the README, tested by hand once the account exists, with an issue opened if it fails. No recovery code (user decision).
</details>

<details>
<summary>Policy Risks</summary>

- **Guideline 5.1.3(ii) may still apply**: Apple hasn't said whether encrypted CloudKit fields satisfy "may not store personal health information in iCloud".
    - **Mitigation**: recorded as an open risk in the README and the PR, to settle through an App Review consultation before any external TestFlight or App Store submission. Internal TestFlight (plan 84) isn't reviewed.
</details>

<details>
<summary>Implementation Risks</summary>

- **Plan ordering**: if plan 84 deploys the schema before this plan lands, the plain fields become permanent.
    - **Mitigation**: plan 84's refinement adds this plan as a prerequisite, and the manual-testing issue gates the deploy.
- **Missing an attribute in a later schema change**: the encryption guard test fails until the new attribute is encrypted. CLAUDE.md records the rule.
</details>

## Success Criteria

### Primary Success Criteria
1. `SchemaV16` is the current schema, every main-store attribute has `.allowsCloudEncryption`, and `HealthStoreMigrationPlan` migrates V15 stores with a lightweight stage.
2. The HealthStore encryption guard test passes, and fails if an attribute's encryption is removed (checked once by hand during implementation).
3. The V15 → V16 migration test passes on a Mac VM and in CI, keeping every value, relationship and the device-local store.
4. A Debug CloudKit build with `-initialize-cloudkit-schema` compiles. The default build, Release builds and UI tests don't run it.
5. README and CLAUDE.md document the rule, the keychain-reset behaviour, the initialisation step and the open 5.1.3(ii) risk. The manual-testing issue exists.
6. CI is green with no new build warnings.

## Self Validation

1. `cd Packages/HealthCore && swift test` on Linux: passes. No HealthCore change is expected.
2. `scripts/mac-vm/run.sh packages`: the HealthStore suite passes, including the encryption guard, the Core Data model check and the V15 → V16 migration test. If it exits 75, rely on CI.
3. On the Mac VM, temporarily remove `.allowsCloudEncryption` from one attribute and run the guard test (`run.sh sh swift test --package-path Packages/HealthStore --filter <guard test>`). Confirm it fails and names that attribute, then restore the attribute.
4. `scripts/mac-vm/run.sh build`: the macOS and iPhone builds have no warnings. Build once more with `HEALTHTRACKER_CLOUDKIT=YES` and `DEBUG` (for example `run.sh sh xcodebuild build … HEALTHTRACKER_CLOUDKIT=YES CODE_SIGNING_ALLOWED=NO`) so the launch-argument code compiles. Signing failures there aren't failures of this plan; compile errors are.
5. `scripts/mac-vm/run.sh macos --changed` and `ios --changed`, then wait for full CI on the PR.
6. `grep -n "allowsCloudEncryption" Packages/HealthStore/Sources/HealthStore/SchemaV16.swift | wc -l`, compared with the attribute count from the guard test's entity walk: they match.
7. Confirm with `gh issue view` that the manual-testing issue exists with the steps above, and that the PR body links it.

## Documentation

This plan updates documentation. AGENTS.md doesn't exist; CLAUDE.md is the AI-facing file.
- **README:**
  - "Storage and sync" and "Data model": `SchemaV16`, migrated from `SchemaV2` through `SchemaV15`.
  - "Turning on iCloud sync": synced values are stored in CloudKit's encrypted fields, with keys in the user's iCloud Keychain; what stays readable (record types, record names, relationships, CloudKit timestamps); and what a keychain reset does.
  - Before the Production deploy: run the Debug build once with `-initialize-cloudkit-schema` and check every field in CloudKit Console.
  - The open Guideline 5.1.3(ii) question.
  - The two-device sync checklist gains a Console check that fields are encrypted.
- **CLAUDE.md:**
  - add to the SwiftData/CloudKit rule: every main-store attribute uses `@Attribute(.allowsCloudEncryption)` (relationships can't), enforced by the HealthStore guard test, and an attribute must be encrypted before its first Production deploy because the setting can never change after;
  - record the `-initialize-cloudkit-schema` exception beside Sample Data's (Debug CloudKit builds only, no menu command or shortcut).
- **`docs/backup-format.md`:** unchanged. The backup format doesn't change.
- **UI text:** none (user decision: docs only).

## Resource Requirements

### Development Skills
SwiftData schema versioning and migration, Core Data with CloudKit (`NSPersistentCloudKitContainer`, `initializeCloudKitSchema`), and Swift Testing.

### Technical Infrastructure
- the Mac VMs (`scripts/mac-vm/run.sh`) and GitHub Actions;
- no new dependency: SwiftData, Core Data and CloudKit are Apple frameworks.

### External Requirements
The manual-testing issue needs a paid Apple Developer Program membership, an iCloud-signed Debug build and CloudKit Console access, the same prerequisites as plan 84.

## Integration Strategy

- **CI test selection:** HealthStore changes map to `core` in `ui-test-selection.sh`, and `HealthTracker/App/AppStore.swift` is unmapped, so the PR runs every gate test (as a shared path would).
- **Other code:** no HealthCore, HealthSync, HealthIntents, watch, backup or UI change.
- **Plan 84:** its setup guide, through its separate refinement, calls the initialisation step and waits on the manual-testing issue before deploying to Production.

## Notes

- No UI changes, so no screenshots or UI evidence are needed. The PR's Screenshots section says "None".
- Out of scope:
  - in-app wording about encryption;
  - recovery code for keychain resets;
  - iCloud key-value storage;
  - backups saved to iCloud Drive;
  - any change to plan 84.


## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### Dependency Diagram

```mermaid
graph TD
    001[Task 001: SchemaV16 with encrypted attributes] --> 002[Task 002: Debug CloudKit schema initialisation]
    001 --> 003[Task 003: Docs and manual-testing issue]
    002 --> 003
```

### ✅ Phase 1: Encrypted schema
**Parallel Tasks:**
- ✔️ Task 001: SchemaV16 with every synced attribute encrypted

### ✅ Phase 2: Schema initialisation
**Parallel Tasks:**
- ✔️ Task 002: Debug launch argument that creates the CloudKit Development schema (depends on: 001)

### ✅ Phase 3: Documentation
**Parallel Tasks:**
- ✔️ Task 003: Documentation and the manual-testing issue (depends on: 001, 002)

### Post-phase Actions

### Execution Summary
- Total Phases: 3
- Total Tasks: 3


## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-22

### Results
- `SchemaV16` encrypts all 83 attributes of the 11 synced models in iCloud, and V15 stores migrate with a lightweight stage.
- `CloudEncryptionTests` checks SwiftData's schema and the bridged Core Data model. With `WeightEntry.kilograms` left plain, both tests failed and named it.
- `-initialize-cloudkit-schema` creates the CloudKit Development schema (Debug builds with iCloud only).
- README, CLAUDE.md and `docs/testflight.md` step 9 are updated, and issue #382 lists the checks by hand.

### Noteworthy Events
- V15 and V16 had the same version checksum, so `Food.name` has a `hashModifier`, as the plan allowed for.
- SwiftData accepted encryption with external storage, and the Core Data model matches `mainSchema`.
- The schema initialisation uses a throwaway store. Apple's example uses the app's own store but doesn't say it is required. Not run against CloudKit yet.
- More fields stay plain than the plan's Console check listed: relationships and Core Data's own `CD_entityName`. The docs and issue list them.
- Added to the plan's steps: resetting a Development environment that already has plain fields, and replacing TestFlight builds from before encryption.
- Code Review: Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: this sign-in ends between 2026-12-29 and 2027-01-01 (in 7 days at the earliest). Renewing it does not move those dates. Run claude auth login before then, or use claude setup-token for unattended jobs. Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I couldn't create `strikethroo-readiness.txt`. The shell command was blocked because Claude Code requires your approval before a shell command writes to this workspace. I didn't try another way of writing the file, since that would bypass the approval check. This is the command that was blocked: ```bash printf 'strikethroo-readiness:d7edd1d0-2b10-43f1-9815-f7c1fba9d204\n' > strikethroo-readiness.txt ``` To continue, you can do one of the following: - **Approve it:** tell me to retry, then accept the permission prompt. - **Change the permissions:** if this probe runs unattended, start the session with a permission mode or allow rule that permits shell writes in this directory. - **Run it yourself:** enter the command above from `/tmp/strikethroo-harness-probe-ekan7r`. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.
- Code review gate result (verbatim):
  `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: this sign-in ends between 2026-12-29 and 2027-01-01 (in 7 days at the earliest). Renewing it does not move those dates. Run claude auth login before then, or use claude setup-token for unattended jobs.\nWarning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I couldn't create `strikethroo-readiness.txt`. The shell command was blocked because Claude Code requires your approval before a shell command writes to this workspace. I didn't try another way of writing the file, since that would bypass the approval check.\n\nThis is the command that was blocked:\n\n```bash\nprintf 'strikethroo-readiness:d7edd1d0-2b10-43f1-9815-f7c1fba9d204\\n' > strikethroo-readiness.txt\n```\n\nTo continue, you can do one of the following:\n- **Approve it:** tell me to retry, then accept the permission prompt.\n- **Change the permissions:** if this probe runs unattended, start the session with a permission mode or allow rule that permits shell writes in this directory.\n- **Run it yourself:** enter the command above from `/tmp/strikethroo-harness-probe-ekan7r`. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: this sign-in ends between 2026-12-29 and 2027-01-01 (in 7 days at the earliest). Renewing it does not move those dates. Run claude auth login before then, or use claude setup-token for unattended jobs. Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I couldn't create `strikethroo-readiness.txt`. The shell command was blocked because Claude Code requires your approval before a shell command writes to this workspace. I didn't try another way of writing the file, since that would bypass the approval check. This is the command that was blocked: ```bash printf 'strikethroo-readiness:d7edd1d0-2b10-43f1-9815-f7c1fba9d204\\n' > strikethroo-readiness.txt ``` To continue, you can do one of the following: - **Approve it:** tell me to retry, then accept the permission prompt. - **Change the permissions:** if this probe runs unattended, start the session with a permission mode or allow rule that permits shell writes in this directory. - **Run it yourself:** enter the command above from `/tmp/strikethroo-harness-probe-ekan7r`. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}`
  The review didn't run, so there were no findings to act on.

### Necessary follow-ups
- The user does the checks in #382 before the Production schema deploy.
- Settle App Review Guideline 5.1.3(ii) with Apple before any external TestFlight or App Store submission.
