---
id: 46
summary: "Show today's logged meals and their foods on the Apple Watch's Today screen, and turn the Log screen into a + button that opens a food picker with recent foods and search"
created: 2026-12-06
---

# Plan: Watch Today Meals and Log Picker

## Original Work Order

> **#179: On the watchOS app, show today's logged meals in the Today screen**
>
> Then, "Log" becomes dedicated to logging a new entry, with a plus button to open a form to do it that lets you scroll through recently logged foods (sorted) plus some kind of search.

(No comments.)

## Plan Clarifications

The plan was written and refined in autonomous mode while the user was away. Rows marked **Open — needs user** wait on the user; every other row says where its answer came from.

| Question | Answer |
| --- | --- |
| What does the picker's search look through? | **Open — needs user.** Recommended (A): the user's own foods (not the bundled reference catalogue), searched on the iPhone through a new WatchConnectivity request with a reply while the iPhone is reachable; when it isn't, search filters only the recent and favourite foods already on the watch, and says so. (B) also search the reference catalogue on the iPhone (the iPhone copies a chosen reference food through `ReferenceFoodStore` when logging). (C) no iPhone round trip: send a larger list of the user's foods (for example 200) in the snapshot and search only that. The watch can't hold the catalogue (CLAUDE.md: it never links `HealthCoreReferenceData`). Until answered, the plan assumes (A). |
| What does Today show for each meal? | Assumption, from "show today's logged meals": each of today's saved meals, in time order, with its type, time and energy, and under it its foods (name and energy). Read-only: no editing, deleting or moving on the watch (not asked for). Empty meals (the iPhone Log's UI-only meals) aren't shown. The calorie figures stay at the top. |
| How many foods does Today carry? | Assumption, following `WatchSnapshot.maximumFoods`: at most 30 entries across the day, so the application context stays small; a meal cut short ends with "and N more". |
| What does the Log screen show now? | From the work order ("dedicated to logging a new entry, with a plus button"): a + Log Food button and, under it, the state of the last log (`LogStateLabel`). The food list moves into the picker. |
| What is in the picker? | From the work order ("recently logged foods (sorted) plus some kind of search"): a search field at the top, then the existing list (favourites, then recents, most recently logged first, as `WatchFoodList.build` already orders them), then search results while searching. A tap logs the food with the amount shown, into the current meal, exactly as a tap in today's Log list does, and closes the picker. |
| What amount does a food found by search log? | Auto-resolved from CLAUDE.md ("Rules for recents, prefilled amounts and target meals live in HealthCore's `QuickLogging`"): the same prefilled amount the iPhone's quick logging uses (the last logged amount, else the food's default serving). A result with no amount to suggest is shown but disabled, with "Log on iPhone". |
| Does the snapshot format change? | Auto-resolved from `WatchSnapshot` ("a snapshot with another format version is rejected rather than migrated"): yes. It gains today's meals, and `currentFormatVersion` becomes 2. The search request and reply are new message types in HealthCore's `Watch/` folder with their own version. |
| Where does the iPhone side live? | Auto-resolved from CLAUDE.md's Apple Watch rules: building the meals and answering a search in HealthStore's `WatchLogging.swift` (tested in the macOS job); WatchConnectivity plumbing only in `HealthTracker/Watch/WatchLink.swift`. The watch still writes nothing itself: a picked food is a `WatchLogRequest`. |
| How is it verified, given no watch UI tests? | Auto-resolved from CLAUDE.md ("Don't add a watch CI job or watch UI tests without asking") and plan 27's precedent: HealthCore tests on Linux, HealthStore tests in CI, and screenshots and a video from a watchOS simulator on a Mac VM (`xcrun simctl io`). |
| Is backwards compatibility needed? | Auto-resolved: the watch and iPhone ship in one bundle; an older watch app rejects the version 2 snapshot and shows "Open HealthTracker on your iPhone" until it updates, as designed. No stored data changes. |
| What does Today show when nothing is logged? (refinement) | Assumption: the calorie figures as today, then "Nothing logged yet today." in place of the meals. |

## Executive Summary

The watch's Today screen shows only three numbers, and its Log screen is a long list of foods. This plan makes Today also list what was eaten today (each meal with its time, energy and foods) and makes Log a single + button that opens a picker: recent and favourite foods, plus search.

Search runs on the iPhone, which holds the foods, while it's reachable (pending the open question); the watch still keeps no data and writes nothing itself. The snapshot gains today's meals and its format version moves to 2. The rules (meal summaries, trimming, search matching and amounts) are HealthCore code tested on Linux; the iPhone side is HealthStore code tested in CI; the watch screens are SwiftUI, checked with simulator screenshots on a Mac VM.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Today shows remaining, eaten and goal. | It also lists today's meals with their foods. | #179. |
| Log is the list of up to 20 favourite and recent foods. | Log is a + Log Food button; the list moves into a picker sheet. | #179: Log is "dedicated to logging a new entry". |
| No search on the watch. | The picker has a search field (scope: Open row). | #179: "some kind of search". |
| `WatchSnapshot` format version 1. | Version 2 with today's meals. | The meals have to reach the watch. |

### Background

- `WatchSnapshot`, `WatchFoodList`, `WatchLogRequest` and `WatchWeightPicker` are in `Packages/HealthCore/Sources/HealthCore/Watch/`; the watch screens are `HealthTrackerWatch/TodayGlance.swift`, `FoodLogList.swift`, `WeightLogView.swift`, with `WatchSession.swift` for WatchConnectivity.
- `DaySummary` in HealthStore already maps a day's meals to rows (`DayEntry`) for the iPhone's Today; the watch meals reuse it.
- README "Apple Watch" says "No complications, food search, new foods or editing on the watch"; this plan removes "food search" from that list.

## Architectural Approach

```mermaid
flowchart LR
    P[iPhone: WatchLogging.snapshot] -->|snapshot v2: totals, meals, foods| W[Watch Today: totals + meals]
    W2[Watch Log: + Log Food] --> K[Picker sheet: search + recents]
    K -->|search text, reachable| S[iPhone: WatchLogging.search]
    S -->|results with amounts| K
    K -->|tap| R[WatchLogRequest] --> A[iPhone: WatchLogRequest.apply]
```

### Snapshot and Message Formats (HealthCore)

**Objective**: carry the meals and the search, tested on Linux.

- `WatchSnapshot` gains `meals: [Meal]` (type, time, kilocalories, entries with name and kilocalories), built and trimmed to the entry limit by a HealthCore function, and `currentFormatVersion = 2`.
- `WatchSearchRequest` (text, request ID) and `WatchSearchReply` (results as `WatchSnapshot.Food`), versioned and coded like `WatchLogRequest`.
- The offline filter over the snapshot's foods (case- and diacritic-insensitive name and brand match) is a HealthCore function, so the watch and its tests share it.

### iPhone Side (HealthStore and App)

**Objective**: answer from the iPhone's data.

- `WatchLogging.snapshot` adds today's meals from `DaySummary`.
- A `WatchLogging` search function that matches the user's own foods by name and brand, ranks recents first, and sets each result's amount with QuickLogging's prefill rule; recipes included, as in the Log's picker.
- `WatchLink` answers the search message with a reply; it adds no logic.

### Watch Screens (Watch App)

**Objective**: the two screens the issue asks for.

- `TodayGlance`: the figures, then a section per meal with its foods, and the empty state.
- `FoodLogList` becomes the Log page with a + Log Food button and the last log's state; the existing list becomes a picker sheet with `.searchable`, sending search requests while reachable (debounced) and falling back to the offline filter with a "Showing recent foods only" note.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Application context size**: meals add to every snapshot.
    - **Mitigation**: the entry cap with "and N more", and a HealthCore test that a full snapshot encodes under 16 KB.
- **Search over WatchConnectivity is slow or unreachable**: replies need the iPhone reachable.
    - **Mitigation**: the offline filter, a spinner while waiting, and a timeout that falls back to it.
</details>

<details>
<summary>Implementation Risks</summary>

- **Open search scope**: (B) adds reference foods and a copy step on the iPhone; (C) changes the snapshot instead of adding messages.
    - **Mitigation**: don't execute until the Open row is answered.
- **Overlap with #178 (edit weight on the watch) and #177 (complications)**: both touch the watch's screens or snapshot.
    - **Mitigation**: whichever lands second rebases; only one plan bumps the snapshot version per release (Notes).
</details>

## Success Criteria

### Primary Success Criteria

1. The watch's Today screen lists today's saved meals in time order with type, time, energy and foods, below the calorie figures, and "Nothing logged yet today." when there are none.
2. The Log screen is a + Log Food button; it opens a picker with the favourite and recent foods and a search field; a tap logs the food into the current meal on the iPhone and closes the picker.
3. Search returns the user's matching foods from the iPhone when reachable (per the Open row), and filters the watch's list otherwise, saying so.
4. A logged food appears on Today after the next snapshot.
5. `swift test` passes in `Packages/HealthCore` with tests for meal summaries, trimming, the v2 round trip and v1 rejection, search messages and the offline filter; HealthStore tests pass in CI; CI's iPhone build compiles the watch app without warnings.
6. Simulator screenshots of Today (with meals, and empty), the Log page, the picker (recents, a search with results, the offline note), (watchOS has one appearance), and a video of searching and logging a food, are in the PR and meet Demo Readiness.

## Self Validation

1. Run `swift test` in `Packages/HealthCore` and confirm the new watch tests pass, including the encoded-size check.
2. Run the HealthStore tests (CI, or `scripts/mac-vm/run.sh packages`): snapshot meals from a seeded day, search ranking and amounts, a food with no suggested amount.
3. Run `scripts/mac-vm/run.sh build` and confirm no warnings.
4. On a Mac VM with a watchOS 26 simulator paired to an iPhone simulator (plan 27's steps), install the iOS app with `-seed-quick-logging YES`, open the watch app, and capture with `xcrun simctl io <watch> screenshot` each screen listed in Success Criteria 6; record the search-and-log flow with `recordVideo` and confirm the entry on the iPhone's Log.
5. Turn off the iPhone simulator's app (unreachable) and confirm the picker's offline note and filtering; capture it.
6. Check each capture against Demo Readiness: long food names wrap or truncate cleanly on a 41 mm watch, energy uses the iPhone's unit.

## Documentation

- README.md, "Apple Watch": Today lists today's meals; Log is a + button with a picker and search (and its scope); remove "food search" from the "No …" sentence.
- CLAUDE.md, Apple Watch rules: the search request and reply live in HealthCore's `Watch/` folder, answered by HealthStore's `WatchLogging`.

## Resource Requirements

### Development Skills

SwiftUI for watchOS (`searchable`, sheets, vertical page TabView), WatchConnectivity messaging with replies, Codable formats, SwiftData queries.

### Technical Infrastructure

Xcode with the watchOS SDK, a Mac VM with a watchOS 26 simulator runtime for screenshots, Swift on Linux for HealthCore. No new dependencies.

## Notes

### Ordering With Other Plans

- #178 (edit the watch's weight) and #177 (complications) also change the watch. No required order; if two of them bump `WatchSnapshot.currentFormatVersion` in one release, the second keeps the first's number.

### Out of Scope

Editing or deleting foods or meals on the watch, choosing a meal or amount on the watch, new foods on the watch, and searching the reference catalogue (unless the Open row picks B).

## Change Log

- 2026-12-06: Created in autonomous mode from #179. One Open row (search scope).
- 2026-12-06: Refined (autonomous baseline review). Added Today's empty state, the encoded-size test, a search timeout with offline fallback, and the README sentence that lists "food search" as missing.
