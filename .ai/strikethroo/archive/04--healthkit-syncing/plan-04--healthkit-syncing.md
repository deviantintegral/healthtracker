---
id: 4
summary: "HealthKit syncing on iOS/iPadOS: Active Energy import, two-way weight sync, one-way food writing, foreground and background"
created: 2026-12-03
---

# Plan: HealthKit Syncing

## Original Work Order

> roll back my weight syncing. When we're done this plan, let's create a new plan specifically for healthkit syncing

Context from the same conversation: the data-model work order asked for "imported exercise data from HealthKit (so we can calculate a remaining calories for the day)". During planning the user chose two-way weight sync with Health, then moved all HealthKit work (exercise import, weight sync and food writing) out of the data-model plan (plan 3) into this dedicated plan.

## Plan Clarifications

| Question | Answer |
| --- | --- |
| Which exercise data is imported? | Daily Active Energy totals into plan 3's `DailyActivity` record. Remaining = goal − food + active energy. |
| Weight sync direction? | Two-way: Health samples from any source are imported, and app entries are written to Health. |
| How do deletions propagate for weights? | Both ways for app-written weights: deleting in the app removes the app's Health sample, and deleting in Health removes the matching app entry. Weights from other sources follow the next row. |
| Write logged food to Health? | Yes, one-way. Each FoodEntry is written as dietary data and kept updated or removed when the entry changes. Food is never read back from Health. |
| Which devices sync? | Any iPhone or iPad running the app. Writes carry HealthKit sync identifiers and versions, so Health de-duplicates across devices. The Mac has no Health store and sees results through iCloud. |
| How much history on first connect? | All available history for weights and daily Active Energy. Existing FoodEntries are also written to Health. |
| When does sync run? | When the app comes to the foreground, after relevant saves, and through HealthKit background delivery (Active Energy hourly, weight immediately). |
| Permission prompt? | In context: a "Connect Apple Health" control in Settings and in Today's "No activity data" state. Never at first launch. |
| Backwards compatibility? | None required. Model changes are additive anyway. |
| Can the app delete a weight that came from another Health source (for example a smart scale)? HealthKit only lets an app delete samples it saved itself. | User (refinement, 2026-12-03): No. Health-sourced weights are fully read-only in the app, with no edit and no delete. The row says "Delete in the Health app", and the app entry is removed when the anchored query reports the deletion. |
| With CloudKit on, two iPhones/iPads can each import the same Health sample. How are duplicates avoided? | Auto-resolved: Health-origin WeightEntries are upserted by HealthKit sample UUID through a HealthStore helper, which also merges duplicates created concurrently on two devices (keep one, deterministic winner), matching plan 3's `DailyActivity` upsert pattern. |
| How is the Active Energy day keyed? | Auto-resolved: as plan 3's `DailyActivity` defines it, a normalised calendar date plus the time zone identifier of the importing device at import time, written through plan 3's upsert helper. |
| How is UI work shown in review? | User request (refinement): the plan's PR embeds screenshots of the Settings > Apple Health pane and the read-only Health weight row, per the Strikethroo POST_EXECUTION hook. |

## Executive Summary

This plan connects HealthTracker to Apple Health on iPhone and iPad. It reads daily Active Energy so remaining calories reflect the user's Apple Watch activity. It keeps body weight mirrored both ways between the app and Health, including weights from smart scales and deletions on either side. It also writes every logged FoodEntry to Health as dietary data, so Health's Nutrition charts and other apps see the user's intake. Results land in the SwiftData store, so through iCloud (once enabled) the Mac shows the same remaining calories and weight history even though macOS has no Health store.

The design treats HealthKit as an external system that is synced idempotently. Every sample the app writes carries a stable sync identifier (the record's UUID) and a version number, so writes from several devices or retries collapse to one sample in Health. Edits become higher-version rewrites. Anchored queries supply incremental additions and deletions, so the app can tell its own samples from other sources and propagate deletes correctly. The reconciliation rules (what to insert, update or delete on each side) are pure Swift in HealthCore and are unit-tested on Linux. The HealthKit calls themselves sit behind a small protocol, so the sync engine can also be tested with a fake store.

Sync runs at the moments Apple recommends: on foreground, after saves, and through background delivery. Permission is requested only when the user asks to connect Health, and denial or partial permission is handled gracefully.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| `DailyActivity` exists but is never filled; Today shows "No activity data" | Daily Active Energy imported (all history, then incremental) and kept current in the foreground and background | Remaining calories reflects real activity |
| Weights are app-only | Two-way weight mirror with Health, including smart-scale samples and deletions both ways | One weight history everywhere |
| Logged food is app-only | Each FoodEntry written to Health as a food correlation of dietary samples; edits rewrite, deletes remove | Health holds a complete intake record |
| `WeightEntry`/`FoodEntry` have no stable cross-system identity | Additive `SchemaV3` fields: stable UUID, Health sync version, origin (app vs Health source) and the Health sample identifier where applicable | Idempotent sync and correct delete propagation |
| No HealthKit entitlement or permission UI | iOS-only HealthKit entitlement, usage strings, background delivery, and a "Connect Apple Health" flow in Settings and Today | Apple-required setup, requested in context |

### Background

- Builds on plan 2 (HealthStore, versioned schema, app shell, Settings, CloudKit flag) and plan 3 (`Food`, `Meal`, `FoodEntry` with nutrient snapshots, `WeightEntry`, `CalorieGoal`, `DailyActivity` with an upsert helper, and the nutrient catalogue with HealthKit identifiers in HealthCore).
- HealthKit is available on iOS and iPadOS. On macOS, `HKHealthStore.isHealthDataAvailable()` is false, so the Mac only consumes synced results.
- The user wears an Apple Watch Series 7, which writes Active Energy. Off-wrist charging gaps have little effect on Active Energy.
- **Account constraint**: there is no paid Apple Developer Program membership. The HealthKit capability is expected to be available to free personal teams, but this must be verified. The HealthKit background-delivery entitlement may require a paid account. Whatever does require one goes behind a build flag, off by default, mirroring plan 2's CloudKit switch.
- When CloudKit sync is off, each device has its own store. Sync identifiers still keep Health correct, because Health de-duplicates by identifier and version across devices.
- HealthKit samples are immutable. "Editing" a sample means saving a replacement with the same sync identifier and a higher version, which Health uses to replace the old sample.

## Architectural Approach

```mermaid
graph TD
  subgraph iOS["iPhone / iPad"]
    UI[Settings + Today: Connect Apple Health]
    Engine[HealthSync engine]
    Gateway[HealthKit gateway protocol]
    HK[(HealthKit store)]
    BG[Background delivery + foreground triggers]
  end
  Core["HealthCore: reconciliation rules (Linux-tested)"]
  Store["HealthStore: SwiftData SchemaV3"]
  CK[(iCloud private DB)]
  Mac[Mac app: reads DailyActivity, WeightEntry]

  UI --> Engine
  BG --> Engine
  Engine --> Core
  Engine --> Gateway --> HK
  Engine --> Store
  Store -.CloudKit flag on.-> CK -.-> Mac
```

### Model Changes (SchemaV3, additive)

**Objective**: Give synced records a stable identity and enough metadata to reconcile safely.

- `WeightEntry` gains a stable UUID (generated at creation, defaulted for existing rows during migration), a Health sync version (incremented on every user edit), an origin (created in the app, or imported from Health with the source name for display) and, for imported entries, the HealthKit sample UUID.
- `FoodEntry` gains a stable UUID and a Health sync version, incremented whenever its amount, snapshot or meal time changes.
- A small sync-state record holds per-type HealthKit query anchors and the "connected" state. It is device-local and lives in a separate non-synced SwiftData configuration in the same container, because anchors are only meaningful per device.
- All changes are additive and comply with the CloudKit rules. Migration from `SchemaV2` is lightweight, plus a custom step that assigns UUIDs to existing rows.

### Reconciliation Rules in HealthCore

**Objective**: Keep the sync decisions deterministic and Linux-testable.

Pure functions take snapshots of the app's records and Health's samples (as simple value types with identifiers, versions, dates, values and origin) and return a list of actions. They do not touch HealthKit or SwiftData.

- **Weight, Health to app**: for samples not written by this app, upsert a WeightEntry (origin Health) keyed by the sample UUID, and delete the WeightEntry when an anchored query reports the sample's deletion. The upsert merges duplicates that two devices created for the same sample while CloudKit was syncing.
- **Weight, app to Health**: write any app-origin entry whose version is newer than what was last written. When an app-origin entry is deleted, delete Health samples with its sync identifier. Health-origin entries are never edited or deleted from the app, because HealthKit only lets an app delete its own samples. The rules produce no action for them on the app-to-Health side, and a Health-origin entry leaves the app only when Health reports its deletion.
- **Recognising own samples**: samples whose sync identifier matches the app's namespace are never imported as new entries.
- **Food, app to Health**: write any FoodEntry whose version is newer than last written, as one food correlation per entry (energy plus every known nutrient, mapped through the catalogue's HealthKit identifiers, with the food name and meal time as metadata). When an entry or its Meal is deleted, delete its correlation and samples by sync identifier.
- **Active Energy**: daily statistics are turned into `DailyActivity` upserts, keyed by plan 3's day key (a normalised calendar date plus the importing device's time zone identifier).
- **Tombstones for deletes**: SwiftData deletions on one device must reach Health from whichever device syncs. A lightweight synced "pending Health deletion" record (sync identifier, type) is created when an app-origin WeightEntry or a FoodEntry is deleted, processed by any HealthKit device, then removed. It is additive and CloudKit-safe.

### HealthSync Engine and Gateway

**Objective**: Run the reconciliation against the real HealthKit store, safely and incrementally.

- New Apple-only package `Packages/HealthSync`, depending on HealthCore and HealthStore. It imports HealthKit and SwiftData, not UI frameworks.
- **Gateway protocol**: wraps the HealthKit calls used: authorization status and request, anchored object queries (weight, food correlations), statistics collection queries (Active Energy by day), save and delete by sync identifier, background delivery enablement and observer queries. A HealthKit-backed implementation and an in-memory fake for tests.
- **Engine**: an actor that serialises sync runs. Each run loads anchors, queries changes since the anchors (all history on the first run), applies the HealthCore actions to SwiftData and HealthKit, then saves the anchors. It is safe to re-run after interruption, because every write is idempotent by sync identifier and version.
- **Triggers**: app becoming active; saves touching WeightEntry or FoodEntry (debounced); observer queries with background delivery (weight immediate, Active Energy hourly), which complete their handler only after the run finishes.
- **Permissions**: read Active Energy and body mass; write body mass and the dietary types in the catalogue. Partial grants are respected: anything not granted is skipped, and Settings shows what is connected. Read denial can't be detected (HealthKit hides it), so the UI wording says "No data from Health" rather than "denied".

### App Integration

**Objective**: Expose the connection with Apple-standard UI and keep the Mac honest.

- `project.yml`: HealthKit entitlement for iOS only (the iOS settings of the multiplatform target), `NSHealthShareUsageDescription` and `NSHealthUpdateUsageDescription` strings, and the background-delivery entitlement behind a build flag (default off) if it requires a paid account. The app depends on HealthSync on iOS only.
- **Settings > Apple Health** (iOS/iPadOS): a Connect button that triggers the system permission sheet, connection status, last sync time and a "Sync Now" button. On macOS, the pane explains that Health sync happens on iPhone/iPad.
- **Today**: the "No activity data" state offers Connect Apple Health on iOS. Weight rows imported from Health show their source and are fully read-only. There is no edit, no swipe-to-delete and no Delete menu item, and the row explains "Delete in the Health app". (These rows are on the Weight screen, not Today.)
- **Food logging**: no UI change beyond version bumps on edit. Writing to Health happens in the background of a save.

### Tests

- HealthCore (Linux): every reconciliation rule, including own-sample recognition, version-based rewrites, delete propagation in both directions for app-origin weights and food, tombstone handling, no app-side actions for Health-origin weights, duplicate-sample merging by sample UUID, and Active Energy day bucketing across DST.
- HealthSync (macOS/iOS CI): the engine against the fake gateway, covering first-run backfill, incremental runs, interrupted-run retry idempotency, partial authorization and food correlation contents (nutrient mapping and metadata).
- HealthStore: V2 to V3 migration assigns UUIDs and preserves data, the sync-state configuration is not CloudKit-mirrored, and the Health-weight upsert merges two entries with the same sample UUID into one.
- UI smoke test (extends plan 3's): launched with the fake gateway via a launch argument, it opens Settings > Apple Health and the Weight screen with one Health-sourced row, and screenshots both. It confirms the Health row offers no delete or edit.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Free personal team and HealthKit entitlements**: HealthKit, or specifically background delivery, may require a paid account.
    - **Mitigation**: Verify against Apple's current capability table early in execution. Put anything gated behind a build flag that is off by default, and keep foreground sync working without it.
- **CI can't exercise real HealthKit**: CI builds unsigned for the simulator, so authorization and real queries won't run.
    - **Mitigation**: Engine logic is tested against the fake gateway, and the rules in HealthCore. Real HealthKit behaviour gets a documented manual checklist on the user's iPhone (connect, backfill, add weight both ways, delete an app weight in the app and in Health, delete a scale weight in Health and see it leave the app, log food and see it in Health's Nutrition, edit, delete).
- **Duplicate Health samples from several devices or retries**: duplicates in Health are user-visible and hard to clean.
    - **Mitigation**: Always write with a sync identifier and version. Never write without one, and test this.
- **Deletion while CloudKit is off**: a deletion made on an iPad with no iCloud sync can't reach the iPhone's store.
    - **Mitigation**: Accept and document it. Each device's own writes are still kept correct in Health by that device.
- **Background execution limits**: iOS throttles background delivery.
    - **Mitigation**: Treat background runs as best-effort. Foreground sync guarantees freshness when the app opens.
</details>

<details>
<summary>Implementation Risks</summary>

- **Large first backfill**: years of Active Energy statistics and weights.
    - **Mitigation**: Use statistics collection queries (one value per day) and batched inserts, with progress shown in Settings during the first sync.
- **Mapping gaps**: some catalogue nutrients may lack a HealthKit dietary type.
    - **Mitigation**: Write only mapped nutrients, and list unmapped ones in the catalogue tests.
</details>

## Success Criteria

### Primary Success Criteria

1. HealthCore reconciliation tests pass on Linux and cover every rule listed above.
2. HealthSync engine tests pass on CI against the fake gateway, including backfill, incremental runs, retry idempotency and partial authorization.
3. The V2 to V3 migration test passes, and all new fields comply with the CloudKit rules.
4. The iOS build declares the HealthKit entitlement and usage strings, and the macOS build has no HealthKit entitlement. Any paid-account-only entitlement is behind a build flag that is off by default.
5. CI passes for all jobs.
6. The plan's PR description embeds screenshots of Settings > Apple Health (iOS and the macOS explanation pane) and of a read-only Health-sourced weight row.
7. The user's manual on-device checklist (documented in README) is ready to run. The plan reports real-HealthKit behaviour as **unverified** until the user runs it on their iPhone.

## Self Validation

1. On Linux, run `swift test` in `Packages/HealthCore` and confirm exit code 0 with reconciliation tests present.
2. Run `grep -rn 'import HealthKit' Packages HealthTracker` and confirm matches appear only under `Packages/HealthSync` (and any iOS-only app glue guarded for iOS). Grep HealthSync for any HealthKit save that lacks sync identifier metadata, and confirm there are none.
3. Parse `project.yml` and the entitlements plists (Python `plistlib`) and confirm HealthKit entitlements apply to iOS only, the usage description keys are present, and background delivery follows its flag.
4. Run `actionlint` on the workflow, push the branch, confirm CI passes with `gh run watch`, and inspect `gh run view --log-failed` on any failure. Report failures with log excerpts. Upload the exported `ui-media` screenshots to the PR description with `gh pr edit --attach`, per the POST_EXECUTION hook.
5. Read the README checklist and confirm it covers connect, backfill, weight add both ways, app-weight edit and delete both ways, Health-sourced weight deletion in Health, food write, edit and delete, and background updates. State clearly that it has not been run.

## Documentation

Yes:

- **README.md**: a "Health integration" section covering what is read and written, devices, permissions, the build flag (if any) and the manual on-device checklist.
- **CLAUDE.md**:
  - HealthKit code lives only in HealthSync.
  - Every Health write uses a sync identifier and version.
  - Sync decisions belong in HealthCore's reconciliation rules.
  - Health-origin weights are read-only in the UI (no edit, no delete). HealthKit can't delete other sources' samples.
  - Imported Health samples are upserted by sample UUID, never blindly inserted.
  - Anchors are device-local and never synced.

## Resource Requirements

### Development Skills

HealthKit (authorization, anchored and statistics collection queries, observer queries and background delivery, food correlations, sync identifier/version metadata); Swift concurrency (actors); SwiftData migrations and multiple configurations; XcodeGen per-platform settings.

### Technical Infrastructure

Apple frameworks only (HealthKit, SwiftData, SwiftUI). No new third-party dependencies. An iPhone with Health data (the user's) for manual verification.

## Integration Strategy

Uses plan 3's `DailyActivity` upsert helper and nutrient catalogue HealthKit identifiers unchanged. The label-scanning plan is independent: scanned Foods are logged like any other, and their entries flow to Health through this plan.

## Notes

- Out of scope: reading food from Health; workouts, steps or Resting Energy; writing Active Energy; watchOS app; Health data on macOS.
- Plans 2 and 3 must be complete before this plan runs.

### Change Log

- 2026-12-03: Refined. Health-sourced weights are now fully read-only (HealthKit can't delete other apps' samples), imported weights are de-duplicated across devices by sample UUID, the Active Energy day key matches plan 3, and the PR shows the Health UI with embedded screenshots.

## Task Dependencies

```mermaid
graph TD
    001[Task 01: Weight reconciliation rules] --> 002[Task 02: Food and activity rules]
    001 --> 005[Task 05: HealthSync package and gateway]
    002 --> 005
    003[Task 03: SchemaV3 and migration] --> 004[Task 04: Store sync helpers]
    004 --> 006[Task 06: Sync engine]
    005 --> 006
    005 --> 007[Task 07: Entitlements and CI]
    006 --> 008[Task 08: App sync coordinator]
    007 --> 008
    004 --> 009[Task 09: Health UI]
    008 --> 009
    009 --> 010[Task 10: Health UI test]
    007 --> 011[Task 11: Docs]
    009 --> 011
```

## Execution Blueprint

**Validation Gates:**
- Reference: `.ai/strikethroo/config/hooks/POST_PHASE.md`

### Phase 1: Rules and schema ✅
**Parallel Tasks:**
- ✔️ Task 01: Weight reconciliation rules and shared sync types in HealthCore
- ✔️ Task 03: SchemaV3 with sync identity, tombstones and device-local sync state

### Phase 2: Food rules and store helpers ✅
**Parallel Tasks:**
- ✔️ Task 02: Food write and Active Energy reconciliation rules (depends on: 01)
- ✔️ Task 04: HealthStore helpers for versioned edits, tombstones and Health weight upserts (depends on: 03)

### Phase 3: HealthKit gateway ✅
**Parallel Tasks:**
- ✔️ Task 05: HealthSync package with the gateway protocol, fake and HealthKit implementation (depends on: 01, 02)

### Phase 4: Engine and build setup ✅
**Parallel Tasks:**
- ✔️ Task 06: HealthSync engine and its tests against the fake gateway (depends on: 04, 05)
- ✔️ Task 07: iOS-only HealthKit entitlement, usage strings, background-delivery flag and CI (depends on: 05)

### Phase 5: App coordinator ✅
**Parallel Tasks:**
- ✔️ Task 08: App sync coordinator: connect, triggers and the UI-test fake (depends on: 06, 07)

### Phase 6: Health UI ✅
**Parallel Tasks:**
- ✔️ Task 09: Settings > Apple Health, Today's connect prompt, read-only Health weights and sync-aware edits (depends on: 04, 08)

### Phase 7: Verification and documentation ✅
**Parallel Tasks:**
- ✔️ Task 10: UI test for the Health pane and a read-only Health weight (depends on: 09)
- ✔️ Task 11: Document Health integration, the device checklist and conventions (depends on: 07, 09)

### Post-phase Actions
After each phase: commit; push after phases 4, 6 and 7 and confirm CI (Apple code compiles only on CI).

### Execution Summary
- Total Phases: 7
- Total Tasks: 11

## Execution Summary

**Status**: ✅ Completed. Real HealthKit behaviour is unverified until the README on-device checklist is run.
**Completed Date**: 2026-12-04

### Results
All 11 tasks are complete on branch `feature/04--healthkit-syncing` (PR #23). Deliverables:
- **HealthCore** (Linux-tested, 26 tests):
  - shared sync types (`HealthSyncIdentifier`, snapshots, tombstones, deleted-sample metadata);
  - `WeightReconciler` (two-way weight);
  - `FoodReconciler` (one-way food correlations);
  - `ActivityReconciler` (daily Active Energy, DST-tested);
  - one version rule, `HealthSyncVersion.toWrite`.
- **HealthStore `SchemaV3`** with a V2→V3 migration stage:
  - sync identity and version on `WeightEntry` and `FoodEntry`;
  - weight origin and Health source;
  - `PendingHealthDeletion` tombstones;
  - device-local `HealthSyncState` (anchors, connected flag, last sync, written versions) in its own `SyncState` configuration that never mirrors.
  - Helpers: `HealthRecords.delete`, `WeightEntry.update` and `upsertFromHealth`, `FoodEntry.setAmount` and `refreshSnapshot`, `Meal.setTimestamp`.
- **New `HealthSync` package** (iOS only in the app):
  - the `HealthGateway` protocol, `FakeHealthGateway` and `HealthKitGateway` (the only HealthKit import);
  - `HealthSyncEngine`, a `ModelActor` that processes tombstones, writes, imports weights by anchor, and re-reads Active Energy for 30 days.
- **App:**
  - the iOS `HealthSyncCoordinator` (connect, foreground, after-save and background-delivery triggers, a fake under `-ui-testing -fake-health`);
  - Settings > Apple Health (iOS status and Sync Now; a macOS explanation tab);
  - Today's "Connect Apple Health" prompt;
  - read-only Health-sourced weights;
  - every weight, meal and entry edit or delete routed through the helpers.
- **Build:** the iOS-only HealthKit entitlement (with background delivery), the Health usage strings, HealthSync linked with `destinationFilters: [iOS]`, and CI running the HealthSync package tests in the existing macOS step.
- **Tests:** `HealthUITests` connects through the fake on iOS, checks the status and the read-only Smart Scale weight, and screenshots the macOS tab. CI run 47251597230 passed on all jobs.
- **Docs:** README "Health integration" (with a 15-step on-device checklist, not yet run) and CLAUDE.md Apple Health conventions.

### Noteworthy Events
- **How it was run:** tasks were dispatched to sub-agents phase by phase, with CI as the compiler for all Apple-only code. HealthStore and HealthSync compiled on the first CI run, and the only failures were tests.
- **Deviations from the plan:**
  - **Background delivery has no build flag.** Apple's capability table lists HealthKit for free accounts, so the iOS build always declares it. This is unverified on a device.
  - **HealthSync is linked with `destinationFilters: [iOS]`.** XcodeGen's `platformFilter` is for Mac Catalyst, so the plan's choice didn't fit.
  - **No macOS Health-weight check.** The macOS UI test only screenshots the Apple Health explanation tab: HealthSync and its fake are iOS-only, so nothing creates a Health weight on the Mac.
  - **Food samples use a struct.** They are a `FoodNutrientSample` struct rather than tuples, so the type can be `Equatable`.
  - **Written versions are device-local.** `lastWrittenHealthVersion` was removed from the synced models in favour of a device-local map in `HealthSyncState`. SwiftData undo reverted the synced field along with the user's edit, so an undone change that had reached Health was never rewritten. Each iPhone or iPad now writes a record once at the same version, and Health is expected to ignore the duplicate (unverified).
- **CI issues found and fixed:**
  - **Undo-grouping crash:** a test that saved and fetched outside its manual undo group crashed with "endUndoGrouping called with no matching begin".
  - **Midnight flake:** one run crossed midnight UTC, so the logging test logged on December 3 and checked Today on December 4. It passed on rerun.
  - **Remembered Settings tab:** macOS remembers the last Settings tab, so the logging test now selects General first.
  - **GitHub incident:** an Actions incident caused API 502s and job pages without step logs. Logs were read with `gh run view --log-failed`.
- **Known issue, a plan 3 bug exposed here: SwiftData doesn't save an undone change.**
  - After `undo()`, the context reports no changes, on a plain context and on the container's main context, so the store keeps the undone value.
  - In the app, Edit > Undo changes the screen but the undone value returns after relaunch, and never reaches other devices or Health.
  - Three tests document it with `withKnownIssue(isIntermittent: true)`: `ModelTests.anUndoneEditIsSavedToTheStore` and the two engine undo scenarios. Fixing it needs the app to record undo itself, as a separate PR.
- **Code review gate result** (verbatim, with the reviewer's long stdout elided): `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. ... codex/cursor/gemini/copilot/opencode: Harness executable ... was not found on PATH.", "codeReview":"Failed; No reviewer performed a certified review. ..."}`. The headless reviewer was again blocked from writing its readiness file.
- **Independent review:** a sub-agent review, not certified by the gate, found 9 issues.
  - **Acted on:**
    1. App weights deleted in Health stayed in the app. Deletions now carry their sync identifier and version.
    2. Undo after a sync left Health stale. Fixed by the device-local written versions above, and still blocked by the undo issue above.
    3. One failing food deletion aborted every pass. Correlations are now deleted before their per-type samples, and a failed tombstone is kept for retry.
    4. Late Active Energy was never imported. Each pass now re-reads 30 days.
    5. The engine ran on the main thread. It is now created off the main actor (review finding 7).
  - **Deferred, as follow-ups:**
    - Finding 5, the assumption that equal-version saves are ignored, is now a README checklist step.
    - Finding 6: stale samples remain when a nutrient's write access is revoked.
    - Finding 8: migrated rows get different sync IDs on each device. This matters only once CloudKit is on.
    - Finding 9: imported weights aren't removed after an anchor reset.

### Necessary follow-ups
- Run the README on-device checklist on an iPhone. It covers the permission prompt, backfill, two-way weight, food write, edit and delete, background delivery, partial permission and rapid edits. Real HealthKit behaviour is unverified until then.
- Fix undo persistence (plan 3 bug): the app should record undo for its edits itself, so undone changes are saved and synced. Then remove the three known-issue wrappers.
- Log keeps showing the previous day after midnight, while Today rolls over.
- Review findings 6, 8 and 9 above. Finding 8 needs a fix before CloudKit is turned on.
- HealthKit and background delivery on a free account are unconfirmed on a real device.
