---
id: 3
group: "iphone"
dependencies: [2]
status: "completed"
created: 2026-12-05
skills:
  - swiftui
  - watchconnectivity
complexity_score: 5
---
# iPhone WatchLink

## Objective
Add `HealthTracker/Watch/WatchLink.swift` (iOS only). It activates `WCSession`, sends snapshots (at launch, when the app becomes active, after saves, on a unit change, and when the watch asks) and applies requests on the main context, ignoring request IDs it already applied.

## Skills Required
SwiftUI app lifecycle, WatchConnectivity.

## Acceptance Criteria
- [ ] Compiled only under `#if os(iOS)`; the macOS build is unchanged.
- [ ] The iOS app builds on the Mac VM with no warnings.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`EntityID` (HealthIntents) converts IDs; the HealthStore helpers do the writes inside `edit(undoManager: nil)`.

## Input Dependencies
Task 2.

## Output Artifacts
The iPhone end of the link.

## Implementation Notes
<details>
Swift 6: hop WCSession callbacks to the main actor carrying only Sendable values (Data).
</details>
