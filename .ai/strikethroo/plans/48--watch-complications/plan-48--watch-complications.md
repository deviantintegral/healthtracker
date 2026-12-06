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

The plan was written and refined in autonomous mode while the user was away. Rows marked **Open — needs user** wait on the user; every other row says where its answer came from.

| Question | Answer |
| --- | --- |
| What do the complications show? | **Open — needs user.** Recommended (A): today's calories, from the snapshot the watch already gets. Circular: a gauge of eaten against the goal with what's left in the middle; Rectangular: "Left 820 kcal" with eaten and goal; Inline: "820 kcal left"; Corner: the gauge with the number. Without a goal, eaten only. (B) adds a separate "Log" launcher complication that opens the watch's Log screen. (C) adds a latest-weight complication. Until answered, the plan assumes (A). |
| What happens on tap? | Assumption, following watchOS convention: it opens the watch app on its Today screen. |
| How does the complication get data? | Auto-resolved from CLAUDE.md ("The Apple Watch app links `HealthCore` only … keeps no store") and WidgetKit's design: a watch widget extension can't use WatchConnectivity, so the watch app writes the latest `WatchSnapshot` (already decoded data) to a shared App Group container, and the extension reads it. Only that one snapshot file is stored; it isn't a store of records, and it's replaced on each snapshot. |
| Does the default build gain an entitlement? | Assumption: yes, an App Group (`group.ca.furrypaws.healthtracker.watch`) on the watch app and its extension only. CLAUDE.md bans iCloud/CloudKit entitlements from the default build, not App Groups. A free personal team must still be able to sign it; that is checked on a real device before the PR merges (see Risks), and if it can't, the entitlement moves behind an xcconfig flag as CloudKit's is. |
| How does it stay current? | Assumption: the watch app reloads the timelines (`WidgetCenter.reloadAllTimelines`) whenever it saves a new snapshot. The iPhone sends a snapshot with `transferCurrentComplicationUserInfo` instead of only the application context when the watch has an active complication (`isComplicationEnabled`), so the complication updates without opening the watch app, within watchOS's daily budget. |
| What does it show for an old snapshot? | Auto-resolved from `WatchSnapshot.isStale`: the timeline has an entry at the next midnight that shows "—" instead of yesterday's numbers, as the Today screen hides stale totals. With no snapshot yet, it shows "—" too. |
| Energy unit? | Auto-resolved: the snapshot's `energyUnit` (the iPhone's setting), formatted with the existing `WatchGlanceText`. |
| Where does the code live? | Auto-resolved from CLAUDE.md: the complication's text and gauge values in HealthCore's `Watch/` folder (tested on Linux); a new `HealthTrackerWatchWidgets` widget extension target in `project.yml`, embedded in the watch app, linking `HealthCore` only (never `HealthCoreReferenceData`), so `check-app-bundles.sh` still passes. |
| How is it verified? | Auto-resolved from CLAUDE.md and plan 27: no watch UI tests or CI job. HealthCore tests on Linux, CI's iPhone build compiles the extension, and screenshots from a watchOS simulator on a Mac VM. |
| Is backwards compatibility needed? | Auto-resolved: new, with no stored data or format change. |
| Smart Stack widgets? (refinement) | Auto-resolved: on watchOS the same accessory families appear in the Smart Stack; no separate widget is added. |

## Executive Summary

The watch app shows today's calories only when opened. This plan adds complications so the watch face shows what's left (or eaten, without a goal) at a glance, in the circular, rectangular, inline and corner families, opening the app when tapped.

WidgetKit extensions can't talk to the iPhone, so the watch app saves its latest snapshot to an App Group container that the extension reads; the iPhone sends complication-priority updates while a complication is active. The display rules are HealthCore code tested on Linux; the extension is a small SwiftUI target linking HealthCore only.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| No complications. | Calories left on the watch face in four families. | #177. |
| The snapshot lives only in the watch app's memory. | The latest snapshot is also saved to an App Group file the extension reads. | Widget extensions can't use WatchConnectivity. |
| The iPhone sends snapshots in the application context only. | With an active complication, it uses complication user info transfers. | Keeps the face current without opening the app. |

### Background

- Plan 27 left complications out of scope; README "Apple Watch" says "No complications".
- `WatchSession` decodes snapshots; `TodayGlance` shows them with `WatchGlanceText`. `HealthTracker/Watch/WatchLink.swift` sends them with `updateApplicationContext`.
- `project.yml`'s watch target has no entitlements today.

## Architectural Approach

```mermaid
flowchart LR
    I[iPhone WatchLink] -->|application context / complication user info| W[Watch app WatchSession]
    W -->|save snapshot.json| G[(App Group container)]
    W -->|reloadAllTimelines| X[Widget extension]
    G --> X
    X --> F[Complications: circular, rectangular, inline, corner]
```

### Display Rules (HealthCore)

**Objective**: testable text and gauge values.

A `WatchComplication` helper turns a snapshot (or none) and a date into the gauge fraction, the main figure, the inline text and the accessibility label, using `WatchGlanceText`; stale or missing snapshots give "—". Tested on Linux.

### Widget Extension (Watch)

**Objective**: the complications.

A `HealthTrackerWatchWidgets` extension with one widget supporting `.accessoryCircular`, `.accessoryRectangular`, `.accessoryInline` and `.accessoryCorner`. Its timeline provider reads the shared snapshot and returns the current entry plus one at the next midnight. Tinted and full-colour rendering both read clearly.

### Snapshot Hand-off (Watch App and iPhone)

**Objective**: get fresh data to the extension.

`WatchSession` writes each received snapshot to the App Group container (atomic write) and reloads timelines. `WatchLink` sends with `transferCurrentComplicationUserInfo` when `isComplicationEnabled`, and the watch handles `didReceiveUserInfo` the same as the application context.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **A free personal team may not sign App Groups**: the project has no paid account.
    - **Mitigation**: before merging, build and install on a real watch with a personal team (or the Mac VM's signing check); if signing fails, gate the App Group and the extension behind an xcconfig flag set in `Config/Local.xcconfig`, and say so in the PR.
- **Complication update budget**: watchOS limits complication transfers per day.
    - **Mitigation**: send them only when the eaten total, goal or day changes; otherwise the application context path is enough.
</details>

<details>
<summary>Implementation Risks</summary>

- **Bundle check**: a new embedded target could pull in data files.
    - **Mitigation**: link HealthCore only; extend `check-app-bundles.sh` to check the extension too.
- **Overlap with plans 46 and 47**: they change `WatchSnapshot`.
    - **Mitigation**: this plan adds no snapshot field; rebase on whichever lands first.
</details>

## Success Criteria

### Primary Success Criteria

1. The watch app offers HealthTracker complications in the circular, rectangular, inline and corner families, showing calories left against the goal (eaten without a goal) in the iPhone's unit.
2. After logging a food on the iPhone, an active complication updates without opening the watch app (within watchOS's budget), and shows "—" after midnight until a new snapshot arrives.
3. Tapping a complication opens the watch app's Today screen.
4. `swift test` passes in `Packages/HealthCore` with the display rule tests; CI's iPhone build compiles the extension without warnings, and `check-app-bundles.sh` confirms no data files in the watch app or extension.
5. Simulator screenshots of each family on a watch face (with a goal, without one, over the goal, and stale), and a short video of an iPhone log updating the face, are in the PR and meet Demo Readiness.

## Self Validation

1. Run `swift test` in `Packages/HealthCore` and confirm the complication rule tests (remaining, over, no goal, stale, no snapshot, kJ).
2. Run `scripts/mac-vm/run.sh build` and confirm no warnings; run `check-app-bundles.sh ios` on its products and confirm the extension holds no `.json` or `.bin` files.
3. On a Mac VM with a paired watchOS 26 and iPhone simulator (plan 27's steps), seed with `-seed-quick-logging YES`, add each complication to a face, and capture with `xcrun simctl io <watch> screenshot`; log a food on the iPhone and record the face updating with `recordVideo`.
4. Set the watch simulator's clock past midnight (or seed a stale snapshot) and capture the "—" state.
5. Record in the PR whether a personal team could sign the App Group on a real device, or that it is unverified.

## Documentation

- README.md, "Apple Watch": a Complications bullet (families, what they show, the stale "—"); remove "complications" from the "No …" sentence; note the App Group in setup if signing needs it.
- CLAUDE.md, Apple Watch rules: the widget extension links HealthCore only; the watch app saves only the latest snapshot to the App Group for it.

## Resource Requirements

### Development Skills

WidgetKit accessory families on watchOS, timeline providers, App Groups, WatchConnectivity complication transfers, XcodeGen app extension targets.

### Technical Infrastructure

Xcode with the watchOS SDK, a Mac VM with a watchOS 26 simulator runtime, a real Apple Watch for the signing check (optional), Swift on Linux. No new dependencies.

## Notes

### Ordering With Other Plans

- Plans 46 (watch Today meals and picker) and 47 (edit the latest weight on the watch) also change the watch; no required order.

### Out of Scope

Complications for weight or quick logging (unless the Open row picks B or C), iPhone Home Screen or Lock Screen widgets, and interactive widgets.

## Change Log

- 2026-12-06: Created in autonomous mode from #177. One Open row (what the complications show).
- 2026-12-06: Refined (autonomous baseline review). Added the App Group signing risk with a flag fallback, the stale midnight entry, the complication transfer budget, and the bundle check for the new extension.
