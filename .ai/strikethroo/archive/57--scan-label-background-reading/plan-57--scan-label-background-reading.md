---
id: 57
summary: "Make Scan Label from Foods (and the Mac's New Food from Photos…, drop and paste) read the label in the background by default: Read Label queues the photos as a waiting scan in To Review and closes the sheet, reusing the barcode flow's Read Later; Add Food in the Log still reads right away"
created: 2026-12-08
---

# Plan: Scan Label Reads in the Background

## Original Work Order

From issue #118, "Reading labels feels slow on an iPhone 16 Pro" (reopened after #260):

> Or as my wife says "unacceptably slow".
>
> It's about 10-15 seconds for me. Could we:
>
> - Use private cloud compute with the right icloud entitlements?
> - Somehow make this asynchronous? but then confirming / dealing with discrepancies is hard.

The user's direction (2026-12-08), after plan 56 (#260):

> Read in the background is default. Ideally a user has something to do while it's processing. I'm imagining you're scanning 2-3 items for a meal. Perhaps you can keep scanning additional items? Or there's some sort of info the user should put in (like how much they ate?).
>
> I think we have a spinner or something on the foods list to indicate "processing"? And a list of foods to review?
>
> A scan you never review: I think it just stays in the foods list.

## Plan Clarifications

| Question | Answer |
| --- | --- |
| Private Cloud Compute or background reading? | User (2026-12-08): background reading. PCC needs the paid developer account, and the user's comparison with hosted models (about 6–7 s for a label) suggested PCC couldn't be much faster than the on-device 9.4 s plan 56 measured. `HEALTHTRACKER_PCC` stays as it is. |
| Is reading in the background the default? | User (2026-12-08): yes. |
| What does Scan Label do after Read Label? | User (2026-12-08): the scan joins To Review and the sheet closes, like the barcode flow's Read Later. To scan another item, the user taps Scan Label again. Rejected: clearing the sheet for the next item (Scan Another), and asking how much was eaten (a pending log tied to a food that doesn't exist yet). |
| What does Add Food in the Log do? | User (2026-12-08): unchanged. It reads right away, then goes to the review and the amount form, because its purpose is to log the food now. |
| Which other entry points read in the background? | User (2026-12-08, accepted with the Add Food answer): the Mac's File > New Food from Photos…, and dropping or pasting photos on the Foods window, which open the same Scan Label sheet from Foods. |
| Is there also a Read Now option? | User (2026-12-08): no. One button. Add Food is the way to read and log at once. |
| What happens to a scan that's never reviewed? | User (2026-12-08): it stays in To Review indefinitely, with no expiry, until reviewed or dismissed. It only becomes a food when the user reviews and saves it (never auto-saved AI output, per CLAUDE.md). |
| Combine Scan Label and the barcode scanner into one "Scan Food", reading the barcode from the photos, with a third photo for a barcode on another face? | User (2026-12-08): yes, but as a separate plan (58) built on this one. Not in this plan. |
| Is backwards compatibility needed? | Auto-resolved: no. `PendingScan.barcode` is already optional (`SchemaV12.swift`), so a scan without a barcode needs no schema, backup or format change. |
| How does the user see that Read Label worked? | User (2026-12-08, refinement): after queueing, the Foods list that presented the sheet clears its search and its favourites filter if either is hiding To Review, and scrolls to the new scan's row, so its "Reading the label…" row is in view. Only that window's Foods changes; other windows are left alone. Rejected: leaving the list as it is (the sheet could close with no visible sign), and a separate confirmation message. |
| What if the user undoes or dismisses a scan while it's being read? | Auto-resolved (refinement) from `PendingScanRunner.run`: it re-fetches the scan after reading and drops the result unless the scan still exists and is still scanning. No change needed; a UI test covers undo right after Read Label. |
| How long do several queued scans take? | Auto-resolved (refinement) from `PendingScanRunner`: it reads one scan at a time, oldest first, so with two or three items for a meal the last is ready about 10 s per scan after the first starts. Accepted as is: the user isn't waiting on the sheet. README says scans are read one at a time. |
| Does plan 56's early work stay? | Proposed and accepted in the scope review (2026-12-08): the prewarm and early OCR run only where the sheet still reads right away (Add Food). From Foods, the runner reads the stored photos later, so early work there would be thrown away. |

## Executive Summary

Scan Label makes the user wait about 9 seconds after Read Label (plan 56's measurement, almost all of it the on-device model). This plan removes the wait from the common path: in Scan Label from Foods, Read Label stores the photos as a waiting scan and closes the sheet. The label is read in the background, the scan shows "Reading the label…" in Foods' To Review section, and the user reviews the draft there when it's ready, with the same review (Save, Use Existing, Update Existing) the barcode flow uses.

Almost everything already exists. The barcode flow's Read Later queues a `PendingScan` (its barcode is optional), `PendingScanRunner` reads waiting scans one at a time on the device that took the photos (on iOS asking for extra time when the app leaves the foreground and posting a quiet notification when one finishes), and To Review lists them with their state and offers Review Scan, Rescan and Dismiss. This plan points Scan Label's Read Label at the same path when the sheet is opened from Foods. Add Food in the Log keeps reading right away, because it continues to the amount form.

There is no schema change and no new UI beyond the button's behaviour and the docs. The trade-off the issue raised, that dealing with discrepancies later is hard, is answered by the existing review: the draft opens in the food form with Possible Duplicate, exactly as it does now, just later.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Read Label in Scan Label (every entry point) waits for the reading (~9 s), then opens the review | From Foods (Scan Label button, File > New Food from Photos…, drop, paste), Read Label queues a waiting scan and closes the sheet | #118: remove the wait from the common path |
| Add Food's Scan Label reads right away | Unchanged | It goes on to log the food now |
| Scan Label photos are dropped when the sheet closes | From Foods, the photos are stored with the waiting scan (2048 px JPEG, synced and in backups, as barcode scans are) until it's reviewed or dismissed | The runner reads them later |
| `PendingScan` and To Review are described as barcode-only | They also hold Scan Label's scans, which have no barcode | Reuse, no new model |
| Plan 56's prewarm and early OCR run whenever Scan Label is open | They run only when the sheet reads right away (Add Food) | From Foods the work would be thrown away |

### Background

- `CaptureSheet` (`HealthTracker/Scanning/CaptureSheet.swift`) collects the front and panel photos. Read Label sets `reviewing`, which swaps in `ScanReviewSheet` with the sheet's `PreparedLabelScan` (plan 56). It's presented from `FoodsView` (`.scan(start)`, with `initialImages` and `choosesFiles` for the Mac entry points) and from `EntryForm` (Add Food). A "Use Sample Photos" button appears when `LabelScanService` is stubbed for UI tests.
- `BarcodeCaptureSheet.queueDraft(barcode:)` is the pattern to follow: inside `modelContext.edit(undoManager:)` it calls `PendingScan.queue(deviceID: ScanDevice.id, barcode:, frontPhotoData: ScanPhotoData.jpeg(…), panelPhotoData: …)`, then `PendingScanRunner.shared?.runWaitingScans()` and dismisses. When Apple Intelligence is off it still queues, with a notice that the photos wait in To Review; the runner stores `.unavailable` and the review offers filling in from the photos.
- `PendingScanRunner` runs at launch, on iOS scene activation, when the Foods query changes and after each queue. No BGTask: macOS reads only while the app is open.
- To Review (`PendingScansSection`) is hidden while searching or showing favourites only; rows show a spinner while reading on this device, "Scanning on another device" elsewhere.

## Architectural Approach

```mermaid
flowchart LR
    F[Foods: Scan Label / New Food from Photos / drop / paste] --> C[CaptureSheet]
    A[Log: Add Food] --> C
    C -- "from Foods: Read Label" --> Q[PendingScan.queue, no barcode] --> V[Foods clears hiding search or filter, scrolls to the row] --> T[To Review: Review Scan]
    Q --> R[PendingScanRunner reads, one at a time] --> T
    C -- "from Add Food: Read Label" --> S[ScanReviewSheet, reads now] --> E[Amount form]
```

### Scan Label's Read Label queues from Foods
**Objective**: Make Read Label from Foods store the scan and close, with no wait.

`CaptureSheet` gets an explicit choice of what Read Label does, set by the presenter: Foods' `.scan` sheet queues; `EntryForm` reads now. Queueing mirrors `BarcodeCaptureSheet.queueDraft` with no barcode: one undoable `edit(undoManager:)` that queues the `PendingScan`, then `runWaitingScans()`, then dismiss. The sheet's title, slots and Read Label button stay as they are. When Apple Intelligence is unavailable, Scan Label from Foods behaves as the barcode flow does: it still queues, and says the photos will wait in To Review.

After queueing, Foods doesn't select anything (there's no food yet). The presenting Foods list shows the new scan (see Plan Clarifications): if a search or the favourites filter is hiding To Review, it clears them, then scrolls to the new scan's row. To Review's own rule (hidden while searching or showing favourites) is unchanged. The sheet hands the queued scan's identity back to Foods when it closes, so Foods scrolls to the right row even with several scans waiting. On the Mac, only the window that presented the sheet changes.

### Early work only where the sheet reads now
**Objective**: Don't prewarm or OCR work that will be thrown away.

Plan 56's `prepareScan()` and per-photo `update` run only when the sheet reads right away (Add Food). From Foods, the sheet skips them. `EarlyScanWork` and `PreparedLabelScan` are unchanged.

### Docs and tests
**Objective**: Keep README and the UI tests true to the new behaviour.

UI tests for Scan Label from Foods change from "Read Label opens the review" to "Read Label adds a waiting scan to To Review, which reviews and saves", using the stubbed scanner, and a test keeps covering Add Food's read-now path. New gate tests: Read Label from a searched Foods list clears the search and shows the new row; undo right after Read Label removes the waiting scan. Tests that only exercise the capture sheet itself (slots, camera, files, cancelling) are unaffected except where they press Read Label.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Photos are now stored and synced**: Scan Label from Foods used to drop its photos when the sheet closed; now they're kept (2048 px) until review, synced through iCloud and included in backups, like barcode scans.
    - **Mitigation**: State it in README's Privacy paragraph; the existing dismiss and review paths delete the photos.
- **Undo or dismiss while the scan is being read**: the runner could otherwise store a result for a scan that's gone.
    - **Mitigation**: already handled. `PendingScanRunner.run` re-fetches the scan and drops the result unless it still exists and is scanning (see Plan Clarifications). A UI test undoes right after Read Label.
- **Clearing the user's search or filter is surprising**: the user loses what they had typed.
    - **Mitigation**: it happens only when the search or filter is hiding To Review, and only right after the user's own Read Label, in the window that presented the sheet (user's choice, see Plan Clarifications).
- **The Mac reads only while the app is open**: a scan queued and left with the app quit waits until next launch.
    - **Mitigation**: Existing behaviour for barcode scans, documented in To Review; no change.
- **UI tests relied on Read Label opening the review**: several Scan Label tests press Read Label (or Use Sample Photos) and expect the review.
    - **Mitigation**: Update them to review from To Review, and keep Add Food covering the read-now review. The stubbed runner already serves barcode Read Later tests.
</details>

<details>
<summary>Implementation Risks</summary>

- **Two behaviours in one sheet**: easy to queue from Add Food or read now from Foods by mistake.
    - **Mitigation**: The presenter sets the behaviour explicitly (no default that silently picks one), and a UI test covers each.
</details>

## Success Criteria

### Primary Success Criteria
1. From Foods (Scan Label button, and on the Mac File > New Food from Photos…, drop and paste), Read Label closes the sheet at once and a waiting scan appears in To Review, in view (a hiding search or favourites filter is cleared, and the list scrolls to it), reading in the background; reviewing it opens the pre-filled food form with Possible Duplicate, and Save creates the food.
2. Add Food in the Log still reads right away and goes on to the amount form, as before.
3. Read Label from Foods is undoable (the queued scan is removed) and works with Apple Intelligence off (the scan waits with its photos).
4. No schema change; HealthCore tests, package tests and CI pass with no warnings.
5. UI evidence in the PR, on iOS (Simulator) and macOS, light and dark: screenshots of To Review with a scan reading ("Reading the label…"), ready to review, and waiting with Apple Intelligence off; and a video of the flow Scan Label → Read Label → sheet closes → scan ready in To Review → Review Scan → Save. Evidence tests are named `testEvidence…` and switch appearance with `setAppearance(_:in:)`. Sample data: the stubbed scanner's sample photos and draft ("Pineapple Passion Mango Cocktail"), as the existing scan tests use.

## Self Validation

1. Run `swift test` in `Packages/HealthCore` on Linux.
2. On a Mac VM (`scripts/mac-vm/run.sh packages`, `build`, then `macos --changed` and `ios --changed`), or CI if none is free (exit 75), confirm the updated Scan Label and To Review UI tests pass, including Add Food's read-now path.
3. Look at the UI test screenshots and the flow video from CI's `ui-media` artifact (add the `ui-evidence` label if no evidence test class changed) on iOS and macOS: To Review reading, ready and waiting with Apple Intelligence off, and the review sheet opened from To Review. Check each against the Demo Readiness checklist in `POST_EXECUTION.md` and embed them in the PR per its "Pull Request UI Evidence" section.
4. On an Apple Intelligence Mac or iPhone (the user; not CI or the VMs), scan a product from Foods and confirm the sheet closes at once and the draft is ready in To Review about 10 s later. Then scan two more in a row and confirm they're read one after another, each about 10 s after the one before.

## Documentation

- README "Label scanning": Read Label from Foods reads in the background and the draft waits in To Review; Add Food reads right away. The plan 56 paragraph about early work applies to Add Food only.
- README Privacy paragraph: Scan Label photos from Foods are stored and synced until review, as barcode scans' are; only Add Food's are dropped when the sheet closes.
- README data model (`PendingScan`) and "To Review": no longer barcode-only. Scans are read one at a time, and after Read Label, Foods shows the new scan (clearing a search or favourites filter that hides To Review).
- CLAUDE.md: add one rule under label scanning, so later changes keep the split: Scan Label from Foods queues through `PendingScan.queue` and `PendingScanRunner` (never reads in the sheet); only Add Food reads right away.

## Resource Requirements

### Development Skills
SwiftUI on iOS and macOS, SwiftData, XCTest UI tests.

### Technical Infrastructure
The Mac VMs or CI for app builds and UI tests; an Apple Intelligence device for the real-model check.

## Notes

- Plan 58 (separate) will merge Scan Label and the barcode scanner into one "Scan Food" that reads the barcode from the photos, with an optional third photo for a barcode on another face. It builds on this plan.
- Change log:
  - 2026-12-08: Refined (interactive). After Read Label, Foods clears a search or favourites filter that hides To Review and scrolls to the new scan (user). Recorded that undo or dismiss during reading is already handled, and that scans are read one at a time (auto-resolved). Added the matching tests, risks, success criterion and docs.
- Issue #118 stays open until the user decides this resolves it.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### Dependency Diagram

```mermaid
graph TD
    001[Task 001: Queue Scan Label from Foods and reveal the scan] --> 002[Task 002: UI tests and evidence]
    003[Task 003: Document background reading]
```

### ✅ Phase 1: Behaviour and docs
**Parallel Tasks:**
- ✔️ Task 001: Queue Scan Label from Foods and reveal the waiting scan
- ✔️ Task 003: Document background reading for Scan Label

### ✅ Phase 2: UI tests
**Parallel Tasks:**
- ✔️ Task 002: Update Scan Label UI tests and add evidence tests (depends on: 001)

### Post-phase Actions

### Execution Summary
- Total Phases: 2
- Total Tasks: 3

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-08

### Results
Scan Label from Foods (the button, File > New Food from Photos…, drop and paste) now queues a `PendingScan` with no barcode and closes the sheet. `CaptureSheet` takes an explicit `reads: .now | .inBackground`, and plan 56's early work runs only in `.now` (Add Food). With Apple Intelligence off, the sheet still queues and shows `capture-intelligence-notice`. Foods clears a search or favourites filter that hides To Review and scrolls to the new scan. UI tests were updated, and new ones added for search, favourites, undo while reading and Apple Intelligence off, plus light and dark evidence. README and CLAUDE.md were updated. PR #263: CI green on every job; Mac VM `ScanFlowTests` passed 14 tests on macOS and 8 on iOS.

### Noteworthy Events
- Code review gate JSON line (verbatim): `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. ... codex/cursor/gemini/copilot/opencode: Harness executable not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped."}` (the child Claude session was refused permission to write its readiness file).
- In its place, an independent agent reviewed the diff against the plan. It found no app-code defects. Acted on: the scroll waits one runloop so the row exists after a search or filter clears; a favourites-filter reveal test was added; the status checks wait for text; the undo test uses a 20 s stub delay so the undo always lands while reading. Not acted on: `DuplicateFoodTests` reviews an older restored scan after Cmd-Z (the test still passes, and the behaviour is correct).
- The search-clearing test is macOS-only: on iPhone an active search replaces the toolbar, so Scan Label can't be pressed while searching.
- Added the test-only `-stub-label-read-delay` launch argument so tests can see the reading state.
- No video: the suite has no screen recording, so the evidence is screenshots of each step.

### Necessary follow-ups
- The user should check on an Apple Intelligence iPhone or Mac (Self Validation 4) that the sheet closes at once, the draft is ready about 10 s later, and three scans in a row are read one after another.
- Issue #118 stays open until the user decides this resolves it.
