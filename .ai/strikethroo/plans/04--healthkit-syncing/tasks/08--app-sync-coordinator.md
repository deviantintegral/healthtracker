---
id: 8
group: "app"
dependencies: [6, 7]
status: "completed"
created: 2026-12-03
skills:
  - swiftui
  - healthkit
complexity_score: 6
complexity_notes: "Three trigger sources (foreground, debounced saves, background delivery) feed one engine; kept together because they share the coordinator's state."
---
# App sync coordinator: connect, triggers and the UI-test fake

## Objective
Add an iOS-only observable coordinator that owns the engine, requests permission, runs sync at the right moments and exposes status to the UI, with a launch argument that swaps in the fake gateway for UI tests.

## Skills Required
SwiftUI (scene phase, environment, observable state), HealthKit (authorization and background delivery wiring).

## Acceptance Criteria
- [x] `HealthSyncCoordinator` (`@Observable`, `@MainActor`) exposes availability, connected state, per-type status, last sync date, first-sync progress and last error, plus `connect()` and `syncNow()`.
- [x] Sync runs when the scene becomes active, after a save that touches WeightEntry or FoodEntry (debounced about 2 s), and from background delivery observers, whose completion handlers are called only after the run finishes.
- [x] Permission is requested only from `connect()`, never at launch.
- [x] Launching with `-ui-testing YES -fake-health YES` uses `FakeHealthGateway` seeded with one Health-sourced weight from a named source (for example "Smart Scale"), and connects without a system prompt.
- [x] On macOS the coordinator is absent or reports Health as unavailable, and the app builds without linking HealthSync.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
iOS code guarded with `#if os(iOS)` / `canImport(HealthKit)` where needed. Background delivery set up at launch only if previously connected (and, if task 7 added the flag, only when it is on).

## Input Dependencies
Tasks 6 and 7.

## Output Artifacts
The coordinator injected into the environment, used by task 9's UI and task 10's test.

## Implementation Notes
<details>

- Save detection: observe `ModelContext.didSave` notifications on the main context and check inserted/updated/deleted identifiers for the relevant model types.
- Background delivery: register observer queries in the app's init (HealthKit requires registration early at launch to receive background deliveries).
- Keep plan 3's `-ui-testing` handling (in-memory store). The fake must also be used for the Health store calls, so no real HealthKit call happens in UI tests.
- Store "connected" in `HealthSyncState` (device-local), not UserDefaults, so it sits next to the anchors.
</details>

## Execution Notes (2026-12-03)

- **Files**: `HealthTracker/Health/HealthSyncCoordinator.swift` (new, wholly `#if os(iOS)`), `HealthTracker/App/HealthTrackerApp.swift` (creates the coordinator in `init`, calls `start()`, injects it with `.environment(_:)` on iOS and forwards `scenePhase == .active`), `HealthTrackerTests/HealthSyncCoordinatorTests.swift` (new, iOS only). No package sources changed.
- **API for task 9**: `@Environment(HealthSyncCoordinator.self)` (iOS only). Read `isAvailable`, `isConnected`, `statuses[Category]` (`.weight`, `.activeEnergy`, `.nutrition` → `.notConnected` / `.connected` / `.notAllowed`), `isSyncing`, `lastSyncDate`, `firstSyncProgress`, `lastError`; call `await connect()` and `await syncNow()`. HealthKit hides read permission, so Active Energy is `.connected` once connected; the UI says "No data from Health" when nothing arrived, never "denied".
- **Triggers**: the app becoming active (App-level `scenePhase`); `ModelContext.didSave` on the main context touching `WeightEntry`, `FoodEntry` or `PendingHealthDeletion`, debounced 2 s; HealthKit observer updates, each completed only after the pass covering it finishes. A request while a pass runs queues one more pass. Background delivery and observers start at launch only if `HealthSyncState.isConnected`, otherwise on `connect()`. Permission is requested only in `connect()`.
- **UI-test fake**: `-ui-testing YES -fake-health YES` (both required) selects `FakeHealthGateway` seeded with a 72.5 kg weight from "Smart Scale" (`HealthSyncCoordinator.fakeScaleSourceName`), one hour before launch. Its authorization grants everything without a prompt.
- **Tests (TDD)**: `HealthSyncCoordinatorTests` covers launch-argument selection, no sync before connecting, connect importing the fake scale weight and persisting the connection, a background update completing only after its sync, and save filtering by model type. They need the iOS Simulator, so RED/GREEN could not be run in the Linux VM; CI runs them. **Unverified** until CI passes.
