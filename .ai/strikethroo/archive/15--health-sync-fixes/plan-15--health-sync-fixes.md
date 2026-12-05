---
id: 15
summary: "Fix three Apple Health sync gaps from plan 4's review: stale nutrient samples after write access is revoked, migrated rows getting different sync identifiers on each device, and imported weights that outlive their Health sample after an anchor reset"
created: 2026-12-04
---

# Plan: Health Sync Fixes

## Original Work Order

> **#45 fix(health): remove stale samples when a nutrient's write access is revoked**
>
> Deferred from plan 4's review (finding 6, `.ai/strikethroo/archive/04--healthkit-syncing`).
>
> If the user revokes write access for one nutrient type in Health, samples the app already wrote for that type stay in Health. Later edits and deletions of those foods can't update or remove them. The reconcilers (`FoodReconciler`) don't account for per-type authorization changing.
>
> Expected: decide in `FoodReconciler` what happens to already-written samples of a type that loses write access. For example, keep a tombstone and retry when access returns, or tell the user. Cover it with a fake-gateway test in HealthSync.
>
> 🤖 Generated with [Claude Code](https://claude.com/claude-code)

> **#46 fix(health): give migrated rows the same sync identifier on every device**
>
> Deferred from plan 4's review (finding 8, `.ai/strikethroo/archive/04--healthkit-syncing`). **This must be fixed before CloudKit sync is turned on.**
>
> Rows that existed before Health sync was added get their `HealthSyncIdentifier` assigned during migration on each device. With CloudKit mirroring, two devices assign different identifiers to the same row. Each then writes its own Health sample, so food and weight appear twice in Health.
>
> Expected: derive the identifier deterministically from data both devices share (for example the model's own stable ID), or assign it on one device only and let sync carry it. Add a HealthStore test that migrates the same store twice and gets the same identifiers.
>
> 🤖 Generated with [Claude Code](https://claude.com/claude-code)

> **#47 fix(health): remove imported weights that are gone from Health after an anchor reset**
>
> Deferred from plan 4's review (finding 9, `.ai/strikethroo/archive/04--healthkit-syncing`).
>
> When the weight query anchor in `HealthSyncState` is reset (for example after it's invalidated or the device is restored), the next pass re-imports from scratch. A Health weight that was deleted while the anchor was missing never arrives as a deletion, so it stays in the app forever. Health-origin weights are read-only in the app, so the user can't remove it either.
>
> Expected: after an anchor reset, `WeightReconciler` compares the full set of Health sample UUIDs with the app's Health-origin weights, and removes the ones Health no longer has. Cover it with a fake-gateway test.
>
> 🤖 Generated with [Claude Code](https://claude.com/claude-code)

## Plan Clarifications

The user authorized this plan to be written without questions (a batch of plans run by subagents). Every row says where its answer came from. The approval gate was skipped. **Update 2026-12-04:** the user has since answered every open question in conversation; those rows are now marked **User**.

| Question | Answer |
| --- | --- |
| #45: retry when access returns, or tell the user? | **User** (2026-12-04): chose the recommended default: to retry silently: keep a device-local record of the samples left behind and delete or rewrite them on the first pass after that type's access returns. No new UI. Telling the user would add a Settings message and screenshots, and the user can't fix it any other way than restoring access. |
| #45: which types count as "revoked"? | Assumption: a dietary type this device has had write access to before and doesn't now. HealthKit reports "never allowed" and "turned off later" as the same denied status, so the engine remembers which types it has been allowed to write. A type that was never allowed has no samples to leave behind. |
| #45: is the leftover record synced through iCloud? | Assumption: no, it's device-local in `HealthSyncState`. Write access is per device, and the device that skipped the samples is the one that knows which types it couldn't delete. Synced `PendingHealthDeletion` tombstones are unchanged. |
| #45: does the HealthKit gateway already skip revoked types? | Auto-resolved: yes. `HealthKitGateway.deleteObjects(syncIdentifier:kind:)` deletes the correlation, then the nutrient samples only of types that are still authorized ("their samples stay in Health"). `HealthSyncEngine.writeFoods` drops unauthorized nutrients from the correlation it writes. Weight is already handled: `applyDeletions` keeps weight tombstones until body mass is writable again. |
| #46: which data do both devices share to derive the identifier? | Auto-resolved from `SchemaV2` and `MigrationPlan.migrateV2toV3`: V2 rows have no stable ID of their own. SwiftData's persistent identifiers and CloudKit record names aren't readable or shared across devices. So the V2→V3 stage derives each `syncID` from the row's own synced values (food entry: `createdAt` and `name`; weight: `timestamp` and `kilograms`), as a name-based UUID. |
| #46: what if two V2 rows have identical values? | Assumption: rows with identical values are numbered in turn (0, 1, 2 …) before hashing. Identical rows can't be told apart, so every device produces the same set of identifiers and the existing test's "every row gets its own identity" still holds. |
| #46: does CloudKit round-trip dates exactly? | Assumption: no, CloudKit stores dates to the millisecond. Dates are rounded to whole milliseconds before hashing, so a row that arrived through iCloud derives the same identifier as the device that created it. The new test covers it. |
| #46: does this affect stores already at V3 or later? | Auto-resolved: no. Only the V2→V3 stage changes. Existing V3+ rows keep their `syncID` and their Health samples. `HEALTHTRACKER_CLOUDKIT` is `NO` by default (`Config/HealthTracker.xcconfig`) and no release has shipped (release PR #17 is unmerged), so no mirrored V2 store exists yet. |
| #47: when does the engine prune Health-origin weights? | **User** (2026-12-04): chose the recommended default: only when HealthKit rejects the stored anchor (the `HealthGatewayError.invalidAnchor` fallback in `HealthSyncEngine.importWeights`). Not on a first pass with no anchor: on a new iPad or a fresh device-local store, the app's Health-origin weights may have been imported by another device whose Health samples this device doesn't have, and pruning would delete them everywhere through iCloud. |
| #47: what if the full re-import returns nothing from other sources? | Assumption: skip pruning for that pass. HealthKit hides read permission, so a user who turned off weight reading gets only the app's own samples back, and pruning would delete every imported weight. "No other-source samples at all while the app holds Health-origin weights" is treated as unreadable, not as everything deleted. |
| #45: what does the remembered "allowed types" set start as after the upgrade? (refinement) | Assumption: empty, filled with the types allowed on the first pass after the upgrade. A type turned off before the upgrade can't be known, so leftovers from that period aren't recovered. That matches today's behaviour and needs no guesswork. |
| #47: what about an app-origin weight whose own sample was deleted in Health while the anchor was unusable? (refinement) | Assumption: out of scope. The issue covers Health-origin weights, which the user can't remove. An app-origin weight can still be deleted in the app, and that deletion reaches Health. Recorded under Accepted Limitations. |
| #47: how does the engine test make weights unreadable after importing them? (refinement) | Auto-resolved: `FakeHealthGateway` takes `unreadableTypes` only in its initialiser. It gains a test control to change them, beside the new share-type control for #45. |
| Is backwards compatibility needed? | **User** (2026-12-04): chose the recommended default: #45 adds two optional JSON columns to the device-local `HealthSyncState`, which needs a new `SchemaV8` with a lightweight V7→V8 stage. The model never mirrors to CloudKit and isn't in backups, so there is no CloudKit schema or backup format change. No compatibility work beyond the migration. #46 changes only the V2→V3 stage's values. |

## Executive Summary

Plan 4's review left three Apple Health sync gaps open. Each can leave Health and the app disagreeing in a way the user can't fix from the app. This plan closes all three in the sync rules and the migration, with no UI change.

First (#45), if the user turns off writing one nutrient type in Health, samples the app already wrote for that type are stranded. Deleting the food leaves them behind, and editing it leaves the old value. The engine will remember which types it was allowed to write. When it skips a type it used to write, it records the leftover on the device. When access returns, it deletes the stale samples and rewrites the edited entries. Second (#46), the V2→V3 migration gives pre-Health rows a random `syncID` on each device. Once iCloud mirrors the store, two devices can write the same food or weight to Health twice. The migration will derive the identifier from values both devices share. That must land before CloudKit sync is turned on. Third (#47), when HealthKit rejects the stored weight anchor, the engine re-imports everything. A weight deleted from Health in the meantime never arrives as a deletion, so it stays in the app for good. After an invalid anchor, the engine will compare the full set with the app's Health-origin weights and remove the missing ones.

The decisions stay in HealthCore's pure reconcilers wherever they don't need SwiftData or HealthKit, so they're tested on Linux. The engine changes are covered by `FakeHealthGateway` tests in HealthSync. The migration change is covered by a HealthStore test that migrates the same data twice.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Deleting a food while a dietary type's write access is off leaves that type's samples in Health. Nothing retries. | The engine records the leftover type for that food on this device and deletes those samples on the first pass after access returns. | #45: the samples otherwise stay in Health for good. |
| Editing a food while a type is off writes the correlation without that nutrient. The old sample keeps the old value. | The edit is recorded. When access returns, the old sample is deleted and the entry is rewritten above the version Health holds, so the restored type gets the current value. | #45: Health shows a stale value. |
| The engine can't tell a type that was never allowed from one that was turned off. | `HealthSyncState` remembers the dietary types this device has been allowed to write. | Needed to scope #45 to real leftovers. |
| The V2→V3 stage gives each pre-Health row `UUID()`. | It derives each `syncID` from the row's shared values (millisecond-rounded dates), numbering identical rows. | #46: two devices must pick the same identifier, or Health gets duplicates. |
| After `invalidAnchor`, `importWeights` re-imports every sample but never removes imported weights whose sample is gone. | `WeightReconciler` gets the full set and adds `deleteImported` for Health-origin weights not in it, unless the set has no other-source samples at all. | #47: the weight stays in the app and is read-only. |

### Background

- Sync rules: `Packages/HealthCore/Sources/HealthCore/HealthSync/` (`FoodReconciler`, `WeightReconciler`, `HealthSyncTypes`). Pure functions that return actions.
- Engine: `Packages/HealthSync/Sources/HealthSync/HealthSyncEngine.swift`. A pass runs deletions, writes (weights, then foods), the weight import, then Active Energy. `writeAccess()` checks each type once per pass, and `SyncResult.skippedTypes` reports the denied ones.
- Each food correlation's nutrient samples carry their own sync identifier, `FoodSampleSyncIdentifier.make(correlation:healthKitIdentifier:)`. That lets one type's sample be deleted by identifier.
- Device-local state: `HealthSyncState` in `SchemaV7` (anchors, written versions, `isConnected`, `lastSyncDate`). It lives in its own configuration that never mirrors (`HealthStoreContainer`).
- `HealthSyncVersion.toWrite` already handles "write above what Health holds" for undone edits. #45's rewrite uses the same rule.
- `FakeHealthGateway` stores a food as one correlation sample and models deletion by correlation identifier only. Its share statuses are fixed after `requestAuthorization`. Testing #45 needs it to keep per-nutrient samples and to let a test turn a type's access off and on.
- The migration test `v2StoreMigratesToV3WithDistinctSyncIDsAndUnchangedData` in `Packages/HealthStore/Tests/HealthStoreTests/MigrationTests.swift` builds a V2 store. The new test reuses that setup.
- HealthStore and HealthSync tests need SwiftData, so they run only on macOS (CI's macOS job, or the UTM Mac VMs), not in the Linux VM.

## Architectural Approach

```mermaid
flowchart TD
    A[writeAccess: allowed dietary types] --> R{Ever allowed,<br/>now denied?}
    R -->|yes| L[Record leftover<br/>food id + types<br/>HealthSyncState]
    A --> E[Remember allowed types<br/>HealthSyncState]
    L --> P{Type allowed again?}
    P -->|yes| D[Delete that type's sample<br/>by per-sample identifier]
    D --> W[Rewrite entry above<br/>Health's version, if it still exists]
    M[V2→V3 migration] --> H[syncID = name-based UUID<br/>of shared values + tie index]
    I[importWeights] --> X{invalidAnchor?}
    X -->|yes| F[Full set from Health]
    F --> G{Any other-source<br/>samples?}
    G -->|yes| Q[deleteImported for Health-origin<br/>weights not in the set]
    G -->|no| S[Skip pruning this pass]
```

### Stale Nutrient Samples After Revoked Access (#45)

**Objective**: No sample the app wrote is stranded in Health because one nutrient type's write access was turned off for a while.

- **Rules in HealthCore.** A pure function in `FoodReconciler` takes the allowed dietary types this pass, the types allowed before (remembered), the pending leftovers, and what the pass is about to delete or write. It returns:
  - new leftovers: for a food tombstone applied, or an entry written, while a type in "allowed before" is denied now, the entry's food sync identifier and those types;
  - leftover actions due now: for each leftover type that is allowed again, delete that type's sample by its per-sample identifier, then, if the entry still exists, rewrite it at the version `HealthSyncVersion` picks above the last written one;
  - the leftovers that remain.
  It's tested on Linux like the existing reconciliation tests.
- **What gets recorded.** All revoked types are recorded for the food, not only the nutrients it held. The reconciler can't know which nutrients a deleted entry's last correlation had, and deleting a sample that doesn't exist is harmless (`deleteObjects` already treats "nothing to delete" as success).
- **Engine.** `HealthSyncEngine` keeps the remembered allowed types and the leftovers in `HealthSyncState`. It applies due leftover deletions in the deletions section and forces the rewrites in the writes section, so a deletion always precedes its rewrite within a pass. A leftover is removed only once its deletion has succeeded. A failed deletion stays for the next pass and is reported in `SyncResult.failedHealthDeletions`, as tombstones are now.
- **Gateway.** `HealthGateway` gains a way to delete the app's sample of one dietary type by its per-sample sync identifier. `HealthKitGateway` already builds that predicate inside `deleteObjects`. `FakeHealthGateway` keeps each correlation's nutrient samples by their identifiers. It refuses to delete a type it may not write, as HealthKit does, and gains test controls to turn a share type off and back on, and to make a read type unreadable.
- **Storage.** Two optional JSON columns on `HealthSyncState`: the allowed dietary types and the leftovers. This needs `SchemaV8` (a copy of V7 with the new columns) and a lightweight V7→V8 stage in `HealthStoreMigrationPlan`. Every typealias and `HealthRecords` extension moves to V8, as earlier schema bumps did.
- **Scope.** Weights need no change: body mass tombstones already wait for access. No UI change: Settings > Apple Health keeps showing "Not allowed" per category.

### Deterministic Sync Identifiers for Migrated Rows (#46)

**Objective**: Two devices migrating the same pre-Health rows give each row the same `syncID`, so Health gets one sample per row.

- `HealthStoreMigrationPlan.migrateV2toV3` replaces `UUID()` with a name-based UUID: a UUID version 5 (RFC 9562) over a fixed HealthTracker namespace and a canonical string of the row's kind and values:
  - food entry: `createdAt` (rounded to whole milliseconds) and `name`;
  - weight: `timestamp` (rounded to whole milliseconds) and `kilograms`.
  These are the values the row has from creation and that CloudKit carries. The note isn't used, because it's the most likely to differ while an edit is still syncing.
- Rows with the same kind and canonical string are numbered in turn and the number joins the string. Identical rows are interchangeable, so the resulting set of identifiers is the same on every device.
- The UUID helper lives in HealthStore and uses CryptoKit's `Insecure.SHA1` (an Apple system framework, already available where SwiftData is; no new package). HealthCore isn't involved: Foundation on Linux has no SHA-1, and only the migration needs it.
- Weights are still marked app-origin, as before. New rows are unchanged (`syncID = UUID()` at creation).
- **Test.** A HealthStore test writes the same V2 data to two separate stores. The second copy's dates are rounded to the millisecond, as a CloudKit round trip would leave them. It includes two identical weights. Migrating both stores with the current container gives the same set of `syncID`s, and every row still has its own.

### Pruning Imported Weights After an Anchor Reset (#47)

**Objective**: A Health weight deleted while this device's anchor was unusable doesn't stay in the app.

- `WeightReconciler` gains a full-import form of `reconcileIncoming`. It takes the complete set of current Health samples and adds `.deleteImported(sampleUUID:)` for every Health-origin entry whose sample UUID isn't in it. Merges, upserts and the existing ordering rules are unchanged.
- The guard is part of the rule: if the set holds no samples from other sources (`isOwnSample == false`) while the app has Health-origin weights, the form prunes nothing. HealthKit hides read permission, so this protects against a user who turned off weight reading. HealthCore tests cover pruning, the guard, a sample both present and imported twice (merge, no delete), and the app's own samples (never pruned).
- `HealthSyncEngine.importWeights` uses the full-import form only in its `HealthGatewayError.invalidAnchor` fallback. A first pass with no stored anchor keeps today's behaviour (see Plan Clarifications).
- Removals count in `SyncResult.weightsRemoved`.
- **Test.** A `FakeHealthGateway` engine test imports two external weights, stores a garbage anchor so the next query throws `invalidAnchor`, deletes one weight in the fake, runs a pass, and checks that only the other remains. A second test turns weight reading off before the reset and checks nothing is removed.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **#46: two devices hold different values for the same row at migration time** (an edit not yet synced). They derive different identifiers, CloudKit keeps one, and the loser's Health sample is orphaned.
    - **Mitigation**: use the values least likely to change (creation time and name for food), round dates to CloudKit's precision, and leave out the note. The remaining case needs an unsynced edit to a pre-Health row on two devices during the one migration. It's accepted and recorded in Notes.
- **#47: pruning deletes weights the user still has.** A device whose Health store lacks samples another device imported, or a user with read access off, would lose imported weights in every copy through iCloud.
    - **Mitigation**: prune only after `invalidAnchor`, never on a first pass, and skip when no other-source samples come back. Both guards have tests.
- **#45: leftovers grow while a type stays off.** Every food deleted or edited while a remembered type is denied adds a record.
    - **Mitigation**: one small record per food entry, merged by sync identifier and cleared when access returns. The user would have to keep the type off and keep editing for a long time before it mattered.
- **#45: real HealthKit may refuse a per-type delete differently from the fake.**
    - **Mitigation**: `HealthKitGateway` already deletes per-type samples this way. A refused delete keeps the leftover and reports it. The on-device check in Self Validation covers real behaviour.

</details>

<details>
<summary>Implementation Risks</summary>

- **SchemaV8 conflicts with another plan's schema bump.** Plans 16 (settings sync) and 26 (fresh-start reset) may also touch the schema or `HealthSyncState`.
    - **Mitigation**: whichever plan lands second rebases onto the other's version and takes the next number. See Notes.
- **The fake gateway's food model changes under existing tests.**
    - **Mitigation**: keep the existing `foods` accessor's meaning (one entry per correlation). Add the per-nutrient view beside it, and run all HealthSync tests on macOS before pushing.
- **App code can't be built in the Linux VM.**
    - **Mitigation**: no app target change is expected. HealthCore runs on Linux, and HealthStore and HealthSync tests run on a UTM Mac VM and in CI's macOS job.

</details>

## Success Criteria

### Primary Success Criteria

1. With a dietary type turned off after the app has written it, deleting or editing a food leaves a leftover record. On the first pass after the type is allowed again, the stale sample is gone from Health and an edited entry's sample has the current value. Covered by `FakeHealthGateway` engine tests.
2. A type that was never allowed creates no leftovers.
3. Migrating the same V2 data in two stores (one with millisecond-rounded dates, both with two identical weights) gives the same set of `syncID`s, each row distinct. The existing V2→V3 test still passes.
4. After `invalidAnchor`, an imported weight whose sample is gone from Health is removed and the others stay. With weight reading off, nothing is removed. A first pass with no anchor removes nothing.
5. `swift test` passes in `Packages/HealthCore` on Linux, and in `Packages/HealthStore` and `Packages/HealthSync` on macOS. CI is green.
6. No UI, backup format or CloudKit-mirrored model changes. `SchemaV8` changes only `HealthSyncState`.

## Self Validation

1. Run `swift test` in `Packages/HealthCore` on Linux. Confirm the new `FoodReconciler` leftover tests and `WeightReconciler` full-import tests pass with the rest.
2. On a UTM Mac VM (see the `sandbar-environment` skill and README), run `swift test --package-path Packages/HealthStore` and `swift test --package-path Packages/HealthSync`. Confirm the new migration, V7→V8 and engine tests pass.
3. Run `git diff --stat origin/main`. Confirm that `SchemaV8.swift` is new, that `MigrationPlan.swift` lists it with a lightweight V7→V8 stage, and that nothing under `Packages/HealthCore/Sources/HealthCore/Backup/` changed. Backup files may change only where they rename `SchemaV7` to `SchemaV8`.
4. Diff `SchemaV8.swift` against `SchemaV7.swift`. Confirm the only differences are the version identifier and the two optional `HealthSyncState` columns.
5. Grep `Packages/HealthCore` for `import CryptoKit`, `import SwiftData` and `import HealthKit`. Expect no matches.
6. Push and wait for CI. Confirm every job passes.
7. In the PR body, list what CI can't check: real HealthKit per-type deletion after turning a nutrient off and on, a real invalid anchor, and two devices migrating the same V2 store with CloudKit on. These are on-device checks for the user.

## Documentation

- README, Apple Health section: one or two sentences. If a nutrient's write access is turned off, the app cleans up or updates what it wrote for that nutrient once access is back. After Health resets the app's weight history position, weights deleted in Health are removed from the app.
- README on-device checklist: add a step that turns one nutrient off, deletes a logged food, turns the nutrient back on, syncs, and confirms the nutrient's sample is gone in Health.
- No AGENTS.md or CLAUDE.md change: no new convention.

## Resource Requirements

### Development Skills

- HealthKit sync identifiers and versions, per-type authorization, anchored queries.
- SwiftData versioned schemas and migration stages.
- Swift Testing with the fake gateway.

### Technical Infrastructure

- Existing CI (Linux HealthCore job, macOS job for HealthStore and HealthSync). A UTM Mac VM for local runs.
- CryptoKit (Apple system framework) in HealthStore. No new package dependency.

## Integration Strategy

The three fixes are independent and can be separate tasks in one PR. #46 touches only the V2→V3 stage, #47 touches only the weight import, and #45 adds the schema bump, gateway method and engine bookkeeping. #46 must be merged before anyone turns on `HEALTHTRACKER_CLOUDKIT` for real use.

## Notes

### Ordering With Other Plans

Suggested overall order: plan 28 first; then plans 15, 16, 17, 18, 20, 21, 22, 23, 26 and 27 in any order; then plan 19 (after 20), 25 (after 26), 29 (after 21 and 22), 30 and 31 (after 21); plan 24 last. Separately, plan 15 (at least its #46 part) must land before CloudKit sync is turned on.

- **Lands after:**
  - plan 28 (build warnings CI gate), recommended. Once plan 28's CI gate is in, every later PR must build without warnings.
- **Lands before:** nothing.
- **No required order (whichever lands second rebases):**
  - plan 18 (recipe photo and rating) and plan 19 (recipe import): Each adds a SwiftData schema version: the first to land takes V8 and the others take the next free number.
  - plan 26 (Fresh Start reset): Both touch `HealthSyncState`; Fresh Start keeps the sync bookkeeping, including plan 15's new columns.
- **CloudKit:** plan 15 (at least its #46 part) must land before CloudKit sync is turned on.

### Overlap Details

- **#46 before CloudKit.** Nothing in the current plan list turns CloudKit on. When a plan or release does, this plan, or at least its #46 part, must be merged first.
- **Plan 16 (settings sync, #83)**: if it syncs settings through a new SwiftData model, it also needs a schema bump. Whichever lands second takes the next schema number and rebases. If plan 16 uses iCloud key-value storage instead, there's no conflict.
- **Plan 26 (fresh-start reset, #93)**: a reset that clears `HealthSyncState` gives a first pass with no anchor. Under this plan's default, that pass doesn't prune. Plan 26 should also clear the new leftover and allowed-type columns, or drop the whole `HealthSyncState`.
- **Plan 25 (generated demo data, #91)**: demo data that creates Health-origin weights in UI tests isn't affected, because the fake gateway's anchor stays valid.
- **Plan 12 (logging reminders, PR #67)**: no overlap. It doesn't touch the schema or sync.
- Plans 17–24, 27 and 28 don't touch Health sync.

### Accepted Limitations

- #46: an unsynced edit to a pre-Health row on two devices during the V2→V3 migration can still give two identifiers (see Risks).
- #45 starts remembering allowed types at the upgrade. A type turned off before it isn't recovered.
- #47 prunes Health-origin weights only. An app-origin weight whose sample was deleted in Health during the reset stays in the app. The user can delete it there.
- #45 is device-local: a food deleted on a device where the type is off is cleaned up by that device when its access returns, not by another device.

### Decision Log

- Retry over telling the user (#45): the user's only fix is to restore access, and the app can then clean up on its own. A message would add UI for a rare case.
- Name-based UUID over "assign on one device" (#46): the app has no way to elect one device during a local migration.
- Prune only after `invalidAnchor` (#47): a missing anchor on a new or reset device doesn't mean Health lost samples.

### Change Log

- 2026-12-04: Created and refined without the user (autonomous batch). The approval gate was skipped. Open questions are marked "Open — needs user" in Plan Clarifications, and the plan follows each recommended default.
- 2026-12-04: Refined (autonomous). Added how the allowed-types set starts after the upgrade, the app-origin weight limitation for #47, and the fake gateway's read-access control. Tightened Self Validation step 3.
- 2026-12-04: The user answered every "Open — needs user" row, choosing the recommended default each time; those rows are now marked **User**. The plan's scope is unchanged. Schema numbering: plans 15, 18 and 19 each add a SwiftData schema version; the first to land takes V8 and the others take the next free number, so read "SchemaV8" here as "the next schema version".
- 2026-12-04: Added an "Ordering With Other Plans" section listing which plans this one lands before and after, from one dependency graph shared by plans 15 to 31.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### Dependency Diagram

```mermaid
graph TD
    001[Task 001: Deterministic migrated sync IDs] --> 003[Task 003: SchemaV8 sync state]
    002[Task 002: HealthCore leftover and full-import rules] --> 003
    002 --> 004[Task 004: Engine and gateways]
    003 --> 004
```

### ✅ Phase 1: Migration and HealthCore Rules
**Parallel Tasks:**
- ✔️ Task 001: Deterministic sync identifiers in the V2→V3 migration
- ✔️ Task 002: HealthCore rules for food leftovers and full weight import

### ✅ Phase 2: Schema
**Parallel Tasks:**
- ✔️ Task 003: SchemaV8 with remembered dietary types and leftovers (depends on: 001, 002)

### ✅ Phase 3: Engine
**Parallel Tasks:**
- ✔️ Task 004: Engine and gateways, with fake-gateway tests and README (depends on: 002, 003)

### Post-phase Actions

### Execution Summary
- Total Phases: 3
- Total Tasks: 4

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-05

### Results
- #46: the V2→V3 stage derives each pre-Health row's `syncID` as a name-based UUID (version 5, CryptoKit `Insecure.SHA1`, in HealthStore's `MigrationSyncID`) from a food entry's creation time and name, or a weight's time and kilograms. Rows with identical keys are numbered. A HealthStore test migrates the same V2 rows in three stores: as created, and with dates rounded or truncated to the millisecond. All three get the same IDs. An RFC 9562 vector test checks the UUIDs.
- #45: HealthCore has `FoodLeftovers`, `FoodReconciler.revokedTypes`/`rememberedTypes` and `HealthSyncVersion.forcingRewrite`.
  - The engine remembers the dietary types it has been allowed to write. It records leftovers when a food tombstone is applied, or a food is written, while one of them is off.
  - Once the type is back, it deletes each stale sample with the new `HealthGateway.deleteFoodSample`. It then moves a surviving entry one version up, so the writes rewrite it.
  - `FakeHealthGateway` keeps per-nutrient samples and gained `setWriteAccess(_:for:)` and `setUnreadableTypes(_:)`.
- #47: `WeightReconciler.reconcileFullImport` prunes Health-origin weights missing from the full set. It is guarded for when no other-source samples come back, and the engine uses it only in the `invalidAnchor` fallback.
- `SchemaV8` adds two optional JSON columns to the device-local `HealthSyncState`, with a lightweight V7→V8 stage. There is no CloudKit, backup or UI change.
- Tests: HealthCore 188 passed on Linux. HealthStore 99 and HealthSync 31 passed on the UTM Mac VM.

### Noteworthy Events
- Code review gate JSON line (verbatim): `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code requires approval before a shell command creates files in this workspace, and the command was stopped at that check.\n\nThis is the command I tried to run:\n\n```bash\nprintf 'strikethroo-readiness:2633b640-4d51-4ebe-b070-b4182899d6f7\\n' > strikethroo-readiness.txt\n```\n\nIt writes exactly that string followed by one newline, in UTF-8. If you approve it, or allow file-writing shell commands in this directory, I'll run it and check the bytes with `od -c`. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code requires approval before a shell command creates files in this workspace, and the command was stopped at that check. This is the command I tried to run: ```bash printf 'strikethroo-readiness:2633b640-4d51-4ebe-b070-b4182899d6f7\\n' > strikethroo-readiness.txt ``` It writes exactly that string followed by one newline, in UTF-8. If you approve it, or allow file-writing shell commands in this directory, I'll run it and check the bytes with `od -c`. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}`
- Independent review (a fresh general-purpose subagent on `git diff origin/main...HEAD`) found no compile problems and no CLAUDE.md violations.
  - Acted on: CloudKit may truncate dates to the millisecond rather than round them, which would have given about half of migrated rows different IDs on two devices. The keys now use whole seconds, rounded down. Rows that share a second are ordered by millisecond time and values before numbering, and the test covers both rounding and truncation. This departs from the plan's "rounded to whole milliseconds".
  - Acted on, partly: identical-key numbering could depend on fetch order. The sort now includes millisecond time, energy and meal time.
  - Not acted on (scope chosen by the user): pruning after an invalid anchor can remove weights another device imported if this device's Health store lacks them (Health iCloud sync off). The user chose to prune after `invalidAnchor`. This is recorded as a decision in the PR.
  - Not acted on (the plan's rule): a food written while a remembered type is off records a leftover even if it never had a sample of that type. The plan records every revoked type, so restored types reach Health. The cost is one rewrite per entry when access returns.
  - Not acted on (already Accepted Limitations): types turned off before the upgrade aren't remembered, and leftovers are per device.
- The first engine test run failed because the tests deleted an entry fetched from a different context than the one saved. The tests were fixed, not the engine.
- The coordinator paused the plan until the user answered the open questions. The user chose every recommended default, so the implementation didn't change.

### Necessary follow-ups
- On-device checks (README checklist step 15): real HealthKit per-type deletion after a nutrient is turned off and back on, a real `invalidAnchor`, and two devices migrating the same V2 store with CloudKit on.
- Plans 18, 19 and 32 also add schema versions. Whichever lands after this one takes the next number after V8.
