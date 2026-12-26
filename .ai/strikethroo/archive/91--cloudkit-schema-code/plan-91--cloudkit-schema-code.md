---
id: 91
summary: "Keep the CloudKit schema as a generated file in the repository, copy it to Development from CI, and stop a TestFlight upload when Production is behind"
created: 2026-12-26
---

# Plan: CloudKit schema as code, checked before every TestFlight upload

## Original Work Order

> Is there a way we can deploy iCloud schemas as code in ci?

> Yes, let's do this as a new plan. I'm okay with going to production requiring a manual button push because at least I can do that from my phone easily enough.

The second message answers this proposal, which the user was shown first:

> 1. Commit the schema file (`cktool export-schema` output) next to the models.
> 2. Linux check, no token: fail when a field in the committed file isn't an encrypted type (apart from the listed exceptions).
> 3. HealthStore test: every model and attribute in the newest `VersionedSchema` appears in the committed file, so a schema change can't merge without updating it.
> 4. TestFlight workflow gate: before uploading, export Production's schema with the token and fail if it lacks anything in the committed file.
> 5. Optional: import the committed file into Development from the workflow, replacing the `-initialize-cloudkit-schema` run.

## Plan Clarifications

| Question | Answer |
| --- | --- |
| When a pull request changes the models, who produces the updated schema file? | It is generated from the models by a tool that runs on any Mac, the Mac VMs included, with no iCloud sign-in. A test fails when the committed file is out of date. Development is exported once so the generator can be proved against what Core Data creates. |
| When does CI copy the committed file into Development? | On merge to `main`, in a small separate workflow that can also be started by hand. Its token sits in an environment `main` can use without approval. |
| How is the user told that Production is waiting for the deploy button? | One issue that the workflow opens or updates, listing what Production lacks with the Console link, and closes once Production has everything. |
| What does the TestFlight workflow do when it can't check Production (token missing or expired, CloudKit unreachable)? | It fails the upload, before archiving, and says how to renew the token. |
| Does the Debug launch argument `-initialize-cloudkit-schema` stay? | Yes. It is the only way to see what Core Data itself creates, which the generator is checked against. The release steps stop asking for it at each schema change. |
| Who promotes the schema to Production? | The user, with the *Deploy Schema Changes* button in CloudKit Console. CI never writes to Production. |
| Is backwards compatibility needed? | Nothing existing changes. The app's code, the models and the data in iCloud are untouched. The old manual route stays available. |

## Executive Summary

HealthTracker's iCloud sync needs every record type and field of the newest SwiftData schema to exist in CloudKit's Production environment before a release build uses them. Today that depends on a person remembering step 9 of the TestFlight page. Release 0.5.0 was tagged while Production still lacked `CD_RestaurantMenu` and the food's menu item ID, and nothing stopped it.

This plan puts the schema in the repository as a file generated from the models, and makes three checks deterministic. A test fails when the file doesn't match the models. A check on Linux fails when a field in the file isn't encrypted. The TestFlight workflow fails before it archives when Production lacks anything the file has. A new workflow copies the file into Development on each merge to `main` and opens an issue when Production is behind, so the only manual step left for a schema change is the deploy button in CloudKit Console.

The file is generated instead of exported by hand because schema changes are written in the Linux VM and tested on Mac VMs that aren't signed in to iCloud. A generated file lets the pull request that changes the models carry the schema change too. The generator is trusted only after its output is compared with a real export of what Core Data created in Development.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| The CloudKit schema exists only in CloudKit. Nothing in the repository says what Production must hold. | One schema file in the repository, generated from the newest `VersionedSchema`. | CI can only compare against something it can read. |
| Development's schema is created by running a Debug build with `-initialize-cloudkit-schema` on a signed-in Mac. | A workflow imports the committed file into Development on each merge to `main` that changes it. | Removes a step that needs the user's Mac for every schema change. |
| Encryption of each field is checked by eye in CloudKit Console before a deploy. | A check on Linux fails when a field in the file isn't an encrypted type, apart from a listed set. | A field's encryption can't change once it's in Production. A check that can't be forgotten is worth more than a careful look. |
| Nothing ties a schema change to the schema's deployment. A pull request can add a model field and merge. | A HealthStore test fails until the committed file is regenerated. | The file must never lag behind the models. |
| A TestFlight upload doesn't look at Production. | The TestFlight workflow exports Production's schema and fails before archiving when it lacks a record type or field in the file, or when it can't check. | This is the gap that let 0.5.0 out. |
| The user learns that Production is behind from sync errors. | An issue names what Production lacks, links to the Console, and closes itself once Production has it. | The deploy can be done from a phone as soon as the notification arrives. |
| Promoting to Production is a button in CloudKit Console. | Unchanged. | The user accepts this step, and no supported tool is known to do it. |

### Background

- **Where the schema comes from.** `HealthStoreContainer.mainSchema` is the SwiftData schema of the synced store, and `HealthStoreContainer.mainManagedObjectModel()` is the Core Data model `initializeCloudKitSchema` reads. `SchemaV17` is the newest version. `CloudEncryptionTests` already checks that every synced attribute of the model allows cloud encryption.
- **The container.** Debug and release builds share `iCloud.ca.furrypaws.healthtracker`. Debug builds use its Development environment and TestFlight builds its Production environment.
- **`cktool`.** Xcode ships `xcrun cktool`. Its own help on the Mac VMs (Xcode 27) lists `export-schema`, `import-schema` (with `--validate`) and `validate-schema`, each taking `--token`, `--team-id`, `--container-id` and `--environment`. A management token is created in CloudKit Console, covers schema only and never data, and lasts one year by default according to Apple's page on automating CloudKit development.
- **What isn't known.** Whether `import-schema` accepts the Production environment was not tested, and Apple's pages don't say. This plan never tries: every import names Development.
- **The release flow.** `release-please.yml` calls `testflight.yml` when a release is created, and `testflight.yml` can be started by hand on `main`. Its signing secrets live in the `testflight` environment, which needs approval.
- **Where rules live.** Logic goes in HealthCore and is tested on Linux. HealthStore is Apple-only and maps models. CI fails on any build warning, and workflow changes are linted with `actionlint`.
- **What a Mac VM can't do.** The VMs aren't signed in to iCloud, so they can't run `-initialize-cloudkit-schema` or reach CloudKit. They can build HealthStore and render a model.

## Architectural Approach

```mermaid
flowchart TD
    A[Pull request changes the models] --> B[Generator renders the schema file]
    B --> C{CI}
    C -->|HealthStore test| D[File matches the models]
    C -->|Linux check| E[Every field encrypted]
    D --> F[Merge to main]
    E --> F
    F --> G[Schema workflow: import the file into Development]
    G --> H{Production has everything?}
    H -->|No| I[Issue: deploy the schema, with the list and the Console link]
    I --> J[User presses Deploy Schema Changes]
    J --> K[TestFlight workflow: export Production and compare]
    H -->|Yes| K
    K -->|Behind, or can't check| L[Upload fails before archiving]
    K -->|Has everything| M[Archive and upload, issue closed]
```

### The schema file and its rules

**Objective**: Give the repository one readable statement of what CloudKit must hold, and keep every decision about it in code that is tested on Linux.

The file uses CloudKit's own schema language, the format `cktool export-schema` writes and `import-schema` reads, so the same file is compared, imported and read by a person. It lives beside the HealthStore models.

HealthCore gains a small area for the schema file with three rules, on plain values:

- **Reading.** Parse a schema file into its record types and their fields, each with its type and whether it is encrypted.
- **Encryption.** Report every field that isn't an encrypted type, apart from a listed set: the fields CloudKit and Core Data add for themselves, relationship fields, and asset fields, which CloudKit always encrypts. The list is the one step 9 of the TestFlight page gives today, written once in code.
- **Comparison.** Given the committed file and an export, report what the export lacks (a record type, or a field) and what it holds differently (a field whose type or encryption differs). The first is fixed by a deploy. The second can't be, and is reported as its own failure. What the export holds beyond the file is not a failure: Production is additive and may keep fields an older version used.

A command-line tool in the HealthCore package exposes the encryption check and the comparison to CI, so the Linux job and the macOS workflows run the same tested code. It adds no dependency.

### The generator

**Objective**: Let a pull request that changes the models carry the schema change, without an iCloud account.

HealthStore describes the synced store's model as plain values (each entity, its attributes with their types, encryption and external storage, and its relationships). HealthCore turns that description into the schema file, following how Core Data's CloudKit mirroring names and types things. A documented command writes the file on a Mac. From the Linux VM the same command runs through the Mac VM scripts, which copy files one way only, so the generator can also write to standard output.

A HealthStore test renders the file from the newest schema and fails when the committed file differs, with a message that names the command. This replaces item 3 of the proposal with a stronger check: not only is every model and attribute in the file, the file is exactly what the models produce.

**Proving the generator.** Its output is compared with an export of Development made after Core Data created the `SchemaV17` schema there. The comparison is on record types, fields, types and encryption, not on text. Any difference is resolved by correcting the generator, never the export. That export is taken by the schema workflow once its token exists, so the user needn't run `cktool` by hand. Until the comparison has passed, the workflow's import step stays off.

### The schema workflow

**Objective**: Make Development match the committed file after each merge, and tell the user when Production is waiting.

A new workflow runs on a push to `main` that changes the schema file, and by hand. It never runs on a pull request. It runs on the macOS runner the Apple jobs use, because `cktool` ships with Xcode. Its steps:

1. Check that the token and team ID are present, and stop with a message that names the missing secret.
2. Import the committed file into Development, validating first. The environment is fixed in the workflow, never an input.
3. Export Production and compare it with the file.
4. When Production lacks something, open the issue or update the open one: the record types and fields missing, the link to CloudKit Console, and how to re-check. When Production holds a field differently, say so in the issue as a problem a deploy can't fix. When Production has everything, close the open issue.

The token and team ID live in a new GitHub environment that only `main` may use and that needs no approval. The token can change schema and can't read or write data, and the workflow's only write is to Development. The workflow can also export an environment's schema as an artifact when started by hand, which is how the generator is proved.

The same comparison is callable from another workflow, so the TestFlight gate doesn't repeat it.

### The TestFlight gate

**Objective**: Stop a release build from reaching testers before Production can sync its data.

`testflight.yml` runs the comparison before its upload job starts, for both the manual start and the call from a release. The upload waits for it. When Production lacks anything in the file, the run fails with the list and the Console link, and nothing is archived or signed. When the check can't run, it fails with how to renew the token. When it passes, it closes the open issue.

The gate uses the schema workflow's environment and token, not the `testflight` environment. The work order's proposal put the token in `testflight`. One token in one place is simpler to renew, and the comparison needs no signing secret, so it runs before the approval instead of after it.

### What stays manual

**Objective**: Be exact about what the user still does.

- **Once:** create a management token in CloudKit Console, create the new environment restricted to `main`, and store the token and team ID in it. Run a Debug build with `-initialize-cloudkit-schema` so Development holds what Core Data creates for `SchemaV17`.
- **Yearly:** renew the token. The gate's failure message says where.
- **Each schema change:** press *Deploy Schema Changes* in CloudKit Console when the issue arrives.

The first deploy after this plan is the one 0.5.0 still needs.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **The generator's file differs from what Core Data creates**: Core Data's mirroring isn't documented field by field (asset fields for large values, relationship fields, its own bookkeeping fields).
    - **Mitigation**: The generator is compared with a real export before the import step is turned on, and the launch argument stays so the comparison can be repeated after an OS update. If one construct can't be derived from the model, it is listed explicitly in code with the reason, and covered by the same comparison.
- **Importing into Development removes what the file doesn't have**: A feature branch's fields in Development may disappear when `main`'s file is imported.
    - **Mitigation**: Development is rebuilt just in time by the next Debug run of that branch. The docs say so. Production is never imported into.
- **`cktool` behaves differently on the CI runner than in its help text**: Its exit statuses and messages for an expired token or an unreachable service aren't documented.
    - **Mitigation**: Any failure of the export is treated as "can't check" and fails the gate. The message is refined from the first real runs.
- **The schema language has constructs the parser doesn't expect**: The parser is written from exports of this container.
    - **Mitigation**: An unrecognised line fails the check with the line quoted. The real export is kept as a test fixture.
</details>

<details>
<summary>Implementation Risks</summary>

- **Nothing that uses the token can run before merge**: Workflows with environment secrets run only on `main`.
    - **Mitigation**: The rules, the tool and the generator are tested on Linux and the Mac VMs. The workflows are linted with `actionlint`. The first runs on `main` are part of this plan's validation, and what they show is recorded. The pull request says what is unverified until then.
- **The plan waits on the user's one-time setup**: The token and the environment can't be created by an agent.
    - **Mitigation**: Everything that needs no token is built and merged first. The import step and the gate fail with a message that names the missing secret, so a missing setup is visible and blocks only uploads.
- **A release is blocked at an awkward moment**: The gate fails when the token has expired.
    - **Mitigation**: The user chose this over an upload that skips the check. The message gives the renewal steps, and a re-run is enough afterwards.
</details>

<details>
<summary>Security Risks</summary>

- **A token usable from `main` without approval**: A change merged to `main` could use it.
    - **Mitigation**: `main` accepts only reviewed pull requests. The token can't read or write data. The environment is restricted to `main`, and the workflow never runs on a pull request. The token is passed through the environment, never printed.
- **The repository is public**: The committed file names every record type and field.
    - **Mitigation**: The same names are already in the models' source. The file holds no data, no account and no token.
</details>

## Success Criteria

### Primary Success Criteria

1. The repository holds one schema file, and the generator's output for `SchemaV17` matches a real export of Development in record types, fields, types and encryption.
2. A HealthStore test fails when a stored property is added to a synced model without regenerating the file, and passes after the documented command is run.
3. The Linux job fails when a field in the file isn't an encrypted type and isn't in the listed set.
4. A merge to `main` that changes the file imports it into Development, and opens or updates one issue when Production is behind. The issue closes when Production has everything.
5. A TestFlight upload stops before archiving when Production lacks a record type or field in the file, or when the check can't run, with a message that says what to do.
6. No workflow writes to Production, and no workflow that uses the token runs on a pull request.
7. `docs/testflight.md`, `docs/icloud-sync.md`, `docs/ci.md` and `AGENTS.md` describe the new flow, the one-time setup and the yearly renewal.

## Self Validation

1. Run `swift test` in `Packages/HealthCore` and confirm the schema rules' tests pass with no warnings.
2. Run the tool's encryption check on the committed file and confirm it exits 0. Copy the file, make one field a plain type, run the check on the copy and confirm it exits non-zero and names that field.
3. Copy the file, delete one record type and one field from the copy, and run the comparison with the copy as the export. Confirm it lists exactly those two as missing. Change one field's type in another copy and confirm it is reported as different, not missing.
4. On a Mac VM, run the HealthStore tests and confirm the up-to-date test passes. Add a stored property to a synced model in a scratch change, re-run, and confirm the test fails with the command to run. Run the command, confirm the file gains the field as an encrypted type, and discard the scratch change.
5. Compare the generator's output with the real export of Development and record the result, including any construct listed explicitly.
6. Run `actionlint` on the changed workflows. Read each workflow and confirm that no trigger is a pull request, that the import names Development as a fixed value, and that the token appears only as an environment variable.
7. After the merge, start the schema workflow by hand on `main`. Confirm from its log that the import into Development succeeded and that the comparison's result agrees with CloudKit Console. Confirm the issue was opened, updated or closed accordingly.
8. With Production behind (as it is for `SchemaV17` until the user deploys), start the TestFlight workflow and confirm it fails before the archive step with the list. After the deploy, re-run and confirm the gate passes and the issue closes. If Production is already up to date by then, say that the failing path was checked only with the tool in step 3.

This plan changes nothing visible in the app, so there are no screenshots.

## Documentation

- `docs/testflight.md`: rewrite step 9 around the new flow (the issue, the deploy button, the gate), add the one-time setup of the token and the environment and the yearly renewal, and move the Debug run with `-initialize-cloudkit-schema` to where it is still needed.
- `docs/icloud-sync.md`: "Create and deploy the CloudKit schema" names the file, the generator's command and the workflow. Its checklist step that checks encryption in the Console points to the Linux check.
- `docs/ci.md`: the new workflow, what triggers it, its environment and the TestFlight gate.
- `docs/development.md`: the command that regenerates the file.
- `AGENTS.md`: under *Schema and storage*, every schema change regenerates the file. Under *iCloud*, CI imports into Development only and nothing imports into Production. The recorded exception for `-initialize-cloudkit-schema` says what it is now for. The command joins *Commands*.
- Follow `docs/writing-guide.md`.

## Resource Requirements

### Development Skills

- Swift: a small parser and renderer for CloudKit's schema language, and reading a Core Data model.
- GitHub Actions: environments, reusable workflows, permissions and `actionlint`.
- CloudKit schema management with `cktool`.

### Technical Infrastructure

- `xcrun cktool`, part of Xcode on the macOS runner and the Mac VMs. No new dependency.
- A CloudKit management token and the team ID, as secrets in a new GitHub environment restricted to `main`.
- The Mac VMs for the HealthStore tests and the generator.

### From the user

- Create the management token and the environment, and store the two secrets.
- Run a Debug build with `-initialize-cloudkit-schema` once, so Development holds Core Data's own `SchemaV17` schema.
- Press *Deploy Schema Changes* in CloudKit Console.

## Integration Strategy

The pieces that need no token (the rules, the tool, the generator, the file, the two checks and the docs) can merge before the user's setup exists. The workflows merge with them and fail with a clear message until the secrets are in place. The import step is turned on only after the generator has been compared with the real export.

## Notes

- **A change from the proposal:** the token lives in the new environment only, not in `testflight`, and the gate runs before the approval. The reason is in "The TestFlight gate".
- **Not in scope:** promoting to Production from CI, any change to the models or the app, a schedule that polls Production, and a check of Development's data.
- The implementation's pull request title needs a scope that the app's What's New hides, since people using the app can't see this work.

## Findings Before Implementation

Checked on 2026-12-26 on a Mac VM (Xcode 27.2, cktool 1.0.23001) and against public schema exports of other Core Data apps:

- `initializeCloudKitSchema` with the dry-run and print options still needs a signed-in iCloud account, on the Mac and in the simulator, so a Mac VM can't show what Core Data would create. The comparison with a real export remains the proof.
- `cktool` reads the management token from the environment variable `CLOUDKIT_MANAGEMENT_TOKEN`, so the token is never on a command line.
- In real exports, a string or data attribute has a second `_ckAsset` field, a UUID is a string without one, encrypted fields have no index options, and Core Data adds `CD_entityName`. `CD_moveReceipt` is in the exports of some apps and not of others, so it is the field most likely to differ from the real export.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### Dependency Diagram

```mermaid
graph TD
    001[Task 001: Schema rules and tool] --> 002[Task 002: Generator and committed file]
    001 --> 003[Task 003: Workflows and CI check]
    002 --> 004[Task 004: Documentation]
    003 --> 004
```

### ✅ Phase 1: Rules
**Parallel Tasks:**
- ✔️ Task 001: Schema rules and command-line tool

### ✅ Phase 2: Generator and workflows
**Parallel Tasks:**
- ✔️ Task 002: Generator, committed file and up-to-date test (depends on: 001)
- ✔️ Task 003: Schema workflow, TestFlight gate and Linux check (depends on: 001)

### ✅ Phase 3: Documentation
**Parallel Tasks:**
- ✔️ Task 004: Documentation (depends on: 002, 003)

### Execution Summary
- Total Phases: 3
- Total Tasks: 4

## Execution Summary

**Status**: ✅ Completed, with the checks that need an Apple account open in #452
**Completed Date**: 2026-12-26

### Results
The schema file, its generator and up-to-date test, the rules and the command-line tool, the encryption check in the Linux job, the schema workflow, the TestFlight gate and the docs are in place (#451). Success criteria 2, 3, 6 and 7 are met. Criteria 1, 4 and 5 are built and tested locally with a stub `gh`, but can't be confirmed until the token exists.

Self Validation: steps 1 to 4 and 6 passed, step 4 on a Mac VM. Steps 5, 7 and 8 need the token and a merge to `main`, and are tracked in #452. The import into Development stays off until step 5 passes.

### Noteworthy Events
- Reading ten public schema exports from other apps found a parser bug that the tests had missed: a quoted type name (`"cloudkit.share"`) was refused, which would have blocked uploads.
- **Code Review**: Failed, no certified review. The gate skipped with `no-reviewer-candidate`. Its raw output is left out because the repository is public.
- An uncertified review by an independent Opus agent found no way for a bad Production state to let an upload start. It reported three small issues, all fixed: a field after a `GRANT` on one line was missed, two runs at once could leave a second issue open, and the issue didn't say that Development needs the change first.

### Necessary follow-ups
- #452: the one-time setup, the comparison with a real export, turning the import on, and the first live runs.
