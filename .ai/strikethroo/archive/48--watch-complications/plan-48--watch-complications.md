---
id: 48
summary: "Add WidgetKit complications to the Apple Watch app showing today's calories left, fed from the iPhone's snapshot through an app group, and opening the watch app when tapped"
created: 2026-12-06
---

# Plan: Watch Complications

## Original Work Order

> **#177: Add complications for the Watch app**
>
> (No body and no comments.)

## Plan Clarifications

The plan was first written in autonomous mode; the user answered its open questions and assumptions on 2026-12-06. Rows marked **User (2026-12-06)** are the user's answers; the rest say where their answer came from.

| Question | Answer |
| --- | --- |
| What do the complications show? | **User (2026-12-06)**: calories left only. One widget: Circular, a gauge of eaten against the goal with what's left in the middle; Rectangular, "Left 820 kcal" with eaten and goal; Inline, "820 kcal left"; Corner, the gauge with the number. Without a goal, eaten only. No Log launcher and no weight complication. |
| What happens on tap? | Assumption, following watchOS convention: it opens the watch app on its Today screen. The widget sets a `widgetURL`, and the watch app selects the Today page when it opens that URL, since watchOS may otherwise reopen the last page used. |
| How does the complication get data? | Auto-resolved from CLAUDE.md ("The Apple Watch app links `HealthCore` only … keeps no store") and WidgetKit's design: a watch widget extension can't use WatchConnectivity, so the watch app writes the latest `WatchSnapshot` (already decoded data) to a shared App Group container, and the extension reads it. Only that one snapshot file is stored; it isn't a store of records, and it's replaced on each snapshot. |
| Does the default build gain an entitlement? | **User (2026-12-06)**: yes, an App Group on the watch app and its extension only, in the default build. If a real-device test shows a free personal team can't sign it, the App Group and the extension move behind a `Config/Local.xcconfig` setting, as CloudKit's entitlements are. The group ID comes from one build setting, not a literal, so a personal team that has to change the bundle ID can change it too. |
| What if nobody can test signing on a real device? | **User (2026-12-06)**: the PR records the device check as unverified, an issue tracks it, and the fallback applies once someone tests it and signing fails. The merge doesn't wait for the device check. |
| How does it stay current? | **User (2026-12-06)**: the iPhone pushes updates. When the watch has an active complication (`isComplicationEnabled`), `WatchLink` sends with `transferCurrentComplicationUserInfo`, only when the complication's figures (eaten, goal, remaining, day) changed since the last push, and falls back to the application context when `remainingComplicationUserInfoTransfers` is 0. The watch app handles the WatchConnectivity background task, saves the snapshot and reloads the timelines. |
| What does it show after midnight, before a new snapshot? | **User (2026-12-06)**: the previous day's numbers, until a new snapshot arrives. This differs on purpose from the watch's Today screen, which hides stale totals. There is no midnight timeline entry. |
| What does it show with no snapshot, or a file it can't read? | Auto-resolved: "—". A file from another `WatchSnapshot` format version (plans 46 and 47 may change it) fails to decode and counts as missing until the next snapshot replaces it. |
| Energy unit? | Auto-resolved: the snapshot's `energyUnit` (the iPhone's setting), formatted with the existing `WatchGlanceText`. |
| Where does the code live? | Auto-resolved from CLAUDE.md: the complication's text and gauge values in HealthCore's `Watch/` folder (tested on Linux); a new `HealthTrackerWatchWidgets` widget extension target in `project.yml`, embedded in the watch app, linking `HealthCore` only (never `HealthCoreReferenceData`). |
| How is it verified? | Auto-resolved from CLAUDE.md and plan 27: no watch UI tests or CI job. HealthCore tests on Linux, CI's iPhone build compiles the extension, and screenshots from a watchOS simulator on a Mac VM. |
| Is backwards compatibility needed? | Auto-resolved: new, with no stored data or format change. |
| Smart Stack widgets? | Auto-resolved: on watchOS the same accessory families appear in the Smart Stack; no separate widget is added. |

## Executive Summary

The watch app shows today's calories only when opened. This plan adds one complication, in the circular, rectangular, inline and corner families, so the watch face shows what's left of today's goal (or what's eaten, without a goal) at a glance, and opens the watch app's Today screen when tapped.

WidgetKit extensions can't talk to the iPhone, so the watch app saves its latest snapshot to an App Group container that the extension reads. While a complication is on the face, the iPhone pushes complication updates when the figures change, within watchOS's daily budget, and the watch app receives them in the background. After midnight the complication keeps the previous day's numbers until a new snapshot arrives (the user's choice). The display rules are HealthCore code tested on Linux; the extension is a small SwiftUI target linking HealthCore only. The App Group ships in the default build, with a fallback to a local setting if a free personal team can't sign it.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| No complications. | Calories left on the watch face in four families. | #177. |
| The snapshot lives only in the watch app's memory. | The latest snapshot is also saved to an App Group file the extension reads. | Widget extensions can't use WatchConnectivity. |
| The iPhone sends snapshots in the application context only. | With an active complication, it pushes complication user info when the figures change. | Keeps the face current without opening the app. |
| The watch's WatchConnectivity session starts only when its window appears. | It starts at app launch and handles the background WatchConnectivity task. | A background launch for a complication push must receive and save it. |
| The watch target has no entitlements. | The watch app and extension share an App Group from one build setting. | The extension reads the app's snapshot file. |

### Background

- Plan 27 left complications out of scope; README "Apple Watch" says "No complications".
- `WatchSession` decodes snapshots and starts in the window's `.task` (`HealthTrackerWatchApp.swift`); `TodayGlance` shows them with `WatchGlanceText` and shows "Open HealthTracker on your iPhone" for a stale snapshot. The watch app is a vertical-page `TabView` (Today, Log, Weight) with no page selection.
- `HealthTracker/Watch/WatchLink.swift` sends snapshots with `updateApplicationContext`, 500 ms after any store change (so also on Active Energy updates, which change what's left).
- `project.yml`'s watch target has no entitlements and no xcconfig; its comment says it "has no store and no entitlements".
- `.github/scripts/check-app-bundles.sh` already searches the whole `Watch/HealthTrackerWatch.app` recursively, so an extension in its `PlugIns/` folder is covered by the existing data-file check.
- README "Signing": a personal team may need to change the bundle ID, and the watch app hasn't been installed on a device yet.

## Architectural Approach

```mermaid
flowchart LR
    I[iPhone WatchLink] -->|application context, or complication user info when figures change| W[Watch app WatchSession]
    W -->|background task: save snapshot.json| G[(App Group container)]
    W -->|reloadAllTimelines| X[Widget extension]
    G --> X
    X --> F[Complications: circular, rectangular, inline, corner]
    F -->|widgetURL| T[Watch app Today page]
```

### Display Rules (HealthCore)

**Objective**: testable text and gauge values.

A `WatchComplication` helper turns a snapshot (or none) into the gauge fraction, the main figure, the inline text and the accessibility label, using `WatchGlanceText` (left, over, no goal, kJ). With no snapshot it gives "—". It does not hide an old day's snapshot (Plan Clarifications: after midnight). It also decides whether two snapshots differ in the complication's figures (eaten, goal, remaining, day), for the iPhone's push decision. Tested on Linux.

### Widget Extension (Watch)

**Objective**: the complications.

A `HealthTrackerWatchWidgets` extension with one widget supporting `.accessoryCircular`, `.accessoryRectangular`, `.accessoryInline` and `.accessoryCorner`. Its timeline provider reads the shared snapshot file and returns a single entry; a missing or unreadable file (including another format version) shows "—". The widget sets a `widgetURL` that opens the watch app's Today page. Tinted and full-colour rendering both read clearly.

### Snapshot Hand-off (Watch App and iPhone)

**Objective**: get fresh data to the extension.

- Watch app: the `WCSession` is activated at app launch, not only in the window's `.task`. It handles `.backgroundTask(.watchConnectivity)`, completing it once pending data has been received and saved. `WatchSession` handles `didReceiveUserInfo` snapshots the same as the application context, writes each one to the App Group container (atomic write) and calls `WidgetCenter.shared.reloadAllTimelines()`. `onOpenURL` with the complication's URL selects the Today page.
- iPhone: `WatchLink` keeps sending the application context as today. When `isComplicationEnabled`, and the complication's figures changed since the last complication push, it also sends `transferCurrentComplicationUserInfo`; when `remainingComplicationUserInfoTransfers` is 0 it relies on the application context alone.

### App Group and Signing (project.yml)

**Objective**: share the file between app and extension without hard-coding the group ID.

One build setting (for example `HEALTHTRACKER_WATCH_APP_GROUP`, default `group.ca.furrypaws.healthtracker.watch`), set in an xcconfig both watch targets use and overridable in `Config/Local.xcconfig`, feeds the entitlements file and an Info.plist key that the code reads. The iOS and Mac apps gain no entitlement. Update the watch target's `project.yml` comment ("no store and no entitlements").

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **A free personal team may not sign App Groups**: the project has no paid account, and the watch app hasn't been installed on a device yet.
    - **Mitigation**: the PR records the real-device signing check as unverified and an issue tracks it; the merge doesn't wait for it. If someone tests and signing fails, gate the App Group and the extension behind a `Config/Local.xcconfig` setting, as CloudKit's are.
- **Complication update budget**: watchOS allows about 50 complication transfers a day, and snapshots are sent on every store change, including Active Energy updates.
    - **Mitigation**: push only when the complication's figures changed since the last push; fall back to the application context when `remainingComplicationUserInfoTransfers` is 0.
- **Background delivery**: a complication push wakes the watch app in the background, where its window's `.task` doesn't run.
    - **Mitigation**: activate the session at launch and handle the WatchConnectivity background task.
- **Showing yesterday's numbers after midnight**: the user's choice, unlike the Today screen.
    - **Mitigation**: documented in README so it isn't mistaken for a bug.
</details>

<details>
<summary>Implementation Risks</summary>

- **Bundle check**: a new embedded target could pull in data files.
    - **Mitigation**: link HealthCore only. The existing recursive check of the watch app already covers the extension; add only a check that the extension is present.
- **Overlap with plans 46 and 47**: they change `WatchSnapshot`.
    - **Mitigation**: this plan adds no snapshot field; a saved file of another format version shows "—" until the next snapshot. Rebase on whichever lands first.
</details>

## Success Criteria

### Primary Success Criteria

1. The watch app offers a HealthTracker complication in the circular, rectangular, inline and corner families, showing calories left against the goal (eaten without a goal) in the iPhone's unit, and "—" with no readable snapshot.
2. After logging a food on the iPhone, an active complication updates without opening the watch app (within watchOS's budget). After midnight it keeps the previous day's numbers until a new snapshot arrives.
3. Tapping a complication opens the watch app on its Today page.
4. `swift test` passes in `Packages/HealthCore` with the display and push-decision tests; CI's iPhone build compiles the extension without warnings, and `check-app-bundles.sh` confirms the extension is present and no data files are in the watch app or extension.
5. Simulator screenshots of each family on a watch face (with a goal, without one, over the goal, and no snapshot), and a short video of an iPhone log updating the face, are in the PR and meet Demo Readiness.
6. The PR states whether a personal team could sign the App Group on a real device, or that it is unverified with a tracking issue.

## Self Validation

1. Run `swift test` in `Packages/HealthCore` and confirm the complication rule tests (remaining, over, no goal, kJ, no snapshot, an old day's snapshot still shown, and the push decision: changed figures push, unchanged don't).
2. Run `scripts/mac-vm/run.sh build` and confirm no warnings; run `check-app-bundles.sh ios` on its products and confirm the extension exists and holds no `.json` or `.bin` files.
3. On a Mac VM with a paired watchOS 26 and iPhone simulator (plan 27's steps), seed with `-seed-quick-logging YES`, add each family to a face, and capture with `xcrun simctl io <watch> screenshot`; log a food on the iPhone with the watch app in the background and record the face updating with `recordVideo`.
4. Tap the complication after leaving the watch app on the Log page and confirm it opens on Today.
5. Delete or corrupt the App Group snapshot file (or start with none) and capture the "—" state.
6. Record in the PR whether a personal team could sign the App Group on a real device; if not checked, say it is unverified and open the tracking issue.

## Documentation

- README.md, "Apple Watch": a Complications bullet (families, what they show, that after midnight they keep the previous day's numbers until the iPhone sends new ones, "—" with no data, tap opens Today); remove "complications" from the "No …" sentence. In signing setup: the App Group setting and how to change it alongside the bundle ID.
- CLAUDE.md, Apple Watch rules: the widget extension links HealthCore only; the watch app saves only the latest snapshot to the App Group for it; the group ID comes from the build setting.
- `project.yml`: the watch target's comment no longer says "no entitlements".
- AGENTS.md: none (CLAUDE.md is the agent file).

## Resource Requirements

### Development Skills

WidgetKit accessory families on watchOS, timeline providers, App Groups, WatchConnectivity complication transfers and background tasks, XcodeGen app extension targets and xcconfig settings.

### Technical Infrastructure

Xcode with the watchOS SDK, a Mac VM with a watchOS 26 simulator runtime, a real Apple Watch for the signing check (optional; unverified if unavailable), Swift on Linux. No new dependencies.

## Integration Strategy

The complication sits alongside the existing watch app: the snapshot format and the iPhone's application-context path are unchanged, so a watch without the complication behaves as before. The extension is embedded in the watch app only, which stays embedded in the iOS app only. Plans 46 and 47 can land before or after; whichever lands second rebases.

## Notes

### Ordering With Other Plans

- Plans 46 (watch Today meals and picker) and 47 (edit the latest weight on the watch) also change the watch; no required order.

### Out of Scope

Log launcher and weight complications (the user chose calories only), iPhone Home Screen or Lock Screen widgets, and interactive widgets.

## Change Log

- 2026-12-06: Created in autonomous mode from #177. One Open row (what the complications show).
- 2026-12-06: Refined (autonomous baseline review). Added the App Group signing risk with a flag fallback, the stale midnight entry, the complication transfer budget, and the bundle check for the new extension.
- 2026-12-06: Refined with the user's answers (interactive): calories left only; App Group in the default build with a Local.xcconfig fallback, merging with the device check unverified and tracked by an issue; iPhone pushes on real changes with a budget fallback; previous day's numbers kept after midnight (midnight "—" entry removed). Added the WatchConnectivity background task, the group ID build setting, the `widgetURL` to Today, "—" for an unreadable file, the existing recursive bundle check, the `project.yml` comment, and Integration Strategy.
- 2026-12-09: Tasks generated (6) and Execution Blueprint added.

## Task Dependencies

```mermaid
graph TD
    001[Task 001: Complication rules in HealthCore] --> 003[Task 003: Complication widget]
    002[Task 002: Extension target and App Group] --> 003
    002 --> 004[Task 004: Watch app hand-off and open Today]
    001 --> 005[Task 005: iPhone complication push]
    002 --> 006[Task 006: Documentation]
    003 --> 006
    004 --> 006
    005 --> 006
```

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### ✅ Phase 1: Rules and project setup
**Parallel Tasks:**
- ✔️ Task 001: Complication display and push rules in HealthCore
- ✔️ Task 002: Widget extension target, App Group setting and shared snapshot file

### ✅ Phase 2: Complication, watch app and iPhone
**Parallel Tasks:**
- ✔️ Task 003: The calories complication widget (depends on: 001, 002)
- ✔️ Task 004: Watch app background snapshots and open Today (depends on: 002)
- ✔️ Task 005: iPhone complication push (depends on: 001)

### ✅ Phase 3: Documentation
**Parallel Tasks:**
- ✔️ Task 006: Document the complications (depends on: 002, 003, 004, 005)

### Post-phase Actions
- ✔️ Task 007: Fix the complication's over and no-data states (added by POST_EXECUTION's Demo Readiness gate)

### Execution Summary
- Total Phases: 3
- Total Tasks: 7 (6 planned, 1 added by the validation gate)

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-09

### Results
The watch app has one Calories complication in the circular, rectangular, inline and corner families (PR #271).
- **What it shows:** what's left of today's goal ("820 left", "120 over"), or what's eaten without a goal, in the iPhone's unit. With no snapshot it shows "—", and the rectangular family says "Open HealthTracker on your iPhone". A tap opens Today.
- **Display rules:** HealthCore's `WatchComplication` (Linux-tested) holds the text, the gauge (eaten against the day's allowance) and the push decision. The push decision compares whole numbers as shown.
- **Extension and App Group:** the `HealthTrackerWatchWidgets` extension links HealthCore only and reads the latest snapshot from an App Group file. The group is set by `HEALTHTRACKER_WATCH_APP_GROUP` in `Config/HealthTrackerWatch.xcconfig`.
- **Watch app:** it activates WatchConnectivity at launch, handles the `.watchConnectivity` background task, saves accepted snapshots to the group, and reloads timelines only when the figures change.
- **iPhone:** it pushes `transferCurrentComplicationUserInfo` when the figures change, within the budget.
- **Also changed:** the README and CLAUDE.md, and `check-app-bundles.sh` now checks that the extension is present.

Verification:
- HealthCore `swift test` on Linux passed (413 + 31 tests).
- `scripts/mac-vm/run.sh packages` passed. LabelScanning's OCR test is a known issue in a VM.
- `scripts/mac-vm/run.sh build` built TEST BUILD SUCCEEDED with no warnings on macOS and iPhone.
- Watch-face screenshots from a watchOS 26.4 simulator are in the PR.

### Noteworthy Events
- **Plans 46 and 47 had already landed.** The snapshot is at format version 2 with meals and the latest weight. This plan added no snapshot field.
- **Gauge semantics changed from the first draft.** eaten/goal could show a full ring while the label said calories were left, because Active Energy raises the allowance. The ring now measures eaten against eaten plus what's left, so it's full only when the label says "Over".
- **The one-time cache migration was removed** under POST_EXECUTION's Cleanup rule, since no backwards compatibility is needed. Task 4 had added a read-then-delete of the old Application Support cache. One cache URL remains: the App Group file, or Application Support when there's no group, which covers the signing fallback.
- **The Demo Readiness gate failed on the first screenshots.** Over the goal, circular and corner showed a bare "120" with a full ring, which read as left. No data showed stacked dashes. Task 7 fixed both. A first corner fix ("820 left" on the curve) was cut off, so the word moved to the gauge's far end.
- **How the screenshots were made:** a temporary, uncommitted patch wrote sample snapshots, and the simulator's `face.json` was edited to place the complications. `simctl` can't configure faces. Inline couldn't be placed on a face, so it was rendered in the app. Paired simulators don't deliver the iPhone's snapshots (seen in plan 46), so there's no video of a push updating the face.
- **Code review gate:** it printed this line, verbatim:

  ```json
  {"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. My shell command stopped before it ran because the session needs your approval for any shell command that writes a file in the workspace, and no approval came through.\n\nThis is the command I tried:\n\n```\nprintf 'strikethroo-readiness:3ea504a9-04ae-455e-9078-7156ce6ac9f5\\n' > strikethroo-readiness.txt\n```\n\nIt writes exactly that UTF-8 line with one trailing newline. I'll run it again once you approve it, or once you allow shell writes in this directory, for example with an allow rule in the project's `.claude/settings.json`. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. My shell command stopped before it ran because the session needs your approval for any shell command that writes a file in the workspace, and no approval came through. This is the command I tried: ``` printf 'strikethroo-readiness:3ea504a9-04ae-455e-9078-7156ce6ac9f5\\n' > strikethroo-readiness.txt ``` It writes exactly that UTF-8 line with one trailing newline. I'll run it again once you approve it, or once you allow shell writes in this directory, for example with an allow rule in the project's `.claude/settings.json`. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}
  ```

  No certified review ran, so no findings were recorded.
- **Uncertified independent review:** a fresh agent read the diff instead and reported no high-confidence defects. Acted on:
  - Push budget: `Figures` compared raw doubles, so sub-digit Active Energy changes spent the ~50 daily pushes. Fixed with a test.
  - The background task could exit between `hasContentPending` clearing and the delivery being counted. It now needs two settled polls.
  - A stale `project.yml` comment.
- **Accepted, not changed:** a queued push that later fails isn't retried until the figures change. The application context still carries the snapshot. This is documented in `WatchLink`.

### Necessary follow-ups
- #270: check App Group signing with a free personal team on a real iPhone and Apple Watch. Also check, on the device, that background complication updates arrive and that a tap opens Today. If signing fails, gate the App Group and extension behind `Config/Local.xcconfig`.
- CI must run the full gate suites (a changed `Config/` selects all) once PR #271 is ready.
