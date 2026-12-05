---
id: 2
group: "health-sync"
dependencies: []
status: "completed"
created: 2026-12-05
skills:
  - swift-concurrency
  - swift-testing
complexity_score: 3
---
# Turn off Health sync on this device

## Objective
Add `HealthSyncCoordinator.disconnect()` (iOS) that stops new passes, waits for a running one, and saves `HealthSyncState.isConnected = false`, so Settings > Apple Health shows Connect Apple Health and later saves don't sync.

## Skills Required
Swift concurrency, Swift Testing.

## Acceptance Criteria
- [ ] `disconnect()` sets `isConnected = false`, cancels a pending after-save sync, awaits a running pass, saves the flag in its own context, and resets statuses. It deletes nothing and doesn't touch anchors or tombstones.
- [ ] `HealthSyncCoordinatorTests` gains a test: connect the fake, disconnect, save a weight on the main context, wait past the debounce, and check no pass ran (`lastSyncDate` unchanged, nothing written to the fake); a relaunched coordinator starts disconnected.
- [ ] The test passes on the Mac VM or CI (iOS job).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/Health/HealthSyncCoordinator.swift`, `HealthTrackerTests/HealthSyncCoordinatorTests.swift`.

## Input Dependencies
None.

## Output Artifacts
`HealthSyncCoordinator.disconnect()`.

## Implementation Notes
<details>
Write a few tests, mostly integration: test the behaviour that matters (no pass after disconnect, persisted flag), not framework behaviour. Use a short `saveDebounce` in the test.
</details>
