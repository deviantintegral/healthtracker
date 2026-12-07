---
id: 3
group: "app"
dependencies: [1, 2]
status: "completed"
created: 2026-12-06
skills:
  - swiftui
  - watchconnectivity
complexity_score: 5
execution_profile: "standard-implementation"
---
# Watch "Last" line, Edit sheet, and WatchLink decoding

## Objective
`WeightLogView` shows the "Last" line with an Edit button (app weights) or a note that it came from Apple Health; Edit opens a sheet with its own crown picker and Save that sends `updateWeight`; the outcome shows under a separate `weightEditKey`. `WatchLink.apply(requestData:)` decodes the weight identifier with `EntityID.identifier(from:)`.

## Skills Required
swiftui, watchconnectivity

## Acceptance Criteria
- [x] No line when there's no weight; while a log is queued or sending, the line shows the previous snapshot's weight.
- [x] `scripts/mac-vm/run.sh build` passes with no warnings.
- [x] Simulator screenshots of the states in the plan's Success Criteria 5.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftUI on watchOS 26, WatchConnectivity on iOS only.

## Input Dependencies
Tasks 1 and 2.

## Output Artifacts
The watch UI and the iPhone's request decoding.

## Implementation Notes
<details>
Don't add watch UI tests (CLAUDE.md). Screenshots come from a paired watchOS simulator on a Mac VM, with a temporary uncommitted launch-argument patch as plan 46 did.
</details>
