---
id: 3
group: "apps"
dependencies: [1, 2]
status: "completed"
created: 2026-12-06
skills:
  - swiftui
  - watchconnectivity
complexity_score: 6
complexity_notes: "Two targets (watch app and iOS WatchLink) but each change is thin over tasks 1 and 2."
execution_profile: "standard-implementation"
---
# Watch Today meals, Log button and picker, and the iPhone's search reply

## Objective
Today lists meals; Log is a + Log Food button opening a searchable picker that closes after a tap; `WatchLink` answers search messages.

## Skills Required
swiftui, watchconnectivity

## Acceptance Criteria
- [x] `TodayGlance` shows the figures, then each meal (type, time, energy) with its foods, "and N more" when trimmed, "Nothing logged yet today." when empty.
- [x] The Log page has a + Log Food button and the last log's `LogStateLabel`; the picker sheet has `.searchable`, the favourite and recent list, iPhone search with request IDs and a timeout, and an offline note with `WatchFoodSearch.filter`.
- [x] `WatchLink` replies to `WatchMessageKey.searchRequest` with `WatchSnapshotStore.search`, adding no logic.
- [x] `scripts/mac-vm/run.sh build` passes with no warnings.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftUI for watchOS, WatchConnectivity `sendMessage` with reply.

## Input Dependencies
Tasks 1 and 2.

## Output Artifacts
The watch screens for the simulator screenshots.

## Implementation Notes
<details>
No watch UI tests or CI job (CLAUDE.md). A tap logs and dismisses the sheet; the Log page shows the last log's state.
</details>
