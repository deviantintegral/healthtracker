---
id: 82
summary: "Let the Apple Watch undo the last food it logged, draw today's calories as a gauge on the Today page, and explain the waiting-for-iPhone state"
created: 2026-12-16
---

# Plan: Apple Watch Glance and Undo

## Original Work Order

> Write Strikethroo plan 82, "Apple Watch glance and undo", from findings W1, W2, W3 (findings-D-crosscutting.md). Coordinator: add an undo message so a mis-tapped watch log can be taken back (new message type in HealthCore Watch/, applied on the iPhone inside edit(undoManager: nil)); add a calorie gauge to the glance, keep three pages; explain the "Open HealthTracker on your iPhone" state. Follow CLAUDE.md watch rules (HealthCore only, no store, the watch never writes data itself; no watch CI job or watch UI tests without asking — flag that as an open row if testing needs it). Plan 48 (watch complications) is open; note overlap.

Findings (UX review, 2026-12-16, code only: there are no watch screenshots in the CI set):

- **W1 (Medium):** "One stray tap logged a food and I can't take it back." A row tap logs and closes the picker; the Log page then shows "Logged" with no Undo.
- **W2 (Low):** "The glance is a column of text." Remaining, Eaten and Goal are three stacked figures with no ring or bar.
- **W3 (Low):** "Open HealthTracker on your iPhone" with no reason. It shows before the first snapshot and again each morning until the iPhone sends today's.

## Plan Clarifications

The plan was written autonomously; the user delegated questions to the coordinator. **Coordinator** rows come from triage.md's coordinator judgements; **(Coordinator)** rows were decided while writing this plan, with the reason.

| Question | Answer |
| --- | --- |
| Add an undo for a watch food log? | **Coordinator (W1):** yes, a new request the iPhone applies. A mis-tap on a wrist is common. |
| Merge the Log page into Today? | **Coordinator (W2):** no. Keep three pages (Today, Log, Weight); add the gauge to Today. |
| How does the iPhone know which entries to delete? | **(Coordinator)** The undo names the original request's ID, not an entry. The iPhone's request ledger (`WatchRequestLedger`, device-local `UserDefaults`) records, for each applied food request, the `syncID`s of the entries it created. `syncID` is stable from insertion, unlike a new model's `PersistentIdentifier`, which is temporary until the save. Naming the request also lets the watch send an undo for a log that is still queued: `transferUserInfo` delivers in order, so the log is applied first. |
| How is the undo applied on the iPhone? | **(Coordinator, from CLAUDE.md)** In `WatchLink`, inside `context.edit(undoManager: nil)`, through `HealthRecords.delete` for each entry still in the store (so Health tombstones are recorded). Every entry with that `syncID` is deleted, in case sync duplicated it. A meal left with no entries is deleted through `HealthRecords.delete(meal)`, as `Meal.moveIn` deletes an emptied source meal, so no stored empty meal remains (CLAUDE.md: empty meals are UI state only). |
| What if the entries were edited or moved on the iPhone since? | **(Coordinator)** They are still deleted, wherever they are. They are the entries that tap created, and the Undo is shown only briefly (next row). |
| How long is Undo offered? | **(Coordinator)** While that food is the Log page's last logged food and its state is Logged or Sent (queued): until another food is logged, the watch app is relaunched (the state is in memory), or the day changes. No timer: it adds a rule without a clear gain. Not offered while sending or after a failure. |
| What if the iPhone can't find the request? | **(Coordinator)** A request the ledger recorded as failed logged nothing, so the undo succeeds with nothing to delete. A request recorded as logged whose entries are all gone (deleted on the iPhone, or an undo sent twice) also succeeds. A request the ledger doesn't know (older than its capacity) fails with a new `WatchLogFailure` whose message says to delete it on the iPhone. |
| Bump `WatchLogRequest.currentFormatVersion`? | **(Coordinator)** No. The new payload case is additive, and the watch app ships inside the iPhone app, so both update together. An older iPhone fails to decode the new case and replies `notSaved`, which the watch shows with undo wording. A bump would make every log fail during a version mismatch, for no gain. |
| Does the ledger change break the stored one? | **(Coordinator)** No: the new entry map decodes as empty when missing, so the stored applied IDs (which stop double logs) are kept. |
| What does the watch say after an undo? | **(Coordinator, from `docs/ui-text.md` glossary: "Delete" for a logged food that is gone)** The button is "Undo"; the result is "Deleted". Undo failures use their own message ("Couldn't undo this. Delete it on your iPhone."), not "Couldn't log this". |
| What does the gauge show? | **(Coordinator)** The complication's figures (`WatchComplication`, plan 48): the same fraction (eaten against the day's allowance, full only when over), the remaining number with "left" or "over" in the centre, and its "1,180 eaten · 2,000 goal" line as one footnote below. Reusing it keeps the face and the app in agreement. Without a goal there is no gauge: Eaten stays the prominent figure, with the existing "Set a calorie goal on your iPhone" line. |
| What does the waiting state say? | **(Coordinator, rule 8 of `docs/ui-text.md`)** Two states instead of one. No snapshot yet: "Waiting for Your iPhone", "Open HealthTracker on your iPhone to send your calories and foods to your watch." Today's page with yesterday's snapshot: "Waiting for Today's Calories", "Open HealthTracker on your iPhone to update them. You can still log food and weight." The exact wording is checked against rules 2, 7 and 8 when implemented. |
| Keep Log and Weight usable from yesterday's snapshot (W3's second half)? | **Verified, no change:** `FoodLogPage` and `WeightLogView` already show their content whenever a snapshot exists, stale or not; only Today hides a stale one. Logs carry their tap time, so they land on the right day. |
| Does the complication's no-data text change? | **(Coordinator)** No. Its rectangular "Open HealthTracker on your iPhone" fits the face and only shows with no snapshot at all; the complication keeps yesterday's figures by design (plan 48). Its code comment that cites the Today page's wording is updated. |
| Watch UI tests or a watch CI job? | **(Coordinator, from CLAUDE.md and plans 47 and 48)** Not needed, so no open row. Rules are HealthCore tests on Linux, the iPhone side is HealthStore tests (macOS job), CI's iPhone build compiles the watch app, and screenshots come from a watchOS simulator on a Mac VM with a temporary, uncommitted patch, as plans 47 and 48 did. |
| Does the Mac rule (menu commands, shortcuts, multiple windows) apply? | **Auto-resolved (refinement):** no. The watch pairs only with the iPhone (README "Apple Watch"; `WatchLink` is iOS-only), and the Mac app gains no feature. |
| What if the same food is logged twice in a row? | **Assumption (refinement):** Undo always names the latest food request, kept beside `lastLoggedFood`; the `states` key is the food's ID, as now, so the label shows the latest request's state only. |
| Which outcomes count as "the request failed" for an undo? | **Auto-resolved (refinement):** the ledger's outcomes (last 20) say a request failed; its IDs (last 100) say it logged. A failed request older than the outcomes list is "unknown" and gets the undo failure message, which is safe: nothing was logged, and the message only sends the user to the iPhone. |
| Backwards compatibility? | **(Coordinator)** Only what's above: the stored ledger keeps decoding, and the request format version stays. No schema or backup change: the ledger is device-local and never backed up. |

## Executive Summary

A stray tap on the watch's food picker logs a food that can only be removed on the iPhone. This plan adds an Undo beside "Logged" for the last food logged from the watch. It sends a new request naming the original log request; the iPhone deletes the entries that request created, through the same Health-safe helpers as everything else, without joining any window's undo history. The watch still writes nothing itself.

The Today page gains a calorie gauge at the top, drawn from the same figures as the complication, with Eaten and Goal on one line below it, so the day's position reads at arm's length. The three pages stay as they are.

The single "Open HealthTracker on your iPhone" message becomes two: one before the iPhone has ever sent anything, and one each morning while Today waits for the iPhone's first snapshot of the day, which also says logging still works.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| A watch food log can't be taken back on the watch. | Undo beside "Logged" (or "Sent…") deletes it on the iPhone. | W1: mis-taps on a wrist are common. |
| `WatchLogRequest.Payload` has `food`, `weight`, `updateWeight`. | Adds `undoFood(requestID:)`. | The iPhone does every write. |
| The ledger keeps applied request IDs and outcomes. | It also keeps each food request's created entry `syncID`s. | So an undo knows what to delete, even for a request applied later. |
| `WatchLogRequest.apply` returns a failure or `nil`. | It also reports the entries a food log created, and applies an undo. | The ledger needs them; the undo logic is HealthStore code tested on macOS. |
| Today: three stacked text figures. | A gauge with what's left in its centre, then "eaten · goal" on one line. | W2: readable at a glance. |
| One "Open HealthTracker on your iPhone" for both no data and yesterday's data. | Two states, each saying why and what to do. | W3, rule 8. |

### Background

- Plan 27 built the watch app; plans 46 and 47 added meals, the picker and weight editing; plan 48 (complications) is **merged** (#271, archived), not open as the work order says. Overlap with plan 48: this plan reuses its `WatchComplication` figures for the gauge and leaves the complication itself unchanged.
- The finding's line numbers predate plan 48: `OpenOnIPhoneView` is now `HealthTrackerWatchApp.swift:58-65`, and the session starts in the app's `init`.
- `FoodEntry.log` (HealthStore `SpokenLogging.swift`) returns the meal and the new entries. `HealthRecords.delete(_ entry:)` records a tombstone and deletes; it doesn't delete an emptied meal.
- `WatchLink.apply(requestData:)` dedupes by request ID, applies inside `edit(undoManager: nil)`, saves again to catch errors, records the outcome and replies with a snapshot. Queued requests report their outcome through the snapshot's `requestOutcomes`.
- `.github/scripts/ui-test-selection.sh` maps `HealthTrackerWatch/` to `SmokeTests` and `HealthTracker/Watch/` to the Log and Foods gate tests; no map change is needed.
- Related plans: **83** (quick calories, "maybe watch") is implemented before this one. If it adds a watch payload that logs entries, the undo covers it as long as its apply path also reports created entries to the ledger; the undo is by request ID, not by payload type. **70** and **72** add the iPhone's Undo banner; they don't touch the watch.

## Architectural Approach

```mermaid
flowchart LR
    subgraph Watch["HealthTrackerWatch (HealthCore only)"]
        Log[Log page: Logged + Undo] -->|WatchLogRequest .undoFood(requestID)| WS[WatchSession]
        Today[Today: gauge from WatchComplication]
    end
    subgraph Core["HealthCore Watch/"]
        Req[WatchLogRequest + failures]
        Led[WatchRequestLedger + entry map]
        St[Glance state rule]
    end
    subgraph Phone["iPhone"]
        WL[WatchLink: decode, edit(undoManager: nil), ledger] --> HS[HealthStore WatchLogRequest.apply]
        HS --> HR[HealthRecords.delete entry / emptied meal]
    end
    WS -->|sendMessage or transferUserInfo| WL
    WL -->|reply + snapshot| WS
```

### HealthCore: the undo message and ledger

**Objective**: Define the undo in the shared message format, with its rules tested on Linux.

- `WatchLogRequest.Payload.undoFood(requestID: UUID)`. `validationFailure` is `nil` for it. Format version unchanged.
- `WatchLogFailure` gains one case for an undo the iPhone can't match (the request is older than the ledger keeps), with the message "Couldn't undo this. Delete it on your iPhone." The watch shows this same message when an undo fails for any other reason (`notSaved`, or an older iPhone that can't read the request), so an undo never says "Couldn't log this". Where the watch picks the message is a small HealthCore function (for a failure and whether it was an undo), so it's tested.
- `WatchRequestLedger` gains a capped map from an applied food request's ID to its entries' `syncID`s (the same capacity as its IDs), a way to record it, and a lookup that answers: entries to delete, nothing to delete (the request failed, or was logged with no entries left), or unknown. The map decodes as empty from a ledger saved before this change.

### HealthStore: applying an undo

**Objective**: Do the deletes through the helpers CLAUDE.md requires, tested against an in-memory store in the macOS job.

- `WatchLogRequest.apply` reports the `syncID`s of the entries a food request created (from `FoodEntry.log`'s result), alongside the failure, so `WatchLink` can record them.
- For `undoFood`, the caller passes the `syncID`s from the ledger. Apply fetches every `FoodEntry` with each `syncID`, deletes each through `HealthRecords.delete`, then deletes any of their meals left with no entries through `HealthRecords.delete(meal)`. Entries already gone are skipped. Nothing else changes.
- Tests in `WatchLoggingTests`: an undo deletes the logged entry and records a food tombstone; it deletes a meal it emptied and keeps a meal with other foods; an entry moved to another meal is still deleted; an undo of entries already deleted succeeds and changes nothing; a food log reports its entries' `syncID`s.

### iPhone app: WatchLink

**Objective**: Wire the ledger and apply together, keeping the existing dedupe and error handling.

- After a food request saves, record its entries' `syncID`s in the ledger with its outcome.
- For an undo: dedupe by the undo's own request ID as today; ask the ledger. Unknown fails with the new failure; nothing to delete succeeds without an edit; otherwise apply inside `context.edit(undoManager: nil)`, then the existing second save and outcome recording. The reply carries a fresh snapshot, so Today updates.

### Watch app: Undo on the Log page

**Objective**: Offer Undo for the last food only, with clear states.

- `WatchSession` keeps the last food request's ID with `lastLoggedFood`, and gains `undoLastFood()`, which sends `undoFood` through the existing `send` path (message when reachable, queued otherwise; always queued while the log itself is still queued, so it arrives after it) under the same `states` key as the food, so the label moves from Logged to the undo's outcome.
- `LogStateLabel` gains a "Deleted" success wording for an undo (as it has "Saved" for a weight edit) and the undo failure wording.
- `FoodLogPage` shows an Undo button (with a VoiceOver label naming the food) under the last food while its state is Logged or queued, it hasn't been undone, and the snapshot's day is today. Logging another food replaces it.

### Watch app: Today gauge and waiting states

**Objective**: Make Today readable at a glance and explain why it's empty.

- With a goal, Today's top is a circular `Gauge` filled with `WatchComplication`'s fraction, the short value and its caption ("left" or "over") in the centre, tinted as the complication is when over, and its detail line ("1,180 eaten · 2,000 goal") as one footnote. Its accessibility label is the complication's. Without a goal: Eaten stays prominent, with the existing hint. The accessibility identifiers `watch-remaining` and `watch-eaten` are kept on the elements that show those figures.
- A HealthCore rule names Today's state from the snapshot and the date: no snapshot, waiting for today (a snapshot from an earlier day), or current. `OpenOnIPhoneView` takes the state's title and description; Log and Weight show it only with no snapshot, as now.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **An undo arrives before its log**: a queued log, then an undo sent by message once the iPhone is reachable, could reach the iPhone first.
    - **Mitigation**: the ledger answers "unknown" and the undo fails with "Delete it on your iPhone", so nothing is lost silently. The watch sends the undo queued (not by message) while the log is still queued, so `transferUserInfo`'s order holds.
- **Temporary model identifiers**: a new entry's `PersistentIdentifier` changes at save.
    - **Mitigation**: the ledger stores `syncID`, which is set at insertion and never changes.
- **Decoding an unknown payload on an older iPhone**:
    - **Mitigation**: it replies `notSaved`; the watch shows the undo failure message. Covered by a HealthCore test that decodes the new case and by the message rule's test.
</details>

<details>
<summary>Implementation Risks</summary>

- **No end-to-end watch test**: paired simulators don't deliver WatchConnectivity messages (plans 46 and 48), and there are no watch UI tests.
    - **Mitigation**: the iPhone side is HealthStore-tested; the watch states are captured with a temporary, uncommitted patch on a Mac VM simulator; the PR records the device round trip as unverified.
- **Overlap with plan 83's watch work**:
    - **Mitigation**: undo is by request ID; the task that changes `apply` checks whether plan 83 added a watch payload and records its entries too.
</details>

## Success Criteria

### Primary Success Criteria
1. A food logged from the watch can be undone from the Log page; on the iPhone the entry is gone, a Health tombstone is recorded, an emptied meal is gone, and no window's Edit > Undo lists it (HealthStore tests).
2. An undo of a queued log, a failed log, an already-deleted entry, or a repeated undo behaves as in the Plan Clarifications table (HealthCore and HealthStore tests).
3. Today shows a gauge with what's left in its centre and one "eaten · goal" line, matching the complication's figures; without a goal it shows Eaten and the hint.
4. Today shows "Waiting for Your iPhone" with no snapshot and "Waiting for Today's Calories" with yesterday's snapshot; Log and Weight stay usable with yesterday's snapshot.
5. `swift test` in `Packages/HealthCore` passes; `scripts/mac-vm/run.sh packages` and `build` pass with no warnings (or exit 75, then CI); CI is green.
6. The PR includes watchOS simulator screenshots, meeting POST_EXECUTION's Demo Readiness: Today with a goal (under and over), without a goal, no snapshot and waiting for today; the Log page with Logged + Undo, Sent + Undo, Deleted, and the undo failure; in one appearance (watchOS apps are dark), and at the largest accessibility text size for Today and the Log page.

## Self Validation

1. Run `cd Packages/HealthCore && swift test` and confirm the new watch tests pass.
2. Run `scripts/mac-vm/run.sh packages` and confirm the HealthStore `WatchLoggingTests` pass; run `scripts/mac-vm/run.sh build` and confirm no warnings. On exit 75, rely on CI.
3. On a Mac VM, with a paired watchOS 26 and iPhone simulator (plan 27's steps), apply a temporary, uncommitted patch that loads sample snapshots (with a goal, over the goal, no goal, yesterday's day, none) and sets the Log page's states, then capture each state in Success Criterion 6 with `xcrun simctl io <watch> screenshot`. Repeat Today and Log at the largest accessibility text size.
4. For the larger text screenshots, set the size with `xcrun simctl ui <watch> content_size accessibility-extra-extra-extra-large`.
5. Inspect each screenshot: the gauge's centre text isn't clipped, the footnote fits on one line at the default size, Undo is reachable without scrolling past the food name, and the waiting texts are complete.
6. Grep that `HealthTrackerWatch/` still imports no HealthStore and inserts or deletes no models, and that `WatchLink`'s undo path runs inside `edit(undoManager: nil)`.

## Documentation

- README "Apple Watch": the Today bullet (gauge, footnote, waiting states) and the Log bullet (Undo), and the paragraph on logging ("Logs from the watch don't join a window's undo history" now also covers undos).
- `docs/ui-text.md`: no change expected; the strings follow its rules and glossary.
- CLAUDE.md: the watch bullet's message list in "Apple Watch" gains the undo request ("`WatchLogRequest` with its undo"), so future work keeps undo in the HealthCore format and applied on the iPhone.

## Resource Requirements

### Development Skills
SwiftUI on watchOS (`Gauge`), WatchConnectivity, SwiftData, Swift Testing.

### Technical Infrastructure
Swift on Linux for HealthCore; a Mac VM with a watchOS 26 simulator runtime for HealthStore tests, the build and screenshots. No new dependencies.

## Notes

- No schema, backup or Health sync format change.
- Entries are found by `syncID` with a `#Predicate`, as `HealthRecords.deleteAfterHealthDeletion` finds a weight.
- Implementation order puts this plan last (after 81); re-check `Watch/` files for changes by plans 83 and 70 before starting.
- 2026-12-16: Refinement (autonomous): recorded the Mac rule, repeated-food and ledger-outcome decisions, the simulator text-size step, and the `syncID` lookup.

## Task Dependencies

```mermaid
graph TD
    001[Task 01: HealthCore undo request, ledger, glance state] --> 002[Task 02: HealthStore apply undo]
    001 --> 003[Task 03: WatchLink wiring]
    002 --> 003
    001 --> 004[Task 04: Watch Undo on Log page]
    001 --> 005[Task 05: Watch Today gauge and waiting states]
    003 --> 006[Task 06: Docs]
    004 --> 006
    005 --> 006
```

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### ✅ Phase 1: Shared format
**Parallel Tasks:**
- ✔️ Task 01: HealthCore undo request, ledger entry map and glance state (completed)

### ✅ Phase 2: iPhone and watch sides
**Parallel Tasks:**
- ✔️ Task 02: HealthStore report logged entries and apply an undo (depends on: 01) (completed)
- ✔️ Task 04: Watch Undo on the Log page (depends on: 01) (completed)
- ✔️ Task 05: Watch Today gauge and waiting states (depends on: 01) (completed)

### ✅ Phase 3: iPhone wiring
**Parallel Tasks:**
- ✔️ Task 03: WatchLink records logged entries and applies undo requests (depends on: 01, 02) (completed)

### ✅ Phase 4: Documentation
**Parallel Tasks:**
- ✔️ Task 06: Document the watch undo, gauge and waiting states (depends on: 03, 04, 05) (completed)

### Post-phase Actions
Simulator screenshots per Self Validation, embedded in the PR per POST_EXECUTION.

### Execution Summary
- Total Phases: 4
- Total Tasks: 6

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-17

### Results

- **HealthCore** (`Watch/`): `WatchLogRequest.Payload.undoFood(requestID:)`, `WatchLogFailure.undoNotFound` and `message(forUndo:)`, `WatchRequestLedger`'s entry map (`record(_:failure:entries:)`, `undoLookup(for:)`), and `WatchGlanceState` with the two waiting states' text. Tested on Linux (495 tests pass).
- **HealthStore**: `WatchLogRequest.apply` returns `WatchApplyResult` (failure and the new entries' `syncID`s) and applies an undo through `HealthRecords.delete`, deleting a meal it empties. `WatchLoggingTests` cover it (197 HealthStore tests pass on a Mac VM).
- **iPhone app**: `WatchLink` records a saved food request's entries in the ledger and answers undo requests from it, inside `edit(undoManager: nil)`.
- **Watch app**: Undo under the last food on the Log page; a ring gauge on Today drawn from `WatchComplication`'s figures with "eaten · goal" below; "Waiting for Your iPhone" and "Waiting for Today's Calories".
- **Docs**: README "Apple Watch" and CLAUDE.md's watch rules.
- Verified on a Mac VM: package tests, the warnings build (macOS, iPhone with the watch app: no warnings), `ios --changed` and `macos --changed`. Watch screenshots were taken on a watchOS 26.4 simulator (Apple Watch Series 11, 42mm) with a temporary, uncommitted patch that loads sample states, at the default and the largest accessibility text size, and are in the PR.

### Noteworthy Events

- **Code review gate** (JSON line, verbatim):

  ```json
  {"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code requires approval before a shell command writes files in this workspace, and the command wasn't approved, so nothing was written.\n\nThis is the command I tried:\n\n```\nprintf 'strikethroo-readiness:c8d46f89-f8d2-41e8-a953-a54cbb8ade7d\\n' > strikethroo-readiness.txt\n```\n\nIt writes exactly that string plus one trailing newline, as UTF-8. If you approve it, or add a permission rule that allows it, I'll run it again and check the file's bytes. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code requires approval before a shell command writes files in this workspace, and the command wasn't approved, so nothing was written. This is the command I tried: ``` printf 'strikethroo-readiness:c8d46f89-f8d2-41e8-a953-a54cbb8ade7d\\n' > strikethroo-readiness.txt ``` It writes exactly that string plus one trailing newline, as UTF-8. If you approve it, or add a permission rule that allows it, I'll run it again and check the file's bytes. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}
  ```

  **Code Review**: Failed; no reviewer performed a certified review (the gate skipped, as the implementer brief expects).
- **Independent review instead** (a fresh general-purpose agent on `git diff origin/main...HEAD`). Fixed: a message that failed after a newer request took its key was dropped instead of queued (a quick second log could lose the first); a queued request now remembers whether it is an undo; a queued log that can't be delivered while its undo waits now says the log failed; the queued label takes whole sentences (ui-text rule 14); a stale comment in `WatchLink`; a test for undoing every entry of a meal. Ignored, with reasons: the iPhone handing a queued log and its undo to the main actor in two tasks (in order in practice; a swap fails safe with "Delete it on your iPhone"); an undo of a log that failed on the iPhone says "Deleted" (the plan's decision); no unit on the gauge's figures (the complication's figures, as the plan asks; issue opened); the fixed 96 pt ring (checked at the largest text size: nothing clips); `WatchLink.apply(requestData:)` has no test (issue opened).
- **Undo is offered by the tap's day, not the snapshot's.** The task said "the snapshot's day is today"; with that, a food logged in the morning before the iPhone sent today's snapshot couldn't be undone. The plan's row says "until the day changes", which the tap's day matches.
- **Stale replies.** A log and its undo share a `states` key, so `WatchSession` now ignores an answer for a request that is no longer the key's latest.
- **Simulator text size.** `simctl ui content_size` isn't supported by the watchOS runtime ("Runtime does not support dynamic text"); the larger-text screenshots used the `-UIPreferredContentSizeCategoryName` launch argument. The VM had no watch simulator device, so a temporary Series 11 (42mm) was created and deleted (Series 12 isn't compatible with the 26.4 runtime).
- Task routing sent every task to `sonnet` sub-agents; none failed.

### Necessary follow-ups

- Try the round trip on a real Apple Watch and iPhone (paired simulators don't deliver WatchConnectivity messages): issue opened.
- Show the energy unit on the Today gauge for kJ users, with the complication: issue opened.
- Move `WatchLink`'s request handling where a test can drive it: issue opened.
- Quick calories from the watch (#342) should report its entries from `apply`, so Undo covers it.
