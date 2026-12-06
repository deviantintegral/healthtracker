---
id: 47
summary: "Let the Apple Watch's Weight screen correct the latest weight entered in HealthTracker, sent to the iPhone as a request and written there through WeightEntry.update"
created: 2026-12-06
---

# Plan: Edit the Latest Weight on the Watch

## Original Work Order

> **#178: Allow editing the weight logged in the watchOS app**
>
> (No body and no comments.)

## Plan Clarifications

The plan was written and refined in autonomous mode while the user was away. Every row says where its answer came from.

| Question | Answer |
| --- | --- |
| Which weight can be edited? | Assumption, from "the weight logged": the latest weight, when it was entered in HealthTracker (on the iPhone, Mac or watch). The Weight screen shows it ("Last: 72.4 kg · Today 7:42") with an Edit button. Older weights aren't listed (the watch keeps no history). |
| Can a weight from Apple Health be edited? | Auto-resolved from CLAUDE.md ("Health-origin weights are read-only in the UI"): no. If the latest weight came from Health, the line shows its source and no Edit button. |
| What can be changed? | Assumption, kept minimal: the value only, with the same Digital Crown picker (steps of 0.1 in the iPhone's unit, starting at the current value). Not the time or note, and no Delete (not asked for). |
| How is the edit written? | Auto-resolved from CLAUDE.md's Apple Watch and Health rules: the watch sends a request; the iPhone applies it with `WeightEntry.update(kilograms:)`, which bumps the Health sync version, inside `edit(undoManager: nil)`, like every watch log. A new `WatchLogRequest.Payload` case `updateWeight(id:kilograms:)` carries the weight's opaque identifier. |
| What if the weight changed or was deleted on the iPhone first? | Assumption: a deleted weight fails with a new `WatchLogFailure.weightNotFound` ("This weight was deleted on your iPhone."). A weight edited elsewhere is overwritten by the later-arriving edit, as any two edits of one record are. A request naming a Health-origin weight is refused with `WatchLogFailure.weightNotEditable` ("Weights from Apple Health can't be changed here."). |
| Can a weight still queued on the watch be edited? | Assumption: no. Edit appears once the iPhone has logged the weight and sent it back in a snapshot, so every edit has an identifier. Until then the existing "Sent, will log when your iPhone is nearby" message shows. |
| Does the snapshot format change? | Auto-resolved from `WatchSnapshot`'s version rule: it gains the latest weight's identifier, time, and whether it's editable, so `currentFormatVersion` is bumped; plan 46 also bumps it, and whichever lands second in the same release keeps the first's number. |
| Is it verified with watch UI tests? | Auto-resolved from CLAUDE.md ("Don't add … watch UI tests without asking") and plan 27: no. HealthCore tests on Linux, HealthStore tests in CI, and simulator screenshots on a Mac VM. |
| Is backwards compatibility needed? | Auto-resolved: no stored data changes; the watch and iPhone ship together, and a mismatched snapshot is rejected by design. |
| What does Undo do on the iPhone? (refinement) | Auto-resolved from README "Apple Watch" ("Logs from the watch don't join a window's undo history, like Siri's"): nothing; the edit isn't in the iPhone's undo history. |

## Executive Summary

The watch can log a weight but can't fix one entered by mistake, so a mis-turned crown means opening the iPhone. This plan shows the latest weight on the watch's Weight screen with an Edit button. Edit opens the same crown picker; Save sends an update request that the iPhone applies to that weight through `WeightEntry.update`, so Apple Health gets the corrected value with a new sync version. Weights from Apple Health stay read-only.

The request, its validation and the failure text are HealthCore code tested on Linux; applying it is HealthStore code tested in CI; the watch UI is SwiftUI, checked with simulator screenshots.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| The watch can only log a new weight. | It can also correct the latest weight entered in HealthTracker. | #178. |
| The snapshot carries only the latest weight's kilograms. | It also carries its identifier, time and whether it's editable. | The watch must name the weight it edits and know whether it may. |
| `WatchLogRequest` logs foods and weights. | It also updates a weight. | One request path, with its queue and outcomes. |

### Background

- `WatchLogRequest` (HealthCore `Watch/`) has `food` and `weight` payloads; `WatchLogRequest.apply` (HealthStore `WatchLogging.swift`) writes them. `WatchSession` queues requests while the iPhone is unreachable and reports outcomes (`LogStateLabel`).
- `WeightEntry.update(kilograms:timestamp:note:)` (HealthStore `HealthSyncRecords.swift`) bumps the sync version; `WeightEntry.origin` tells app from Health weights.

## Architectural Approach

```mermaid
flowchart LR
    S[Snapshot: latest weight id, kg, time, editable] --> W[Watch Weight screen: Last … Edit]
    W --> E[Edit sheet: crown picker, Save]
    E -->|WatchLogRequest.updateWeight| A[iPhone: apply → WeightEntry.update]
    A -->|outcome + next snapshot| W
```

### Formats (HealthCore)

**Objective**: the request and snapshot fields, tested on Linux.

`WatchSnapshot` gains `latestWeight` (opaque ID, kilograms, timestamp, editable) replacing `latestWeightKilograms`, and a version bump. `WatchLogRequest.Payload.updateWeight(id:kilograms:)` with the same range validation as `weight`. `WatchLogFailure.weightNotFound` and `.weightNotEditable` with their messages. A small helper for the "Last" line's text (value in the unit, "Today 7:42" or the date).

### iPhone Side (HealthStore)

**Objective**: apply the edit through the Health-safe helper.

`WatchLogging.snapshot` fills `latestWeight`. `WatchLogRequest.apply` handles `updateWeight`: resolve the identifier, refuse a missing or Health-origin weight, else `WeightEntry.update(kilograms:)`. Duplicate request IDs stay idempotent through the existing ledger.

### Watch UI

**Objective**: the edit control.

`WeightLogView` shows the "Last" line under Log, with Edit when editable (or the Health source when not). Edit opens a sheet with the crown picker started at that weight and Save; the outcome shows with `LogStateLabel` under its own key.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Editing the wrong weight**: a newer weight may arrive from another device between the snapshot and the edit.
    - **Mitigation**: the request names the weight's identifier, not "the latest", so it always edits the one shown.
</details>

<details>
<summary>Implementation Risks</summary>

- **Snapshot version clash with plan 46**: both bump it.
    - **Mitigation**: one bump per release; the second plan to land rebases (Notes).
</details>

## Success Criteria

### Primary Success Criteria

1. The watch's Weight screen shows the latest weight with its time; Edit appears only when it was entered in HealthTracker.
2. Saving an edit changes that weight on the iPhone (same entry, new value, Health sync version bumped) and the watch shows a check, then the new value.
3. Editing a weight deleted on the iPhone shows "This weight was deleted on your iPhone."; a Health weight shows no Edit.
4. `swift test` passes in `Packages/HealthCore` (request round trip, validation, failures, snapshot field); HealthStore tests pass in CI (apply, missing, Health-origin, idempotent repeat); the iPhone build compiles the watch app without warnings.
5. Simulator screenshots of the Weight screen with an editable weight, with a Health weight, the edit sheet, and the outcome, plus a video of an edit reaching the iPhone's Weight list, are in the PR and meet Demo Readiness.

## Self Validation

1. Run `swift test` in `Packages/HealthCore` and confirm the new tests.
2. Run the HealthStore tests (CI, or `scripts/mac-vm/run.sh packages`) and confirm the `updateWeight` apply tests, including `healthSyncVersion` incremented.
3. Run `scripts/mac-vm/run.sh build` and confirm no warnings.
4. On a Mac VM with a paired watchOS 26 and iPhone simulator (plan 27's steps), seed weights with `-seed-trends YES`, log a weight on the watch, edit it, and capture the screens in Success Criteria 5 with `xcrun simctl io`; record the edit with `recordVideo` and screenshot the iPhone's Weight list showing the new value at the original time.
5. Delete that weight on the iPhone, edit from the watch, and capture the failure message.

## Documentation

- README.md, "Apple Watch": the Weight bullet mentions the "Last" line and Edit for weights entered in HealthTracker; remove "editing" from the "No …" sentence only for weights.
- CLAUDE.md: no change (the existing watch and Health rules cover it).

## Resource Requirements

### Development Skills

SwiftUI for watchOS (Digital Crown, sheets), WatchConnectivity, Codable formats, SwiftData and the HealthStore sync helpers.

### Technical Infrastructure

Xcode with the watchOS SDK, a Mac VM with a watchOS 26 simulator runtime for screenshots, Swift on Linux for HealthCore. No new dependencies.

## Notes

### Ordering With Other Plans

- Plan 46 (watch Today meals and picker) and #177 (complications) also change the watch and its snapshot; no required order.

### Out of Scope

Editing older weights, a weight's time or note, deleting weights, and editing foods on the watch.

## Change Log

- 2026-12-06: Created in autonomous mode from #178. No Open rows.
- 2026-12-06: Refined (autonomous baseline review). The request names the weight's identifier rather than "the latest", added the not-editable failure for a weight that became Health-origin, and noted the iPhone undo behaviour.
