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

The plan was first written in autonomous mode, then refined with the user's answers on 2026-12-06. Each row gives its source: "User (2026-12-06)" for the user's answers, "Auto-resolved" for answers confirmed in the code, CLAUDE.md or the README.

| Question | Answer |
| --- | --- |
| Which weight can be edited? | User (2026-12-06): the latest weight only. The Weight screen shows it ("Last: 72.4 kg · Today 7:42"). If it was entered in HealthTracker (on the iPhone, Mac or watch), the line has an Edit button. Older weights aren't listed (the watch keeps no history), and the watch doesn't fall back to an older weight entered in HealthTracker. |
| Can a weight from Apple Health be edited? | User (2026-12-06), matching CLAUDE.md ("Health-origin weights are read-only in the UI"): no. The snapshot's latest weight can be any origin (`WeightEntry.newestFirst`). When it came from Health, the line says so and has no Edit button. |
| What can be changed? | User (2026-12-06): the value only. No delete, and no change to the time or note. |
| How does editing look? | User (2026-12-06): a separate Edit screen (a sheet) with its own Digital Crown picker (steps of 0.1 in the iPhone's unit, starting at the weight being edited) and a Save button. The main picker and its Log button don't change. |
| How is the edit written? | Auto-resolved from CLAUDE.md's Apple Watch and Health rules. The watch sends a request, and the iPhone applies it with `WeightEntry.update(kilograms:)` inside `edit(undoManager: nil)`, like every watch log. `update` bumps the Health sync version. A new `WatchLogRequest.Payload` case `updateWeight(id:kilograms:)` carries the weight's opaque identifier. |
| What if the weight changed or was deleted on the iPhone first? | User (2026-12-06): the watch edit wins. A weight edited elsewhere is overwritten by the edit that arrives later, as two edits of one record already are. A deleted weight fails with a new `WatchLogFailure.weightNotFound` ("This weight was deleted on your iPhone."). A request naming a weight that is now Health-origin is refused with `WatchLogFailure.weightNotEditable` ("Weights from Apple Health can't be changed here."). |
| Can a weight still queued on the watch be edited? | User (2026-12-06): no. Edit appears once the iPhone has logged the weight and sent it back in a snapshot, so every edit has an identifier. Until then the existing "Sent, will log when your iPhone is nearby" message shows. |
| Does the snapshot format change? | Auto-resolved from `WatchSnapshot`'s version rule. The snapshot gains the latest weight's identifier, time and whether it's editable, so `currentFormatVersion` is bumped. Plans 46 and 48 also bump it. If two of them land in one release, the second keeps the first's number. |
| Does the request format version change? | Auto-resolved from `WatchCoding.checkVersion` and `WatchLink.apply(requestData:)`: no, `WatchLogRequest.currentFormatVersion` stays 1. The version check reads only `formatVersion`, so it doesn't reject a new case. Codable decoding would fail on an unknown `updateWeight` case and reply `.notSaved`, but only for a mismatched watch and iPhone, and both ship in one bundle. Adding a case doesn't change how existing requests decode. |
| Is it verified with watch UI tests? | Auto-resolved from CLAUDE.md ("Don't add … watch UI tests without asking") and plan 27: no. HealthCore tests run on Linux, HealthStore tests in CI, and screenshots come from simulators on a Mac VM. |
| Is backwards compatibility needed? | Auto-resolved: no. No stored data changes, the watch and iPhone ship together, and a snapshot with another version is rejected by design. |
| What does Undo do on the iPhone? | Auto-resolved from README "Apple Watch" ("Logs from the watch don't join a window's undo history, like Siri's"): nothing. The edit isn't in the iPhone's undo history. |

## Executive Summary

The watch can log a weight but can't fix one entered by mistake, so a mis-turned crown means opening the iPhone. This plan adds a line under the Weight screen's picker showing the latest weight and its time. When that weight was entered in HealthTracker, the line has an Edit button. Edit opens a separate screen with its own crown picker. Save sends an update request, and the iPhone applies it to that weight through `WeightEntry.update`, so Apple Health gets the corrected value with a new sync version. Only the value changes; the weight's time and note stay as they were, and there's no delete. Weights from Apple Health stay read-only, and a weight still queued on the watch can't be edited until the iPhone has logged it.

HealthCore holds the request, its validation and the failure text, tested on Linux. HealthStore applies the request, tested in CI. The app's `WatchLink` decodes the identifier. The watch UI is SwiftUI, checked with simulator screenshots.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| The watch can only log a new weight. | It can also change the value of the latest weight, if that weight was entered in HealthTracker. | #178. |
| The snapshot carries only the latest weight's kilograms. | It also carries the weight's identifier, time and whether it's editable. | The watch must name the weight it edits and know whether it may. |
| `WatchLogRequest` logs foods and weights. | It also updates a weight. Its format version stays 1. | One request path, with its queue and outcomes. |
| `WatchLink` decodes only a food's identifier. | It also decodes the weight's identifier. | `apply` takes identifiers the caller has already decoded. |

### Background

- `WatchLogRequest` (HealthCore `Watch/`) has `food` and `weight` payloads. `WatchLogRequest.apply(food:timeZone:in:)` (HealthStore `WatchLogging.swift`) writes them, taking a `PersistentIdentifier` the caller has already decoded. The caller is the app's iOS-only `HealthTracker/Watch/WatchLink.swift`. It turns the payload's string into a `PersistentIdentifier` with `EntityID.identifier(from:)` (HealthIntents) and applies the request inside `edit(undoManager: nil)`, with the ledger for idempotency.
- `WatchSnapshotStore.snapshot` takes the latest weight from `WeightEntry.newestFirst` (any origin), and sends only its kilograms. It turns food identifiers into strings with the `foodID` closure, which `WatchLink` sets to `EntityID.string(for:)`.
- `WatchSession` queues requests while the iPhone is unreachable and reports outcomes per key (`LogStateLabel`, `weightKey` for logging).
- `WeightEntry.update(kilograms:timestamp:note:)` (HealthStore `HealthSyncRecords.swift`) bumps the sync version only if something changed, and throws `HealthRecordError.readOnly` for a Health-origin weight. `WeightEntry.origin` tells weights entered in the app from weights imported from Health.

## Architectural Approach

```mermaid
flowchart LR
    S[Snapshot: latest weight id, kg, time, editable] --> W[Watch Weight screen: Last … Edit]
    W --> E[Edit sheet: crown picker, Save]
    E -->|WatchLogRequest.updateWeight| L[iPhone WatchLink: decode weight id]
    L --> A[apply → WeightEntry.update kilograms only]
    A -->|outcome + next snapshot| W
```

### Formats (HealthCore)

**Objective**: the request and snapshot fields, tested on Linux.

- `WatchSnapshot` gains `latestWeight` (opaque ID, kilograms, timestamp, editable), replacing `latestWeightKilograms`, and bumps its version. The main picker still starts from `latestWeight`'s kilograms, whatever its origin.
- `WatchLogRequest.Payload.updateWeight(id:kilograms:)` uses the same range validation as `weight`. `WatchLogRequest.currentFormatVersion` stays 1 (see Plan Clarifications).
- `WatchLogFailure.weightNotFound` and `.weightNotEditable`, with their messages.
- A small helper builds the "Last" line's text: the value in the unit, then "Today 7:42" or the date.

### iPhone Side (HealthStore and WatchLink)

**Objective**: apply the edit through the helper that keeps Health in sync.

- `WatchSnapshotStore.snapshot` fills `latestWeight`, encoding the identifier with a new `weightID` closure (`EntityID.string(for:)` in `WatchLink`, like `foodID`). `editable` is `origin == .app`.
- `WatchLogRequest.apply` gains a `weight: PersistentIdentifier?` parameter next to `food`. For `updateWeight` it does the following:
  - It returns `.weightNotFound` when the identifier is nil or the weight no longer exists.
  - It returns `.weightNotEditable` when `update` throws `readOnly`.
  - Otherwise it calls `WeightEntry.update(kilograms:)`, leaving the time and note unchanged.
- `WatchLink.apply(requestData:)` decodes the `updateWeight` identifier with `EntityID.identifier(from:)` and passes it on.
- A repeated request ID stays idempotent through the existing ledger. An edit overwrites whatever value the weight has when the edit arrives (the watch edit wins).

### Watch UI

**Objective**: the edit control.

- `WeightLogView` shows the "Last" line under Log. When the weight is editable, the line has an Edit button; when it isn't, the line says the weight came from Apple Health. There's no line when no weight exists.
- While a weight log is queued or sending (`weightKey`), the line shows the previous snapshot's weight, and Edit only applies to that weight.
- Edit opens a sheet with its own crown picker, started at that weight, and Save. The outcome shows with `LogStateLabel` under a separate key (for example `weightEditKey`), so it doesn't overwrite the log's state.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Editing the wrong weight**: a newer weight may arrive from another device between the snapshot and the edit.
    - **Mitigation**: the request names the weight's identifier, not "the latest", so it always edits the weight shown.
- **A weight becomes Health-origin between snapshots** (for example, a restore or sync replaces it).
    - **Mitigation**: `apply` maps `HealthRecordError.readOnly` to `.weightNotEditable`, and a HealthStore test covers it.
- **Concurrent edits**: the iPhone and the watch both change the same weight.
    - **Mitigation**: none needed. The watch edit wins, as the user chose, the same as two edits on the iPhone.
</details>

<details>
<summary>Implementation Risks</summary>

- **Snapshot version clash with plans 46 and 48**: each one bumps it.
    - **Mitigation**: one bump per release. The plan that lands second rebases and keeps the first's number (Notes).
- **Identifier encoding drift**: weights and foods must use the same string form.
    - **Mitigation**: both use `EntityID.string(for:)` and `EntityID.identifier(from:)`.
</details>

## Success Criteria

### Primary Success Criteria

1. The watch's Weight screen shows the latest weight with its time. Edit appears only when that weight was entered in HealthTracker and the iPhone has logged it.
2. Saving an edit changes that weight on the iPhone. The entry keeps its identity, `timestamp` and note; `kilograms` has the new value; `healthSyncVersion` goes up by one. The watch shows a check, then the new value.
3. Editing a weight deleted on the iPhone shows "This weight was deleted on your iPhone." A Health weight shows no Edit button. A request for a weight that has become Health-origin is refused with "Weights from Apple Health can't be changed here."
4. `swift test` passes in `Packages/HealthCore`, covering the request round trip, validation, the new failures, the snapshot field and the "Last" text. HealthStore tests pass in CI, covering apply, a missing weight, a Health-origin weight, a weight that became Health-origin, an unchanged timestamp, and an idempotent repeat. The iPhone build compiles the watch app without warnings.
5. The PR includes simulator screenshots of:
    - the Weight screen with an editable weight
    - the Weight screen with a Health weight
    - the Weight screen while a log is queued
    - the edit sheet
    - the success outcome
    - the failure for a deleted weight

   It also includes a video of an edit reaching the iPhone's Weight list. All of these meet Demo Readiness (POST_EXECUTION.md), using realistic seeded weights.

## Self Validation

1. Run `swift test` in `Packages/HealthCore` and confirm the new tests pass.
2. Run the HealthStore tests (CI, or `scripts/mac-vm/run.sh packages`). Confirm the `updateWeight` apply tests pass, including the incremented `healthSyncVersion` and the unchanged `timestamp`.
3. Run `scripts/mac-vm/run.sh build` and confirm no warnings.
4. On a Mac VM with a paired watchOS 26 simulator and iPhone simulator (plan 27's steps):
    1. Seed weights with `-seed-trends YES` and log a weight on the watch.
    2. Edit it, and capture the screens in Success Criteria 5 with `xcrun simctl io`.
    3. Record the edit with `recordVideo`.
    4. Screenshot the iPhone's Weight list, which should show the new value at the original time.
5. Delete that weight on the iPhone, edit it from the watch, and capture the failure message.
6. No XCUITest evidence tests are added, because there are no watch UI tests (CLAUDE.md), and no iPhone or Mac screen changes. The `ui-evidence` label doesn't apply.

## Documentation

- README.md, "Apple Watch":
  - The Weight bullet mentions the "Last" line and Edit, which changes only the value of the latest weight entered in HealthTracker. Weights from Apple Health stay read-only.
  - In the "No …" sentence, narrow "editing" to foods (for example, "no editing foods").
- CLAUDE.md: no change. The existing watch rules (writes go through `WatchLogRequest.apply` inside `edit(undoManager: nil)`) and Health rules (`WeightEntry.update`, read-only Health weights) cover it. AGENTS.md: none in this repository.

## Resource Requirements

### Development Skills

SwiftUI for watchOS (Digital Crown, sheets), WatchConnectivity, Codable formats, SwiftData and the HealthStore sync helpers.

### Technical Infrastructure

Xcode with the watchOS SDK, a Mac VM with a watchOS 26 simulator runtime for screenshots, and Swift on Linux for HealthCore. No new dependencies.

## Integration Strategy

The work lands in one PR, in this order:

1. The HealthCore formats, tested on Linux.
2. The HealthStore snapshot and apply changes, tested in CI or on a Mac VM.
3. `WatchLink` and the watch's Weight screen.

The watch and iPhone apps ship together, so the snapshot version bump needs no migration and the request version stays 1.

## Notes

### Ordering With Other Plans

- Plan 46 (watch Today meals and picker) and plan 48 (complications, #177) also change the watch and bump the snapshot version. There's no required order. If two of them land in one release, the second keeps the first's version number.

### Out of Scope

Editing older weights or a weight still queued on the watch, editing a weight's time or note, deleting weights, and editing foods on the watch.

## Change Log

- 2026-12-06: Created in autonomous mode from #178. No Open rows.
- 2026-12-06: Refined (autonomous baseline review). The request names the weight's identifier rather than "the latest". Added the not-editable failure for a weight that became Health-origin, and noted the iPhone undo behaviour.
- 2026-12-06: Refined with the user's answers (interactive):
  - The latest weight only, with no Edit button for Health weights.
  - The value only, with no delete, time or note changes.
  - A separate Edit sheet with its own crown picker and Save.
  - The watch edit wins.
  - No editing a weight that is still queued.

  Fixed facts and gaps:
  - `apply` gains a weight-identifier parameter, and `WatchLink` decodes it with `EntityID`.
  - `WatchLogRequest.currentFormatVersion` stays 1 (the version check reads only `formatVersion`; an unknown case would fail Codable decoding only in a mismatched pair).
  - Plan 48 is named in the version-bump note.
  - Added a test for a weight that became Health-origin.
  - Success Criterion 2 asserts the unchanged `timestamp` and note.
  - Background notes that the snapshot's latest weight can be any origin.
  - Added Integration Strategy.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### Dependency Diagram

```mermaid
graph TD
    001[Task 001: HealthCore formats] --> 002[Task 002: HealthStore snapshot and apply]
    001 --> 003[Task 003: Watch edit sheet and WatchLink]
    002 --> 003
    003 --> 004[Task 004: README]
```

### ✅ Phase 1: HealthCore Formats
**Parallel Tasks:**
- ✔️ Task 001: Latest weight in the snapshot, the update request and its failures

### ✅ Phase 2: iPhone Store
**Parallel Tasks:**
- ✔️ Task 002: Fill the latest weight and apply updateWeight in HealthStore (depends on: 001)

### ✅ Phase 3: Watch Screen and Link
**Parallel Tasks:**
- ✔️ Task 003: Watch "Last" line, Edit sheet, and WatchLink decoding (depends on: 001, 002)

### ✅ Phase 4: Documentation
**Parallel Tasks:**
- ✔️ Task 004: README "Apple Watch" (depends on: 003)

### Post-phase Actions

### Execution Summary
- Total Phases: 4
- Total Tasks: 4

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-06

### Results
- HealthCore: `WatchSnapshot.latestWeight` (`LatestWeight`: identifier, kilograms, time, `isEditable`) replaces `latestWeightKilograms`. `WatchLogRequest.Payload.updateWeight(id:kilograms:)` uses the weight range check; the request's format version stays 1. New `WatchLogFailure.weightNotFound` and `.weightNotEditable`, and `WatchWeightPicker.lastText` for the "Last: 72.4 kg · Today 7:42" line.
- HealthStore: `WatchSnapshotStore.snapshot` fills `latestWeight` (any origin, editable only when `origin == .app`), and `WatchLogRequest.apply(food:weight:timeZone:in:)` applies `updateWeight` through `WeightEntry.update(kilograms:)`, mapping a missing weight to `.weightNotFound` and `HealthRecordError.readOnly` to `.weightNotEditable`.
- App: `WatchLink` decodes the weight identifier with `EntityID.identifier(from:)`.
- Watch: the Weight page shows the "Last" line with Edit (or "From Apple Health"); Edit opens a sheet with its own crown picker and Save; the outcome shows under `WatchSession.weightEditKey` ("Saved", a failure, or "Sent, will save when your iPhone is nearby").
- README "Apple Watch" updated.

### Noteworthy Events
- Tasks were executed by the plan agent directly rather than by sub-agents, as in plan 46, to keep the formats, store and screens consistent in one pass.
- The snapshot keeps format version 2: plan 46 bumped it and no release has shipped since, so by the plan's rule the second plan keeps the first's number.
- The plan named a separate `weightID` closure; the existing `identifier` closure (`EntityID.string(for:)`) already names foods and meals, so weights use it too, which removes the encoding-drift risk the plan raised.
- Review gate JSON line: `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I couldn't create `strikethroo-readiness.txt`. Claude Code requires approval before a shell command writes a file in this workspace, and the approval wasn't granted, so the file doesn't exist.\n\nI didn't try a different write method, because that would get around the approval check rather than satisfy it.\n\nTo finish this, approve the command when it's offered again, or allow Bash writes in this directory in your permission settings. Then I'll re-run:\n\n```bash\nprintf 'strikethroo-readiness:f772b2bd-e2d8-409d-821a-86c33905be95\\n' > strikethroo-readiness.txt\n```\n\nAfter that I'll check the bytes with `od -c` to confirm the content matches exactly, including the single trailing newline. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I couldn't create `strikethroo-readiness.txt`. Claude Code requires approval before a shell command writes a file in this workspace, and the approval wasn't granted, so the file doesn't exist. I didn't try a different write method, because that would get around the approval check rather than satisfy it. To finish this, approve the command when it's offered again, or allow Bash writes in this directory in your permission settings. Then I'll re-run: ```bash printf 'strikethroo-readiness:f772b2bd-e2d8-409d-821a-86c33905be95\\n' > strikethroo-readiness.txt ``` After that I'll check the bytes with `od -c` to confirm the content matches exactly, including the single trailing newline. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}`
- Independent review (fresh sub-agent over `git diff origin/main...HEAD`): no serious findings. Fixed: Edit is now disabled while an edit is queued (a second edit would hide the first's outcome); a queued edit says "Sent, will save when your iPhone is nearby". Noted rather than changed: the HealthStore test shows a repeated update changes nothing more, while the real duplicate guard is `WatchLink`'s ledger, which has no test (app code); the plan's `weightID` closure drift (above).
- Found while taking screenshots: an edit of a deleted weight comes back with a snapshot whose latest weight is another one, so a failure now stays shown even when the latest weight changed, and logging a new weight clears it.
- Screenshots and a video came from a watchOS 26.4 Series 9 (41 mm) simulator paired with an iPhone 17 (iOS 27.2) simulator on `utm-mac-2`, with a temporary, uncommitted patch that opened the Weight page, scrolled to the bottom, opened the sheet, and sent an edit or a log from launch arguments. The deleted-weight failure came from an edit naming a weight identifier the iPhone's store doesn't have, which takes the same path as a deleted weight. The watch simulator ignores status bar overrides, so its clock shows the guest's time.

### Necessary follow-ups
- Confirm on a real iPhone and Apple Watch that an edit reaches Apple Health with the new value.
