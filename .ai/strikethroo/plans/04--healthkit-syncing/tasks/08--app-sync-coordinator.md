---
id: 8
group: "app"
dependencies: [6, 7]
status: "pending"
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
- [ ] `HealthSyncCoordinator` (`@Observable`, `@MainActor`) exposes availability, connected state, per-type status, last sync date, first-sync progress and last error, plus `connect()` and `syncNow()`.
- [ ] Sync runs when the scene becomes active, after a save that touches WeightEntry or FoodEntry (debounced about 2 s), and from background delivery observers, whose completion handlers are called only after the run finishes.
- [ ] Permission is requested only from `connect()`, never at launch.
- [ ] Launching with `-ui-testing YES -fake-health YES` uses `FakeHealthGateway` seeded with one Health-sourced weight from a named source (for example "Smart Scale"), and connects without a system prompt.
- [ ] On macOS the coordinator is absent or reports Health as unavailable, and the app builds without linking HealthSync.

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
